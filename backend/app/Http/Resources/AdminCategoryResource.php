<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminCategoryResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'name_en' => $this->name_en,
            'icon' => $this->icon,
            'image' => $this->image,
            'description' => $this->description,
            'description_en' => $this->description_en,
            'parent_id' => $this->parent_id,
            'category_type' => $this->category_type,
            'level' => (int) $this->level,
            'status' => $this->status,
            'sort_order' => (int) $this->sort_order,
            'products_count' => $this->whenCounted('products'),
            'services_count' => $this->whenCounted('services'),
            'linked_products_count' => $this->whenCounted('productLinks'),
            'linked_services_count' => $this->whenCounted('serviceLinks'),
            'children_count' => $this->whenCounted('children'),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
