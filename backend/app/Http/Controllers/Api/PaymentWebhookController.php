<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\Payment;
use App\Services\PaymentGatewayService;
use App\Support\InventoryTransaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class PaymentWebhookController extends Controller
{
    public function handle(Request $request, string $provider, PaymentGatewayService $gateway): JsonResponse
    {
        if (!$gateway->isConfigured() || trim((string) config('services.payment_gateway.webhook_secret', '')) === '') {
            return response()->json(['success' => false, 'message' => 'Payment gateway webhook is not configured.'], Response::HTTP_SERVICE_UNAVAILABLE);
        }
        if (strtolower($provider) !== strtolower($gateway->configuredProvider())) {
            return response()->json(['success' => false, 'message' => 'Unsupported payment provider.'], Response::HTTP_BAD_REQUEST);
        }
        $signature = $request->header('X-Webhook-Signature')
            ?? $request->header('X-Moyasar-Signature')
            ?? $request->header('Stripe-Signature');
        if (!$gateway->verifyWebhookSignature($request->getContent(), $signature)) {
            return response()->json(['success' => false, 'message' => 'Invalid webhook signature.'], Response::HTTP_UNAUTHORIZED);
        }

        $data = $request->validate([
            'provider_payment_id' => ['required', 'string', 'max:180'],
            'status' => ['required', 'string', 'in:paid,failed,refunded'],
            'amount' => ['required', 'numeric', 'decimal:0,2', 'min:0.01', 'max:9999999999.99'],
            'currency' => ['required', 'string', 'size:3'],
            'failure_code' => ['nullable', 'string', 'max:80'],
        ]);
        $provider = strtolower($provider);
        $probe = Payment::query()->where('provider', $provider)
            ->where('provider_payment_id', $data['provider_payment_id'])->orderBy('id')->first();
        if ($probe === null) {
            return response()->json(['success' => false, 'message' => 'Payment record not found.'], Response::HTTP_NOT_FOUND);
        }

        return InventoryTransaction::run(function () use ($data, $provider, $probe): JsonResponse {
            // All payment/order writers use order -> payment. Re-read under
            // locks, and refuse a provider reference shared by multiple rows.
            $order = Order::query()->whereKey($probe->order_id)->lockForUpdate()->first();
            if ($order === null) return response()->json(['success' => false, 'message' => 'Order record not found.'], Response::HTTP_NOT_FOUND);
            $matches = Payment::query()->where('provider', $provider)
                ->where('provider_payment_id', $data['provider_payment_id'])
                ->orderBy('id')->limit(2)->lockForUpdate()->get();
            if ($matches->count() !== 1 || (int) $matches->first()->id !== (int) $probe->id
                || (int) $matches->first()->order_id !== (int) $order->id) {
                return response()->json(['success' => false, 'message' => 'Payment reference requires reconciliation.'], Response::HTTP_CONFLICT);
            }
            $payment = $matches->first();
            if ((int) round((float) $payment->amount * 100) !== (int) round((float) $data['amount'] * 100)
                || strtoupper($payment->currency) !== strtoupper($data['currency'])) {
                return response()->json(['success' => false, 'message' => 'Amount or currency mismatch.'], Response::HTTP_UNPROCESSABLE_ENTITY);
            }
            if ($payment->status === $data['status']) {
                return response()->json(['success' => true, 'message' => 'Webhook already processed.']);
            }

            // No provider-specific refund/reversal or out-of-order event policy
            // has been approved. Do not resurrect or reverse a terminal state;
            // hold it for manual reconciliation instead of guessing.
            if (!in_array($payment->status, ['initiated', 'pending'], true)
                || !in_array($data['status'], ['paid', 'failed'], true)) {
                return response()->json(['success' => false, 'message' => 'Payment transition requires reconciliation.'], Response::HTTP_CONFLICT);
            }
            $others = Payment::query()->where('order_id', $order->id)->where('id', '!=', $payment->id)
                ->whereIn('status', ['initiated', 'pending', 'paid', 'refunded'])
                ->orderBy('id')->lockForUpdate()->get(['id', 'status']);
            if ($data['status'] === 'paid' && ($order->status === 'cancelled'
                || in_array($order->payment_status, ['paid', 'refunded'], true)
                || $others->contains(fn (Payment $other): bool => in_array($other->status, ['paid', 'refunded'], true)))) {
                return response()->json(['success' => false, 'message' => 'Order payment requires reconciliation.'], Response::HTTP_CONFLICT);
            }

            $updates = [
                'status' => $data['status'],
                'failure_code' => $data['status'] === 'failed' ? ($data['failure_code'] ?? 'gateway_failed') : null,
            ];
            if ($data['status'] === 'paid' && $payment->paid_at === null) $updates['paid_at'] = now();
            $payment->update($updates);
            if ($data['status'] === 'paid') {
                $order->update(['payment_status' => 'paid']);
                $order->load('items');
                DB::table('customer_notifications')->insert([
                    'customer_id' => $payment->customer_id, 'order_id' => $order->id,
                    'title' => 'تم تأكيد الدفع الإلكتروني',
                    'body' => "تم تأكيد سداد الطلب {$order->order_number} بنجاح.",
                    'type' => 'payment', 'created_at' => now(), 'updated_at' => now(),
                ]);
                foreach ($order->items->pluck('vendor_id')->filter()->unique() as $vendorId) {
                    DB::table('vendor_notifications')->insert([
                        'vendor_id' => $vendorId, 'order_id' => $order->id,
                        'title' => 'تم اعتماد الدفع - طلب جديد',
                        'body' => "تم سداد الطلب {$order->order_number} إلكترونيًا وهو جاهز للتجهيز.",
                        'type' => 'order', 'created_at' => now(), 'updated_at' => now(),
                    ]);
                }
            } elseif ($others->isEmpty() && !in_array($order->payment_status, ['paid', 'refunded'], true)) {
                $order->update(['payment_status' => 'failed']);
            }
            return response()->json(['success' => true, 'message' => 'Webhook processed.']);
        });
    }
}
