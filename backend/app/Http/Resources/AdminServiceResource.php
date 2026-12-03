<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminServiceResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return ['id' => $this->id, 'name' => $this->name, 'description' => $this->description, 'price' => (float) $this->price, 'price_unit' => $this->price_unit, 'currency' => $this->currency, 'image_url' => $this->image_url, 'rating' => (float) $this->rating, 'reviews_count' => $this->reviews_count, 'duration_minutes' => $this->duration_minutes, 'availability_status' => $this->availability_status, 'status' => $this->status, 'status_reason' => $this->status_reason, 'approved_at' => $this->approved_at?->toIso8601String(), 'suspended_at' => $this->suspended_at?->toIso8601String(), 'created_at' => $this->created_at?->toIso8601String(), 'vendor' => $this->whenLoaded('vendor', fn (): ?array => $this->vendor === null ? null : ['id' => $this->vendor->id, 'store_name' => $this->vendor->store_name, 'status' => $this->vendor->status, 'user_name' => $this->vendor->user?->name]), 'category' => $this->whenLoaded('category', fn (): ?array => $this->category === null ? null : ['id' => $this->category->id, 'name' => $this->category->name])];
    }
}
