<?php

declare(strict_types=1);

namespace App\Http\Resources;

use App\Models\Favorite;
use App\Models\Service;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ServiceResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $images = $this->images ?: ($this->image_url ? [$this->image_url] : []);
        $vendor = $this->vendor;

        return [
            'id' => $this->id,
            'type' => 'service',
            'name' => $this->name,
            'description' => $this->description,
            'price' => (float) $this->price,
            'price_unit' => $this->price_unit,
            'currency' => $this->currency,
            'image_url' => $this->image_url,
            'images' => array_values($images),
            'inclusions' => array_values($this->inclusions ?: []),
            'coverage_areas' => array_values($this->coverage_areas ?: []),
            'available_time_slots' => array_values($this->available_time_slots ?: []),
            'duration_minutes' => $this->duration_minutes,
            'warranty_months' => $this->warranty_months,
            'availability_status' => $this->availability_status,
            'rating' => (float) $this->rating,
            'reviews_count' => (int) $this->reviews_count,
            'is_favorite' => $request->user() ? Favorite::query()->where(['customer_id' => $request->user()->id, 'favoritable_type' => Service::class, 'favoritable_id' => $this->id])->exists() : false,
            'vendor' => [
                'id' => $vendor?->id,
                'name' => $vendor?->store_name,
                'logo_url' => $vendor?->logo_url,
                'phone' => $vendor?->user?->phone,
                'rating' => (float) ($vendor?->rating ?? 0),
            ],
            'category' => [
                'id' => $this->category?->id,
                'name' => $this->category?->name,
            ],
        ];
    }
}
