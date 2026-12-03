<?php

declare(strict_types=1);

namespace App\Http\Requests\Delivery;

use App\Models\Delivery;
use Illuminate\Foundation\Http\FormRequest;

class DeliveryStatusRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'status' => ['required', 'string', 'in:' . implode(',', Delivery::STATUSES)],
            'note' => ['nullable', 'string', 'max:1000'],
            'failure_reason' => ['nullable', 'string', 'max:500'],
        ];
    }
}
