<?php

declare(strict_types=1);

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CreateOrderRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'delivery_address' => ['required', 'array'],
            'delivery_address.governorate' => ['required', 'string', 'max:100'],
            'delivery_address.city' => ['required', 'string', 'max:100'],
            'delivery_address.district' => ['required', 'string', 'max:120'],
            'delivery_address.street' => ['required', 'string', 'max:180'],
            'delivery_address.details' => ['nullable', 'string', 'max:500'],
            'payment_method' => ['required', Rule::in(['cash_on_delivery', 'bank_transfer'])],
            'notes' => ['nullable', 'string', 'max:1000'],
        ];
    }
}
