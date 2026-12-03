<?php

declare(strict_types=1);

namespace App\Http\Resources;

use App\Models\DeliveryReward;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin DeliveryReward */
class DeliveryRewardResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'title' => $this->title,
            'type' => $this->reward_type,
            'amount' => (float) $this->amount,
            'progress' => (float) $this->progress,
            'target' => (float) $this->target,
            'progress_percent' => $this->target > 0
                ? min(round(((float) $this->progress / (float) $this->target) * 100, 1), 100.0)
                : 0.0,
            'status' => $this->status,
            'starts_at' => $this->starts_at?->toIso8601String(),
            'ends_at' => $this->ends_at?->toIso8601String(),
            'awarded_at' => $this->awarded_at?->toIso8601String(),
        ];
    }
}
