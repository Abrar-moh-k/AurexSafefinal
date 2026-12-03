<?php

declare(strict_types=1);

namespace App\Services;

use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use RuntimeException;

/**
 * Minimal, honest SMS gateway.
 *
 * There is no invented "SMS sent" response: when no driver is configured the
 * call throws and the API tells the customer that the channel is not available
 * yet. Drivers:
 *   - `log`  : writes the message to the application log (local / testing),
 *   - `http` : POSTs to the provider endpoint configured in services.sms.
 */
class SmsGateway
{
    public const DRIVER_LOG = 'log';
    public const DRIVER_HTTP = 'http';

    public function driver(): string
    {
        return strtolower(trim((string) config('services.sms.driver', '')));
    }

    public function isConfigured(): bool
    {
        $driver = $this->driver();

        if ($driver === self::DRIVER_LOG) {
            return true;
        }

        if ($driver === self::DRIVER_HTTP) {
            return (string) config('services.sms.endpoint', '') !== ''
                && (string) config('services.sms.api_key', '') !== '';
        }

        return false;
    }

    /**
     * @throws RuntimeException when the channel is not configured or the provider fails.
     */
    public function send(string $phone, string $message): void
    {
        $driver = $this->driver();

        if ($driver === self::DRIVER_LOG) {
            Log::info('AurexSafe SMS (log driver)', ['to' => $this->mask($phone), 'message' => $message]);
            return;
        }

        if ($driver === self::DRIVER_HTTP) {
            $endpoint = (string) config('services.sms.endpoint', '');
            $apiKey = (string) config('services.sms.api_key', '');
            if ($endpoint === '' || $apiKey === '') {
                throw new RuntimeException('sms_not_configured');
            }

            $response = Http::withToken($apiKey)
                ->timeout((int) config('services.sms.timeout', 10))
                ->acceptJson()
                ->post($endpoint, array_filter([
                    'to' => $phone,
                    'message' => $message,
                    'sender' => config('services.sms.sender'),
                ], static fn ($value): bool => $value !== null && $value !== ''));

            if (!$response->successful()) {
                Log::warning('SMS provider rejected the message', [
                    'status' => $response->status(),
                    'body' => mb_substr($response->body(), 0, 500),
                ]);
                throw new RuntimeException('sms_delivery_failed');
            }

            return;
        }

        throw new RuntimeException('sms_not_configured');
    }

    public function mask(string $phone): string
    {
        $digits = preg_replace('/\s+/', '', $phone) ?? $phone;
        $length = mb_strlen($digits);
        if ($length <= 4) {
            return str_repeat('*', $length);
        }

        return str_repeat('*', max($length - 4, 0)) . mb_substr($digits, -4);
    }
}
