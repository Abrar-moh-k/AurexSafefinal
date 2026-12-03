<?php

declare(strict_types=1);

namespace App\Http\Requests\Delivery;

use App\Services\Delivery\DeliveryDocumentService;
use Illuminate\Foundation\Http\FormRequest;

class DeliveryDocumentRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'document_type' => ['required', 'string', 'in:' . implode(',', DeliveryDocumentService::TYPES)],
            'document_number' => ['nullable', 'string', 'max:120'],
            'issued_at' => ['nullable', 'date', 'before_or_equal:today'],
            'expires_at' => ['nullable', 'date', 'after:today'],
            'file' => ['nullable', 'file', 'mimes:jpg,jpeg,png,pdf,webp', 'max:5120'],
        ];
    }
}
