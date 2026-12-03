<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminUserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'phone' => $this->phone,
            'profile_image' => $this->profile_image,
            'role' => $this->role,
            'status' => $this->status,
            'status_reason' => $this->status_reason,
            'email_verified_at' => $this->email_verified_at?->toIso8601String(),
            'last_login_at' => $this->last_login_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'status_changed_at' => $this->status_changed_at?->toIso8601String(),
            'vendor' => $this->whenLoaded('vendor', fn (): ?array => $this->vendor === null ? null : [
                'id' => $this->vendor->id,
                'store_name' => $this->vendor->store_name,
                'logo_url' => $this->vendor->logo_url,
                'status' => $this->vendor->status,
            ]),
        ];
    }
}
