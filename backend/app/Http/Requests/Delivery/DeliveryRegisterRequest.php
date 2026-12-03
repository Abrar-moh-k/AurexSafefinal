<?php

declare(strict_types=1);

namespace App\Http\Requests\Delivery;

use Illuminate\Foundation\Http\FormRequest;

class DeliveryRegisterRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $this->merge([
            'email' => is_string($this->input('email')) ? strtolower(trim((string) $this->input('email'))) : $this->input('email'),
            'phone' => is_string($this->input('phone')) ? trim((string) $this->input('phone')) : $this->input('phone'),
            'name' => is_string($this->input('name')) ? trim((string) $this->input('name')) : $this->input('name'),
        ]);
    }

    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'min:2', 'max:120'],
            'email' => ['required', 'email:rfc', 'max:255', 'unique:users,email'],
            'phone' => ['required', 'string', 'min:7', 'max:30', 'regex:/^[0-9+()\-\s]+$/', 'unique:users,phone'],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
            'country' => ['nullable', 'string', 'max:120'],
            'governorate' => ['nullable', 'string', 'max:120'],
            'city' => ['nullable', 'string', 'max:120'],
            'area' => ['nullable', 'string', 'max:120'],
            'address_details' => ['nullable', 'string', 'max:500'],
            'vehicle_type' => ['nullable', 'string', 'in:motorcycle,car,van,bicycle,truck'],
            'vehicle_make' => ['nullable', 'string', 'max:80'],
            'vehicle_model' => ['nullable', 'string', 'max:80'],
            'vehicle_year' => ['nullable', 'integer', 'between:1980,' . (int) date('Y')],
            'vehicle_color' => ['nullable', 'string', 'max:40'],
            'vehicle_number' => ['nullable', 'string', 'max:80'],
            'fuel_type' => ['nullable', 'string', 'in:petrol,diesel,electric,hybrid,none'],
            'driver_license_number' => ['nullable', 'string', 'max:120'],
            'driver_license_expires_at' => ['nullable', 'date'],
            'insurance_expires_at' => ['nullable', 'date'],
            'accept_terms' => ['accepted'],
            'accept_privacy' => ['accepted'],
            'accept_field_policy' => ['accepted'],
        ];
    }
}
