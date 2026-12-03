<?php

declare(strict_types=1);

namespace App\Http\Requests\Delivery;

use Illuminate\Foundation\Http\FormRequest;

class DeliverySupportRequest extends FormRequest
{
    public const CATEGORIES = [
        'order_issue',
        'vendor_issue',
        'customer_issue',
        'unreachable',
        'location_issue',
        'payment',
        'vehicle_issue',
        'field_incident',
        'app_bug',
        'account',
        'safety',
        'other',
    ];

    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'category' => ['required', 'string', 'in:' . implode(',', self::CATEGORIES)],
            'subject' => ['required', 'string', 'min:4', 'max:180'],
            'description' => ['required', 'string', 'min:10', 'max:4000'],
            'delivery_id' => ['nullable', 'integer', 'exists:deliveries,id'],
            'priority' => ['nullable', 'string', 'in:low,normal,high,urgent'],
            'attachment' => ['nullable', 'file', 'mimes:jpg,jpeg,png,pdf,webp', 'max:5120'],
        ];
    }
}
