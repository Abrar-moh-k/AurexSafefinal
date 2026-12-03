<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminPaymentResource;
use App\Models\Order;
use App\Models\Payment;
use App\Services\ActivityLogger;
use App\Support\InventoryTransaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AdminPaymentController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate([
            'search' => ['nullable', 'string', 'max:120'],
            'status' => ['nullable', 'in:initiated,pending,paid,failed,cancelled,refunded'],
            'provider' => ['nullable', 'string', 'max:50'],
            'date_from' => ['nullable', 'date'],
            'date_to' => ['nullable', 'date', 'after_or_equal:date_from'],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:100'],
        ]);
        $base = Payment::query()->with(['customer:id,name,email,phone', 'order:id,order_number,total,status', 'order.items.product.vendor:id,store_name']);
        if (!empty($filters['search'])) {
            $search = trim($filters['search']);
            $base->where(function ($query) use ($search): void {
                $query->where('id', is_numeric($search) ? (int) $search : -1)
                    ->orWhere('provider_payment_id', 'like', '%' . $search . '%')
                    ->orWhereHas('order', fn ($order) => $order->where('order_number', 'like', '%' . $search . '%'))
                    ->orWhereHas('customer', fn ($customer) => $customer->where('name', 'like', '%' . $search . '%')->orWhere('email', 'like', '%' . $search . '%')->orWhere('phone', 'like', '%' . $search . '%'));
            });
        }
        $base->when(!empty($filters['status']), fn ($query) => $query->where('status', $filters['status']))
            ->when(!empty($filters['provider']), fn ($query) => $query->where('provider', $filters['provider']))
            ->when(!empty($filters['date_from']), fn ($query) => $query->where('created_at', '>=', $filters['date_from'] . ' 00:00:00'))
            ->when(!empty($filters['date_to']), fn ($query) => $query->where('created_at', '<=', $filters['date_to'] . ' 23:59:59'));
        $perPage = (int) ($filters['per_page'] ?? 20);
        $paginator = (clone $base)->latest()->paginate($perPage)->withQueryString();
        $stats = [
            'total' => (clone $base)->count(),
            'paid' => (clone $base)->where('status', 'paid')->count(),
            'pending' => (clone $base)->whereIn('status', ['initiated', 'pending'])->count(),
            'failed' => (clone $base)->where('status', 'failed')->count(),
            'refunded' => (clone $base)->where('status', 'refunded')->count(),
            'paid_amount' => (float) (clone $base)->where('status', 'paid')->sum('amount'),
            'failed_amount' => (float) (clone $base)->where('status', 'failed')->sum('amount'),
        ];
        return response()->json(['success' => true, 'data' => AdminPaymentResource::collection($paginator->items()), 'meta' => ['current_page' => $paginator->currentPage(), 'last_page' => $paginator->lastPage(), 'per_page' => $paginator->perPage(), 'total' => $paginator->total()], 'stats' => $stats]);
    }

    public function verify(Request $request, Payment $payment, ActivityLogger $logger): JsonResponse
    {
        $data = $request->validate(['verification_note' => ['nullable', 'string', 'max:1000']]);
        return $this->review($request, $payment, $logger, $data, true);
    }

    public function reject(Request $request, Payment $payment, ActivityLogger $logger): JsonResponse
    {
        $data = $request->validate(['verification_note' => ['required', 'string', 'max:1000']]);
        return $this->review($request, $payment, $logger, $data, false);
    }

    private function review(Request $request, Payment $payment, ActivityLogger $logger, array $data, bool $approve): JsonResponse
    {
        $payment = InventoryTransaction::run(function () use ($payment, $request, $data, $logger, $approve): Payment {
            // Route binding can be stale. Serialize with attempt creation,
            // cancellation and webhooks, then recheck the payment itself.
            $order = Order::query()->whereKey($payment->order_id)->lockForUpdate()->firstOrFail();
            $locked = Payment::query()->whereKey($payment->id)->lockForUpdate()->firstOrFail();
            abort_unless((int) $locked->order_id === (int) $order->id, 409, 'تغير مرجع الطلب ويتطلب مراجعة.');
            abort_unless($locked->provider === 'bank_transfer', 422, 'هذه العملية ليست تحويلًا بنكيًا.');
            abort_unless(in_array($locked->status, ['initiated', 'pending'], true), 409, 'لا يمكن مراجعة عملية الدفع في حالتها الحالية.');

            $others = Payment::query()->where('order_id', $order->id)->where('id', '!=', $locked->id)
                ->whereIn('status', ['initiated', 'pending', 'paid', 'refunded'])
                ->orderBy('id')->lockForUpdate()->get(['id', 'status']);
            if ($approve) {
                // A cancelled order or another successful payment needs human
                // reconciliation; do not silently assert a second success.
                abort_if($order->status === 'cancelled' || in_array($order->payment_status, ['paid', 'refunded'], true)
                    || $others->contains(fn (Payment $other): bool => in_array($other->status, ['paid', 'refunded'], true)),
                    409, 'حالة الطلب أو الدفعات الأخرى تتطلب مراجعة مالية.');
                $locked->update([
                    'status' => 'paid', 'paid_at' => now(), 'verified_by' => $request->user()->id,
                    'verified_at' => now(), 'verification_note' => $data['verification_note'] ?? null,
                ]);
                $order->update(['payment_status' => 'paid']);
                $order->load('items');
                foreach ($order->items->pluck('vendor_id')->filter()->unique() as $vendorId) {
                    DB::table('vendor_notifications')->insert([
                        'vendor_id' => $vendorId, 'order_id' => $order->id,
                        'title' => 'Payment approved - new order',
                        'body' => "Payment for order {$order->order_number} was approved and the order is ready for processing.",
                        'type' => 'order', 'created_at' => now(), 'updated_at' => now(),
                    ]);
                }
            } else {
                $locked->update([
                    'status' => 'failed', 'failure_code' => 'admin_rejected', 'verified_by' => $request->user()->id,
                    'verified_at' => now(), 'verification_note' => $data['verification_note'],
                ]);
                // Rejecting a stale proof must not erase another payment's
                // paid/refunded state or override another pending attempt.
                if ($others->isEmpty() && !in_array($order->payment_status, ['paid', 'refunded'], true)) {
                    $order->update(['payment_status' => 'failed']);
                }
            }

            DB::table('customer_notifications')->insert([
                'customer_id' => $locked->customer_id, 'order_id' => $order->id,
                'title' => $approve ? 'Payment approved' : 'Payment rejected',
                'body' => $approve ? "Payment for order {$order->id} was approved by administration."
                    : 'The bank transfer proof was rejected. Please review the note and submit a valid proof.',
                'type' => 'payment', 'created_at' => now(), 'updated_at' => now(),
            ]);
            $logger->record($request, $approve ? 'payment_verified' : 'payment_rejected', $locked,
                $approve ? 'تم اعتماد التحويل البنكي.' : 'تم رفض إثبات التحويل البنكي.',
                ['payment_id' => $locked->id, 'order_id' => $order->id]);
            return $locked;
        });

        $payment->load(['customer:id,name,email,phone', 'order:id,order_number,total,status,payment_status', 'order.items.product.vendor:id,store_name']);
        return response()->json([
            'success' => true, 'message' => $approve ? 'تم اعتماد التحويل البنكي.' : 'تم رفض التحويل البنكي.',
            'data' => new AdminPaymentResource($payment),
        ]);
    }

    public function show(Payment $payment): JsonResponse
    {
        $payment->load(['customer:id,name,email,phone', 'order:id,order_number,total,status,payment_status', 'order.items.product.vendor:id,store_name']);
        return response()->json(['success' => true, 'data' => new AdminPaymentResource($payment)]);
    }
}
