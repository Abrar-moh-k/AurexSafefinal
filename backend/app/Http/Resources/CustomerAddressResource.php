<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class CustomerAddressResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return ['id' => $this->id, 'label' => $this->label, 'governorate' => $this->governorate, 'city' => $this->city, 'district' => $this->district, 'street' => $this->street, 'details' => $this->details, 'latitude' => $this->latitude, 'longitude' => $this->longitude, 'is_default' => (bool) $this->is_default, 'created_at' => $this->created_at?->toIso8601String(), 'updated_at' => $this->updated_at?->toIso8601String()];
    }
}
