<?php

declare(strict_types=1);

namespace App\Http\Resources;

use App\Models\Product;
use App\Models\Service;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class FavoriteResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $item = $this->favoritable;
        $type = $item instanceof Service ? 'service' : 'product';
        return [
            'id' => $this->id,
            'type' => $type,
            'item_id' => $this->favoritable_id,
            'item' => $item instanceof Service ? new ServiceResource($item) : ($item instanceof Product ? new ProductResource($item) : null),
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
