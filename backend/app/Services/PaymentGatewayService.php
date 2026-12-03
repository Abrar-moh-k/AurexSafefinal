<?php

declare(strict_types=1);

namespace App\Services;

use App\Models\Order;
use App\Models\Payment;
use Illuminate\Support\Facades\Http;
use RuntimeException;

class PaymentGatewayService
{
    public function isConfigured(): bool
    {
        $enabled = (bool) config('services.payment_gateway.enabled', false);
        $provider = trim((string) config('services.payment_gateway.provider', ''));
        $baseUrl = trim((string) config('services.payment_gateway.base_url', ''));
        $secretKey = trim((string) config('services.payment_gateway.secret_key', ''));

        return $enabled && $provider !== '' && $baseUrl !== '' && $secretKey !== '';
    }

    public function configuredProvider(): string
    {
        return trim((string) config('services.payment_gateway.provider', ''));
    }

    public function verifyWebhookSignature(string $rawPayload, ?string $signatureHeader): bool
    {
        $webhookSecret = trim((string) config('services.payment_gateway.webhook_secret', ''));
        if ($webhookSecret === '' || $signatureHeader === null || trim($signatureHeader) === '') {
            return false;
        }

        $normalized = trim($signatureHeader);
        if (str_starts_with(strtolower($normalized), 'sha256=')) {
            $normalized = substr($normalized, 7);
        }

        $expectedHex = hash_hmac('sha256', $rawPayload, $webhookSecret);
        $expectedBase64 = base64_encode(hash_hmac('sha256', $rawPayload, $webhookSecret, true));

        return hash_equals($expectedHex, $normalized) || hash_equals($expectedBase64, $normalized);
    }

    /**
     * Initiate an external gateway session only when real credentials are configured.
     * Never returns fake success or placeholder checkout URLs.
     *
     * @return array{provider_payment_id: string, checkout_url: ?string, status: string, raw: array<string, mixed>}
     */
    public function createPaymentIntent(Order $order, Payment $payment): array
    {
        if (!$this->isConfigured()) {
            throw new RuntimeException('بوابة الدفع الإلكترونية غير مفعلة حاليًا لعدم توفر إعدادات المزود الخارجي.');
        }

        $baseUrl = rtrim((string) config('services.payment_gateway.base_url'), '/');
        $secretKey = (string) config('services.payment_gateway.secret_key');
        $callbackUrl = (string) config('services.payment_gateway.callback_url', '');
        $timeout = max((int) config('services.payment_gateway.timeout', 15), 5);

        $response = Http::timeout($timeout)
            ->acceptJson()
            ->withBasicAuth($secretKey, '')
            ->withHeaders(['Idempotency-Key' => $payment->idempotency_key])
            ->post($baseUrl . '/payments', [
                'amount' => (int) round(((float) $order->total) * 100),
                'currency' => $payment->currency,
                'description' => 'AurexSafe Order ' . $order->order_number,
                'callback_url' => $callbackUrl !== '' ? $callbackUrl : null,
                'metadata' => [
                    'order_id' => $order->id,
                    'order_number' => $order->order_number,
                    'payment_id' => $payment->id,
                ],
            ]);

        if ($response->failed()) {
            throw new RuntimeException('تعذر إنشاء جلسة الدفع لدى المزود الخارجي.');
        }

        $json = $response->json();
        $data = is_array($json) ? $json : [];
        $providerId = isset($data['id']) ? (string) $data['id'] : '';
        if ($providerId === '') {
            throw new RuntimeException('استجابة بوابة الدفع غير مكتملة.');
        }

        return [
            'provider_payment_id' => $providerId,
            'checkout_url' => isset($data['source']['transaction_url'])
                ? (string) $data['source']['transaction_url']
                : (isset($data['checkout_url']) ? (string) $data['checkout_url'] : null),
            'status' => 'initiated',
            'raw' => [
                'provider' => $this->configuredProvider(),
                'provider_payment_id' => $providerId,
                'status' => $data['status'] ?? 'initiated',
            ],
        ];
    }
}
