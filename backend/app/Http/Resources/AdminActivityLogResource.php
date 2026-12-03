<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Resources\Json\JsonResource;

class AdminActivityLogResource extends JsonResource
{
    public function toArray($request): array
    {
        return ['id' => $this->id, 'action' => $this->action, 'description' => $this->description, 'user' => $this->user ? ['id' => $this->user->id, 'name' => $this->user->name, 'email' => $this->user->email] : null, 'subject_type' => $this->subject_type, 'subject_id' => $this->subject_id, 'ip_address' => $this->ip_address, 'metadata' => $this->metadata, 'created_at' => $this->created_at?->toIso8601String()];
    }
}
