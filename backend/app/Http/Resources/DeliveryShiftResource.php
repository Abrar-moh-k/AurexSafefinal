<?php

declare(strict_types=1);

namespace App\Http\Resources;

use App\Models\DeliveryShift;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin DeliveryShift */
class DeliveryShiftResource extends JsonResource
{
    public function __construct($resource, private readonly ?int $driverId = null)
    {
        parent::__construct($resource);
    }

    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'zone' => $this->zone,
            'start_at' => $this->start_at?->toIso8601String(),
            'end_at' => $this->end_at?->toIso8601String(),
            'status' => $this->status,
            'status_label' => match ($this->status) {
                'booked' => 'محجوزة',
                'in_progress' => 'قيد التنفيذ',
                'completed' => 'مكتملة',
                'missed' => 'فائتة',
                default => 'متاحة',
            },
            'is_mine' => $this->driverId !== null && $this->delivery_driver_id === $this->driverId,
            'duration_hours' => $this->start_at !== null && $this->end_at !== null
                ? round($this->start_at->diffInMinutes($this->end_at) / 60, 2)
                : null,
            'started_at' => $this->started_at?->toIso8601String(),
            'ended_at' => $this->ended_at?->toIso8601String(),
        ];
    }
}
