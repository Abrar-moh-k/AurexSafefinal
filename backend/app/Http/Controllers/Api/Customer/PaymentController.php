<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\Payment;
use App\Rules\InternalAttachmentUrl;
use App\Services\PaymentGatewayService;
use App\Support\InventoryTransaction;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Throwable;

class PaymentController extends Controller
{
    public function initiate(Request $request, int $order, PaymentGatewayService $gateway): JsonResponse
    {
        $data = $request->validate([
            'provider' => ['nullable', Rule::in(['cash_on_delivery', 'bank_transfer', 'online_gateway'])],
            'idempotency_key' => ['nullable', 'string', 'max:120'],
            'payment_proof_url' => ['nullable', 'url', 'max:500', new InternalAttachmentUrl()],
            'expected_user_id' => ['nullable', 'integer', 'min:1'],
        ]);
        // This is only a session-switch guard; authentication and the order's
        // ownership check remain authoritative. Old clients may omit the field.
        abort_if(isset($data['expected_user_id']) && (int) $data['expected_user_id'] !== (int) $request->user()->id,
            409, 'تغيّرت الجلسة؛ أعد تحميل حالة الدفع بالحساب الصحيح.');
        $key = $data['idempotency_key'] ?? (string) Str::uuid();
        $proofUrl = $data['payment_proof_url'] ?? null;

        try {
            // Reserve the attempt with database work only. Order -> payment is
            // also the lock order used by payment review and webhooks. Gateway
            // I/O must never be inside a retried database transaction.
            $reservation = InventoryTransaction::run(function () use ($request, $order, $gateway, $data, $key, $proofUrl): array {
                $model = Order::query()->where('customer_id', $request->user()->id)->lockForUpdate()->findOrFail($order);
                $provider = (string) ($data['provider'] ?? $model->payment_method ?? 'cash_on_delivery');
                $existing = Payment::query()->where('idempotency_key', $key)->lockForUpdate()->first();
                if ($existing !== null) {
                    $this->assertSameAttempt($existing, $request, $model, $provider, $proofUrl);
                    return ['payment' => $existing, 'order' => $model, 'provider' => $provider, 'created' => false];
                }

                abort_if($model->status === 'cancelled', 422, 'لا يمكن بدء عملية دفع لطلب ملغي.');
                abort_if(in_array($model->payment_status, ['paid', 'refunded'], true), 409, 'حالة دفع الطلب تتطلب مراجعة قبل إنشاء عملية أخرى.');
                abort_unless(in_array($provider, ['cash_on_delivery', 'bank_transfer', 'online_gateway'], true), 422, 'طريقة الدفع غير مدعومة.');

                // Existing ambiguous or successful attempts must be reconciled;
                // never silently create a second pending/paid attempt.
                $active = Payment::query()->where('order_id', $model->id)
                    ->where(function ($query): void {
                        $query->whereIn('status', ['initiated', 'pending', 'paid', 'refunded'])
                            // A legacy or manually changed gateway state without
                            // a provider reference is still an unknown outcome.
                            ->orWhere(function ($gatewayAttempt): void {
                                $gatewayAttempt->whereNotIn('provider', ['cash_on_delivery', 'bank_transfer'])
                                    ->whereNull('provider_payment_id');
                            });
                    })->orderBy('id')->lockForUpdate()->get(['id']);
                abort_if($active->isNotEmpty(), 409, 'توجد عملية دفع قائمة أو ناجحة؛ راجع حالتها قبل إنشاء عملية أخرى.');

                if ($provider === 'online_gateway') {
                    $actualProvider = strtolower($gateway->configuredProvider());
                    abort_unless($gateway->isConfigured() && !in_array($actualProvider, ['cash_on_delivery', 'bank_transfer'], true),
                        503, 'الدفع الإلكتروني غير مفعّل بإعدادات صالحة حالياً.');
                } else {
                    $actualProvider = $provider;
                }

                $payment = Payment::query()->create([
                    'order_id' => $model->id,
                    'customer_id' => $request->user()->id,
                    'provider' => $actualProvider,
                    'idempotency_key' => $key,
                    'amount' => $model->total,
                    'currency' => 'SAR',
                    'status' => $provider === 'online_gateway' ? 'initiated' : 'pending',
                    'payment_proof_url' => $proofUrl,
                    'raw_response' => ['mode' => $provider, 'created_at' => now()->toIso8601String()],
                ]);
                $model->update(['payment_method' => $actualProvider, 'payment_status' => 'pending']);

                return ['payment' => $payment, 'order' => $model, 'provider' => $provider, 'created' => true];
            });
        } catch (QueryException $exception) {
            // Different orders may race for the globally unique key. Resolve an
            // actual unique conflict by checking the persisted identity, rather
            // than treating every integrity error as a replay.
            $existing = in_array((string) $exception->getCode(), ['23000', '23505'], true)
                ? Payment::query()->where('idempotency_key', $key)->first() : null;
            if ($existing === null) throw $exception;
            $model = Order::query()->where('customer_id', $request->user()->id)->findOrFail($order);
            $provider = (string) ($data['provider'] ?? $model->payment_method ?? 'cash_on_delivery');
            $this->assertSameAttempt($existing, $request, $model, $provider, $proofUrl);
            return $this->replayResponse($existing);
        }

        /** @var Payment $payment */
        $payment = $reservation['payment'];
        if (!$reservation['created']) return $this->replayResponse($payment);

        if ($reservation['provider'] === 'online_gateway') {
            try {
                // The reservation is committed before I/O. Only its creator
                // invokes the provider; an unknown result remains reserved and
                // needs reconciliation instead of silently issuing a new call.
                $intent = $gateway->createPaymentIntent($reservation['order'], $payment);
                $payment = InventoryTransaction::run(function () use ($payment, $intent): Payment {
                    $model = Order::query()->whereKey($payment->order_id)->lockForUpdate()->firstOrFail();
                    $locked = Payment::query()->whereKey($payment->id)->lockForUpdate()->firstOrFail();
                    abort_unless((int) $locked->order_id === (int) $model->id && $locked->provider_payment_id === null,
                        409, 'تغيرت عملية الدفع وتتطلب مراجعة.');
                    $duplicates = Payment::query()->where('provider', $locked->provider)
                        ->where('provider_payment_id', $intent['provider_payment_id'])
                        ->where('id', '!=', $locked->id)->orderBy('id')->lockForUpdate()->get(['id']);
                    abort_if($duplicates->isNotEmpty(), 409, 'مرجع المزود مرتبط بعملية أخرى ويتطلب مراجعة.');
                    $locked->update([
                        'provider_payment_id' => $intent['provider_payment_id'],
                        'status' => $intent['status'],
                        'raw_response' => array_merge($intent['raw'], ['mode' => 'online_gateway', 'checkout_url' => $intent['checkout_url']]),
                    ]);
                    return $locked->fresh();
                });
            } catch (Throwable $exception) {
                // Do not reveal provider details or try again automatically:
                // the remote side effect may have happened despite an error.
                Log::warning('Online payment initiation requires reconciliation', [
                    'payment_id' => $payment->id, 'exception_type' => get_class($exception),
                ]);
                return response()->json([
                    'success' => false,
                    'message' => 'لم تتأكد نتيجة إنشاء الدفع الإلكتروني؛ راجع العملية القائمة مع الدعم قبل المحاولة مجدداً.',
                ], 502);
            }

            return response()->json([
                'success' => true,
                'data' => $this->payload($payment),
                'message' => 'تم إنشاء جلسة الدفع الإلكتروني. أكمل الدفع عبر رابط البوابة المعتمد.',
            ]);
        }

        $message = $reservation['provider'] === 'bank_transfer'
            ? 'تم تسجيل التحويل البنكي، وستراجعه الإدارة قبل اعتماد الطلب.'
            : 'تم تجهيز الدفع عند الاستلام.';
        return response()->json(['success' => true, 'data' => $this->payload($payment), 'message' => $message]);
    }

    private function assertSameAttempt(Payment $existing, Request $request, Order $order, string $provider, ?string $proofUrl): void
    {
        $providerMatches = $existing->provider === $provider
            || ($provider === 'online_gateway' && !in_array($existing->provider, ['cash_on_delivery', 'bank_transfer'], true));
        abort_unless((int) $existing->customer_id === (int) $request->user()->id
            && (int) $existing->order_id === (int) $order->id
            && $providerMatches && $existing->payment_proof_url === $proofUrl,
            409, 'مفتاح الدفع مستخدم لعملية مختلفة.');
    }

    private function replayResponse(Payment $payment): JsonResponse
    {
        $isUnresolvedGateway = !in_array($payment->provider, ['cash_on_delivery', 'bank_transfer'], true)
            && $payment->provider_payment_id === null;
        return response()->json([
            'success' => true,
            'data' => $this->payload($payment),
            'message' => $isUnresolvedGateway
                ? 'عملية الدفع قيد التحقق؛ لا تُنشئ محاولة أخرى قبل مراجعة الدعم.'
                : 'تم استرجاع عملية الدفع السابقة',
        ], $isUnresolvedGateway ? 202 : 200);
    }

    public function show(Request $request, int $order): JsonResponse
    {
        $data = $request->validate(['expected_user_id' => ['nullable', 'integer', 'min:1']]);
        abort_if(isset($data['expected_user_id']) && (int) $data['expected_user_id'] !== (int) $request->user()->id,
            409, 'تغيّرت الجلسة؛ أعد تحميل حالة الدفع بالحساب الصحيح.');
        $model = Order::query()->where('customer_id', $request->user()->id)->findOrFail($order);
        $payment = Payment::query()->where('order_id', $model->id)->where('customer_id', $request->user()->id)->latest('id')->first();

        return response()->json(['success' => true, 'data' => $payment ? $this->payload($payment) : null]);
    }

    private function payload(Payment $payment): array
    {
        $raw = is_array($payment->raw_response) ? $payment->raw_response : [];
        return [
            'id' => $payment->id,
            'order_id' => $payment->order_id,
            // Authenticated owner only. These fields let the client associate
            // an acknowledged receipt with the exact persisted request.
            'customer_id' => $payment->customer_id,
            'idempotency_key' => $payment->idempotency_key,
            'requested_provider' => $raw['mode'] ?? (in_array($payment->provider, ['cash_on_delivery', 'bank_transfer'], true)
                ? $payment->provider : 'online_gateway'),
            'provider' => $payment->provider,
            // An acknowledged local reservation is not proof of a provider
            // session. Keep the client's key while that outcome is unknown.
            'requires_reconciliation' => !in_array($payment->provider, ['cash_on_delivery', 'bank_transfer'], true)
                && $payment->provider_payment_id === null,
            'amount' => (float) $payment->amount,
            'currency' => $payment->currency,
            'status' => $payment->status,
            'failure_code' => $payment->failure_code,
            'payment_proof_url' => $payment->payment_proof_url,
            'checkout_url' => $raw['checkout_url'] ?? null,
            'verified_by' => $payment->verified_by,
            'verified_at' => $payment->verified_at?->toIso8601String(),
            'verification_note' => $payment->verification_note,
            'paid_at' => $payment->paid_at?->toIso8601String(),
            'created_at' => $payment->created_at?->toIso8601String(),
        ];
    }
}
