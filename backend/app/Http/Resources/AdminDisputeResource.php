<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Resources\Json\JsonResource;

class AdminDisputeResource extends JsonResource
{
    public function toArray($request): array
    {
        return ['id' => $this->id, 'case_number' => $this->case_number, 'complaint_id' => $this->complaint_id, 'order_id' => $this->order_id, 'service_request_id' => $this->service_request_id, 'customer' => $this->customer ? ['id' => $this->customer->id, 'name' => $this->customer->name, 'email' => $this->customer->email] : null, 'vendor' => $this->vendor ? ['id' => $this->vendor->id, 'store_name' => $this->vendor->store_name] : null, 'priority' => $this->priority, 'status' => $this->status, 'decision' => $this->decision, 'resolution' => $this->resolution, 'refund_amount' => (float) $this->refund_amount, 'vendor_liability_amount' => (float) $this->vendor_liability_amount, 'evidence_url' => $this->evidence_url, 'evidence_name' => $this->evidence_name, 'decided_by' => $this->decider?->name, 'decided_at' => $this->decided_at?->toIso8601String(), 'created_at' => $this->created_at?->toIso8601String()];
    }
}
