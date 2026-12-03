<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class CategoryResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $locale = in_array($request->header('Accept-Language'), ['en', 'ar'], true)
            ? (string) $request->header('Accept-Language')
            : 'ar';

        $productCount = $this->when(isset($this->products_count), (int) $this->products_count);
        $serviceCount = $this->when(isset($this->services_count), (int) $this->services_count);

        return [
            'id' => $this->id,
            'name' => $this->displayName($locale),
            'name_ar' => $this->name,
            'name_en' => $this->name_en,
            'icon' => $this->icon,
            'image' => $this->image,
            'description' => $this->displayDescription($locale),
            'description_ar' => $this->description,
            'description_en' => $this->description_en,
            'parent_id' => $this->parent_id,
            'category_type' => $this->category_type,
            'level' => (int) $this->level,
            'sort_order' => (int) $this->sort_order,
            'status' => $this->status,
            'product_count' => $productCount,
            'service_count' => $serviceCount,
            'products_count' => $productCount,
            'services_count' => $serviceCount,
            'children' => $this->relationLoaded('children')
                ? CategoryResource::collection($this->children)->resolve()
                : null,
        ];
    }
}
