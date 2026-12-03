<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class VendorServiceResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'service_type' => $this->service_type ?? 'maintenance',
            'pricing_mode' => $this->pricing_mode ?? 'fixed',
            'description' => $this->description,
            'category_id' => $this->category_id,
            'category_name' => $this->category?->name,
            'price' => (float) $this->price,
            'price_unit' => $this->price_unit,
            'currency' => $this->currency ?? 'SAR',
            'image_url' => $this->image_url,
            'images' => $this->images ?? [],
            'inclusions' => $this->inclusions ?? [],
            'requirements' => $this->requirements ?? [],
            'coverage_areas' => $this->coverage_areas ?? [],
            'available_time_slots' => $this->available_time_slots ?? [],
            'duration_minutes' => (int) $this->duration_minutes,
            'warranty_months' => $this->warranty_months === null ? null : (int) $this->warranty_months,
            'sla_response_hours' => $this->sla_response_hours !== null ? (int) $this->sla_response_hours : null,
            'max_daily_bookings' => $this->max_daily_bookings !== null ? (int) $this->max_daily_bookings : null,
            'emergency_supported' => (bool) ($this->emergency_supported ?? false),
            'site_visit_required' => (bool) ($this->site_visit_required ?? true),
            'availability_status' => $this->availability_status,
            'rating' => (float) ($this->rating ?? 0),
            'reviews_count' => (int) ($this->reviews_count ?? 0),
            'status' => $this->status,
            'status_reason' => $this->status_reason,
            'approved_at' => $this->approved_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'available_actions' => $this->actions(),
        ];
    }

    private function actions(): array
    {
        return match ($this->status) {
            'pending' => ['view', 'edit', 'delete'],
            'approved' => ['view', 'edit', 'hide'],
            'rejected' => ['view', 'edit', 'resubmit', 'delete'],
            'suspended' => ['view'],
            default => ['view', 'edit', 'delete'],
        };
    }
}
