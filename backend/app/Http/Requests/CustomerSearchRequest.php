<?php

declare(strict_types=1);

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CustomerSearchRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'q' => ['nullable', 'string', 'min:1', 'max:100', 'required_without:category_id'],
            'type' => ['sometimes', Rule::in(['all', 'product', 'service', 'vendor'])],
            'category_id' => ['sometimes', 'integer', 'exists:categories,id'],
            'section_id' => ['sometimes', 'integer', 'exists:categories,id'],
            'sub_category_id' => ['sometimes', 'integer', 'exists:categories,id'],
            'brand' => ['sometimes', 'string', 'max:120'],
            'city' => ['sometimes', 'string', 'max:120'],
            'min_price' => ['sometimes', 'numeric', 'min:0'],
            'max_price' => ['sometimes', 'numeric', 'gte:min_price'],
            'availability' => ['sometimes', Rule::in(['available', 'unavailable', 'all'])],
            'verified_vendor' => ['sometimes', 'boolean'],
            'bestseller' => ['sometimes', 'boolean'],
            'offers' => ['sometimes', 'boolean'],
            'min_vendor_rating' => ['sometimes', 'numeric', 'min:0', 'max:5'],
            'sort' => ['sometimes', Rule::in(['newest', 'price_asc', 'price_desc', 'rating', 'bestseller'])],
            'page' => ['sometimes', 'integer', 'min:1'],
            'limit' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ];
    }
}
