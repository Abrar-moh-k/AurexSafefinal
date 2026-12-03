<?php

declare(strict_types=1);

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class VendorServiceRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'min:2', 'max:180'],
            'service_type' => ['nullable', 'string', 'in:installation,maintenance,inspection,consultation,training,emergency,testing'],
            'pricing_mode' => ['nullable', 'string', 'in:fixed,starting_from,quote_required'],
            'description' => ['required', 'string', 'min:10', 'max:5000'],
            'category_id' => ['required', 'integer', 'exists:categories,id'],
            'category_ids' => ['nullable', 'array', 'max:10'],
            'category_ids.*' => ['integer', 'exists:categories,id', 'distinct'],
            'primary_category_id' => ['nullable', 'integer', 'exists:categories,id'],
            'price' => ['required', 'numeric', 'min:0.01'],
            'price_unit' => ['required', 'string', 'max:30'],
            'currency' => ['nullable', 'string', 'size:3'],
            'image_url' => ['nullable', 'url', 'max:500'],
            'images' => ['nullable', 'array', 'max:8'],
            'images.*' => ['string', 'max:500'],
            'inclusions' => ['nullable', 'array'],
            'requirements' => ['nullable', 'array'],
            'coverage_areas' => ['nullable', 'array'],
            'available_time_slots' => ['nullable', 'array'],
            'duration_minutes' => ['required', 'integer', 'min:1', 'max:100000'],
            'warranty_months' => ['nullable', 'integer', 'min:0', 'max:120'],
            'sla_response_hours' => ['nullable', 'integer', 'min:1', 'max:720'],
            'max_daily_bookings' => ['nullable', 'integer', 'min:1', 'max:500'],
            'emergency_supported' => ['nullable', 'boolean'],
            'site_visit_required' => ['nullable', 'boolean'],
            'availability_status' => ['nullable', 'in:available,unavailable'],
        ];
    }
}
