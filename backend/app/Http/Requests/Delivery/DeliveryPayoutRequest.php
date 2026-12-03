<?php

declare(strict_types=1);

namespace App\Http\Requests\Delivery;

use App\Services\Delivery\DeliveryPayoutService;
use Illuminate\Foundation\Http\FormRequest;

class DeliveryPayoutRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $header = $this->header('X-Idempotency-Key');
        if ($header === null) {
            return;
        }
        $body = $this->input('idempotency_key');
        if ($body !== null && trim((string) $body) !== trim((string) $header)) {
            throw \Illuminate\Validation\ValidationException::withMessages([
                'idempotency_key' => 'يجب أن يتطابق مفتاح الطلب في الرأس والمتن.',
            ]);
        }
        $this->merge(['idempotency_key' => trim((string) $header)]);
    }

    public function rules(): array
    {
        return [
            'amount' => ['required', 'numeric', 'decimal:0,2', 'min:' . DeliveryPayoutService::MIN_PAYOUT, 'max:9999999999.99'],
            'payment_method' => ['nullable', 'string', 'in:bank_transfer,wallet,cash_pickup'],
            'client_user_id' => ['nullable', 'integer', 'min:1'],
            'idempotency_key' => ['required', 'string', 'max:120'],
        ];
    }
}
