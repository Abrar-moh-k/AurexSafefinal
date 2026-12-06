<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminOrderResource;
use App\Models\Order;
use App\Services\ActivityLogger;
use App\Services\OrderInventoryService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class AdminOrderController extends Controller
{
    private const STATUSES = ['pending', 'accepted', 'processing', 'shipped', 'delivered', 'cancelled'];

    public function index(Request $request): JsonResponse
    {
        $query = Order::query()->with(['customer', 'items.vendor', 'items.product']);
        $this->filter($request, $query);

        $perPage = min(max($request->integer('per_page', 15), 1), 100);
        $paginator = $query->latest('placed_at')->latest('id')->paginate($perPage)->withQueryString();

        return response()->json([
            'success' => true,
            'data' => AdminOrderResource::collection($paginator->items())->resolve(),
            'meta' => $this->meta($paginator),
            'stats' => $this->stats(),
        ]);
    }

    public function show(Order $order): JsonResponse
    {
        $order->load(['customer', 'items.vendor', 'items.product']);

        return response()->json([
            'success' => true,
            'data' => (new AdminOrderResource($order))->resolve(),
        ]);
    }

    public function updateStatus(Request $request, Order $order, ActivityLogger $activityLogger, OrderInventoryService $inventory): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'string', 'in:' . implode(',', self::STATUSES)],
            'reason' => ['nullable', 'string', 'min:3', 'max:1000'],
        ]);

        $targetStatus = (string) $data['status'];
        $reason = isset($data['reason']) ? trim((string) $data['reason']) : null;
        if ($targetStatus === 'cancelled' && ($reason === null || $reason === '')) {
            return response()->json([
                'success' => false,
                'message' => 'سبب الإلغاء مطلوب.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $updated = \App\Support\InventoryTransaction::run(function () use ($request, $order, $activityLogger, $targetStatus, $reason, $inventory): Order {
            $model = Order::query()->with(['customer', 'items.vendor', 'items.product', 'items.variant'])->lockForUpdate()->findOrFail($order->id);
            $currentStatus = (string) $model->status;

            if ($currentStatus === $targetStatus) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'الطلب موجود بالفعل في الحالة المطلوبة.');
            }
            if (!$this->canTransition($currentStatus, $targetStatus)) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'انتقال حالة الطلب غير مسموح من الحالة الحالية.');
            }
            if ($targetStatus === 'shipped' && !$model->delivery()->exists()) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن شحن الطلب قبل إنشاء سجل التوصيل وإسناد مساره.');
            }

            $timestamps = match ($targetStatus) {
                'accepted' => ['accepted_at' => now()],
                'processing' => ['processing_at' => now()],
                'shipped' => ['shipped_at' => now()],
                'delivered' => ['delivered_at' => now()],
                default => [],
            };
            $model->update(array_merge(['status' => $targetStatus], $timestamps));

            if ($targetStatus === 'cancelled') {
                $inventory->restoreOrder($model, (int) $request->user()->id);
            }

            if ($targetStatus === 'delivered' && $model->reward_points_granted_at === null && $model->customer !== null) {
                $points = max(0, (int) floor((float) $model->subtotal / 10));
                $model->update(['reward_points_earned' => $points, 'reward_points_granted_at' => now()]);
                if ($points > 0) {
                    $model->customer->increment('reward_points', $points);
                }
            }

            $activityLogger->record(
                $request,
                'admin.order.status_changed',
                $model,
                'تم تحديث حالة طلب المنتجات من الإدارة.',
                ['from' => $currentStatus, 'to' => $targetStatus, 'reason' => $reason],
            );

            $this->notifyCustomer($model, $targetStatus, $reason);
            $this->notifyVendors($model, $targetStatus, $reason);

            return $model->fresh()->load(['customer', 'items.vendor', 'items.product', 'items.variant']);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث حالة الطلب بنجاح.',
            'data' => (new AdminOrderResource($updated))->resolve(),
        ]);
    }

   private function canTransition(string $from, string $to): bool
    {
        return in_array($to, match ($from) {
            'pending' => ['accepted', 'cancelled'],
            'accepted' => ['processing', 'cancelled'],
            'processing' => ['shipped', 'cancelled'],
            'shipped' => [], // منع التحويل المباشر إلى delivered من الإدارة، يتم حصرياً عبر OTP المندوب
            default => [],
        }, true);
    }

    private function filter(Request $request, $query): void
    {
        $search = trim($request->string('search')->toString());
        if ($search !== '') {
            $query->where(static function ($builder) use ($search): void {
                $builder->where('order_number', 'like', '%' . $search . '%')
                    ->orWhereHas('customer', static function ($customer) use ($search): void {
                        $customer->where('name', 'like', '%' . $search . '%')
                            ->orWhere('email', 'like', '%' . $search . '%')
                            ->orWhere('phone', 'like', '%' . $search . '%');
                    })
                    ->orWhereHas('items', static function ($items) use ($search): void {
                        $items->where('product_name', 'like', '%' . $search . '%')
                            ->orWhereHas('vendor', static fn ($vendor) => $vendor->where('store_name', 'like', '%' . $search . '%'));
                    });
            });
        }
        if ($request->filled('status')) $query->where('status', $request->string('status')->toString());
        if ($request->filled('payment_status')) $query->where('payment_status', $request->string('payment_status')->toString());
        if ($request->filled('vendor_id')) $query->whereHas('items', fn ($items) => $items->where('vendor_id', $request->integer('vendor_id')));
    }

    private function stats(): array
    {
        $query = Order::query();
        return [
            'total' => (clone $query)->count(),
            'pending' => (clone $query)->where('status', 'pending')->count(),
            'accepted' => (clone $query)->where('status', 'accepted')->count(),
            'processing' => (clone $query)->where('status', 'processing')->count(),
            'shipped' => (clone $query)->where('status', 'shipped')->count(),
            'delivered' => (clone $query)->where('status', 'delivered')->count(),
            'cancelled' => (clone $query)->where('status', 'cancelled')->count(),
            'revenue' => (float) (clone $query)->whereNotIn('status', ['cancelled'])->sum('total'),
        ];
    }

    private function meta($paginator): array
    {
        return [
            'current_page' => $paginator->currentPage(),
            'last_page' => $paginator->lastPage(),
            'per_page' => $paginator->perPage(),
            'total' => $paginator->total(),
        ];
    }

    private function notifyCustomer(Order $order, string $status, ?string $reason): void
    {
        if ($order->customer_id === null) return;
        $body = 'تم تحديث طلبك ' . $order->order_number . ' إلى: ' . AdminOrderResource::statusLabel($status) . '.';
        if ($reason !== null && $reason !== '') $body .= ' السبب: ' . $reason;
        DB::table('customer_notifications')->insert([
            'customer_id' => $order->customer_id,
            'order_id' => $order->id,
            'title' => 'تحديث حالة الطلب',
            'body' => $body,
            'type' => 'order',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function notifyVendors(Order $order, string $status, ?string $reason): void
    {
        $body = 'تم تحديث الطلب ' . $order->order_number . ' إلى: ' . AdminOrderResource::statusLabel($status) . '.';
        if ($reason !== null && $reason !== '') $body .= ' السبب: ' . $reason;
        foreach ($order->items->pluck('vendor_id')->filter()->unique() as $vendorId) {
            DB::table('vendor_notifications')->insert([
                'vendor_id' => $vendorId,
                'order_id' => $order->id,
                'title' => 'تحديث حالة طلب',
                'body' => $body,
                'type' => 'order',
                'read_at' => null,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
    }
}
