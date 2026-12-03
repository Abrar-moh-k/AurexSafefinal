<?php

declare(strict_types=1);

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rules\Password;

class VendorRegisterRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        if ($this->has('email') && is_string($this->input('email'))) {
            $this->merge(['email' => strtolower(trim($this->input('email')))]);
        }
        if ($this->has('phone') && is_string($this->input('phone'))) {
            $this->merge(['phone' => trim($this->input('phone'))]);
        }
        if ($this->has('owner_name') && is_string($this->input('owner_name'))) {
            $this->merge(['owner_name' => trim($this->input('owner_name'))]);
        }
        if ($this->has('store_name') && is_string($this->input('store_name'))) {
            $this->merge(['store_name' => trim($this->input('store_name'))]);
        }
    }

    public function rules(): array
    {
        return [
            'owner_name' => ['required', 'string', 'min:2', 'max:120'],
            'email' => ['required', 'email:rfc', 'max:160', 'unique:users,email'],
            'phone' => ['required', 'string', 'min:7', 'max:30', 'regex:/^[0-9+()\-\s]+$/', 'unique:users,phone'],
            // Progressive Step 1 allows minimal account creation while preserving 100% compatibility with full registration payloads
            'store_name' => ['nullable', 'string', 'min:2', 'max:160'],
            'store_description' => ['nullable', 'string', 'min:10', 'max:2000'],
            'business_type' => ['nullable', 'string', 'max:100'],
            'city' => ['nullable', 'string', 'max:100'],
            'address' => ['nullable', 'string', 'min:3', 'max:500'],
            'offers_products' => ['nullable', 'boolean'],
            'offers_services' => ['nullable', 'boolean'],
            'password' => ['required', 'confirmed', Password::min(8)->mixedCase()->numbers()->symbols()],
            'terms_accepted' => ['accepted'],
        ];
    }
}
