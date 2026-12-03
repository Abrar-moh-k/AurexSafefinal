<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ReviewResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'customer' => ['id' => $this->customer?->id, 'name' => $this->customer?->name],
            'rating' => (int) $this->rating,
            'title' => $this->title,
            'body' => $this->body,
            'status' => $this->status,
            'reviewable_type' => class_basename((string) $this->reviewable_type),
            'reviewable_id' => (int) $this->reviewable_id,
            'order_id' => $this->order_id,
            'service_request_id' => $this->service_request_id,
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
        ];
    }
}
