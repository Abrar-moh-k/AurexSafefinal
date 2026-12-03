<?php

declare(strict_types=1);

namespace App\Http\Requests\Delivery;

use Illuminate\Foundation\Http\FormRequest;

class DeliveryLoginRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $rawIdentifier = $this->input('identifier', $this->input('email', $this->input('phone')));
        if (is_string($rawIdentifier)) {
            $trimmed = trim($rawIdentifier);
            $this->merge([
                'identifier' => str_contains($trimmed, '@') ? strtolower($trimmed) : $trimmed,
            ]);
        }
    }

    public function rules(): array
    {
        return [
            'identifier' => ['required', 'string', 'min:3', 'max:255'],
            'password' => ['required', 'string'],
            'remember' => ['nullable', 'boolean'],
        ];
    }
}
