<?php

declare(strict_types=1);

namespace App\Http\Requests;

use App\Rules\InternalAttachmentUrl;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CreateComplaintRequest extends FormRequest
{
    /**
     * Complaint categories actually supported by the customer app.
     *
     * `delivery`, `courier`, `technical` and `account` were added with the
     * customer support batch: the app offered them in the UI while the API
     * rejected them, which is one of the reasons submissions failed silently.
     */
    public const TYPES = [
        'product',
        'service',
        'delivery',
        'courier',
        'payment',
        'vendor',
        'technical',
        'account',
        'other',
    ];

    public const CONTACT_CHANNELS = ['app', 'email', 'phone', 'whatsapp'];

    public function authorize(): bool
    {
        return $this->user()?->role === 'customer';
    }

    protected function prepareForValidation(): void
    {
        foreach (['title', 'description'] as $field) {
            if ($this->has($field) && is_string($this->input($field))) {
                $this->merge([$field => trim($this->input($field))]);
            }
        }
    }

    public function rules(): array
    {
        return [
            'complaint_type' => ['required', 'string', Rule::in(self::TYPES)],
            'title' => ['required', 'string', 'min:4', 'max:180'],
            'description' => ['required', 'string', 'min:10', 'max:5000'],
            'preferred_contact' => ['nullable', 'string', Rule::in(self::CONTACT_CHANNELS)],
            'consent' => ['required', 'accepted'],
            'order_id' => ['nullable', 'integer', 'exists:orders,id'],
            'service_request_id' => ['nullable', 'integer', 'exists:service_requests,id'],
            'vendor_id' => ['nullable', 'integer', 'exists:vendors,id'],
            'attachment_url' => ['nullable', 'url', 'max:1000', new InternalAttachmentUrl()],
            'attachment_name' => ['nullable', 'string', 'max:255'],
        ];
    }

    public function messages(): array
    {
        return [
            'complaint_type.in' => 'نوع الشكوى غير مدعوم.',
            'description.min' => 'يجب أن يحتوي وصف المشكلة على 10 أحرف على الأقل.',
            'consent.accepted' => 'يجب الموافقة على مشاركة البيانات اللازمة لمعالجة الشكوى.',
            'attachment_url.url' => 'رابط المرفق غير صالح.',
        ];
    }
}
