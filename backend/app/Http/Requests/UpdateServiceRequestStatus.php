<?php

declare(strict_types=1);

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateServiceRequestStatus extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->role === 'vendor';
    }

    public function rules(): array
    {
        return [
            'status' => ['required', 'string', Rule::in(['accepted', 'in_progress', 'awaiting_confirmation', 'completed', 'cancelled'])],
            'scheduled_date' => ['nullable', 'date'],
            'scheduled_time' => ['nullable', 'string', 'max:40'],
            'estimated_arrival_minutes' => ['nullable', 'integer', 'min:0', 'max:10080'],
            'technician_name' => ['nullable', 'string', 'max:160'],
            'technician_avatar_url' => ['nullable', 'url', 'max:500'],
            'technician_phone' => ['nullable', 'string', 'max:40'],
        ];
    }
}
