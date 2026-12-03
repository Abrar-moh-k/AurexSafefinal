<?php

declare(strict_types=1);

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class VendorProductRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'min:2', 'max:180'],
            'subtitle' => ['nullable', 'string', 'max:220'],
            'brand' => ['nullable', 'string', 'max:120'],
            'model_number' => ['nullable', 'string', 'max:120'],
            'barcode' => ['nullable', 'string', 'max:80'],
            'unit' => ['nullable', 'string', 'max:40'],
            'min_order_quantity' => ['nullable', 'integer', 'min:1', 'max:100000'],
            'max_order_quantity' => ['nullable', 'integer', 'gte:min_order_quantity'],
            'description' => ['required', 'string', 'min:10', 'max:5000'],
            'category_id' => ['required', 'integer', 'exists:categories,id'],
            'category_ids' => ['nullable', 'array', 'max:10'],
            'category_ids.*' => ['integer', 'exists:categories,id', 'distinct'],
            'primary_category_id' => ['nullable', 'integer', 'exists:categories,id'],
            'price' => ['required', 'numeric', 'min:0.01'],
            'compare_at_price' => ['nullable', 'numeric', 'gt:price'],
            'promotion_starts_at' => ['nullable', 'date'],
            'promotion_ends_at' => ['nullable', 'date', 'after_or_equal:promotion_starts_at'],
            'tax_included' => ['nullable', 'boolean'],
            'currency' => ['nullable', 'string', 'size:3'],
            'stock_quantity' => ['required', 'integer', 'min:0'],
            'low_stock_threshold' => ['nullable', 'integer', 'min:0', 'max:100000'],
            'track_inventory' => ['nullable', 'boolean'],
            'allow_backorder' => ['nullable', 'boolean'],
            'sku' => ['nullable', 'string', 'max:80'],
            'image_url' => ['nullable', 'url', 'max:500'],
            'model_3d_url' => ['nullable', 'url', 'max:1000', function (string $attribute, mixed $value, \Closure $fail): void {
                $path = strtolower((string) parse_url((string) $value, PHP_URL_PATH));
                if (!str_ends_with($path, '.glb') && !str_ends_with($path, '.gltf')) {
                    $fail('يجب أن يكون ملف العرض ثلاثي الأبعاد بصيغة GLB أو GLTF.');
                }
            }],
            'catalog_pdf_url' => ['nullable', 'url', 'max:500'],
            'certification_pdf_url' => ['nullable', 'url', 'max:500'],
            'images' => ['nullable', 'array', 'max:10'],
            'images.*' => ['string', 'max:500'],
            'specifications' => ['nullable', 'array'],
            'safety_certifications' => ['nullable', 'array', 'max:20'],
            'safety_certifications.*' => ['string', 'max:80'],
            'country_of_origin' => ['nullable', 'string', 'max:80'],
            'manufacturer_name' => ['nullable', 'string', 'max:160'],
            'inspection_validity_months' => ['nullable', 'integer', 'min:1', 'max:240'],
            'installation_required' => ['nullable', 'boolean'],
            'warranty_months' => ['nullable', 'integer', 'min:0', 'max:240'],
            'warranty_terms' => ['nullable', 'string', 'max:2000'],
            'weight_kg' => ['nullable', 'numeric', 'min:0'],
            'length_cm' => ['nullable', 'numeric', 'min:0'],
            'width_cm' => ['nullable', 'numeric', 'min:0'],
            'height_cm' => ['nullable', 'numeric', 'min:0'],
            'visibility' => ['nullable', 'in:visible,hidden'],
            'variants' => ['nullable', 'array', 'max:30'],
            'variants.*.id' => ['nullable', 'integer', 'min:1', 'distinct'],
            'variants.*.name' => ['required_with:variants', 'string', 'max:120'],
            'variants.*.value' => ['required_with:variants', 'string', 'max:180'],
            'variants.*.sku' => ['nullable', 'string', 'max:80'],
            'variants.*.barcode' => ['nullable', 'string', 'max:80'],
            'variants.*.price' => ['nullable', 'numeric', 'min:0.01'],
            'variants.*.stock_quantity' => ['required_with:variants', 'integer', 'min:0'],
            'variants.*.low_stock_threshold' => ['nullable', 'integer', 'min:0'],
            'variants.*.image_url' => ['nullable', 'url', 'max:1000'],
            'variants.*.is_active' => ['nullable', 'boolean'],
        ];
    }
}
