<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminVendorResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $user = $this->user;

        return [
            'id' => $this->id,
            'user_id' => $this->user_id,
            'store_name' => $this->store_name,
            'legal_business_name' => $this->legal_business_name,
            'trade_name_ar' => $this->trade_name_ar,
            'trade_name_en' => $this->trade_name_en,
            'business_type' => $this->business_type,
            'commercial_registration_number' => $this->commercial_registration_number,
            'commercial_registration_expiry_date' => $this->commercial_registration_expiry_date?->toDateString(),
            'tax_number' => $this->tax_number,
            'city' => $this->city ?: $user?->address_city,
            'street_address' => $this->street_address ?: $user?->address_details,
            'covered_cities' => $this->covered_cities ?? [],
            'offers_products' => (bool) ($this->offers_products ?? true),
            'offers_services' => (bool) ($this->offers_services ?? false),
            'logo_url' => $this->logo_url,
            'banner_url' => $this->banner_url,
            'status' => $this->effectiveStatus(),
            'vendor_status' => $this->status,
            'onboarding_status' => $this->onboarding_status ?? ($this->status === 'active' ? 'active' : 'draft'),
            'completion_percentage' => (int) ($this->completion_percentage ?? 0),
            'user_status' => $user?->status,
            'status_reason' => $user?->status_reason ?: $this->status_reason,
            'additional_info_notes' => $this->additional_info_notes,
            'additional_info_items' => $this->additional_info_items ?? [],
            'email_verified_at' => $this->email_verified_at?->toIso8601String(),
            'phone_verified_at' => $this->phone_verified_at?->toIso8601String(),
            'submitted_at' => $this->submitted_at?->toIso8601String(),
            'under_review_at' => $this->under_review_at?->toIso8601String(),
            'approved_at' => $this->approved_at?->toIso8601String(),
            'suspended_at' => $this->suspended_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'user' => $user === null ? null : [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'phone' => $user->phone,
                'profile_image' => $user->profile_image,
                'status' => $user->status,
                'last_login_at' => $user->last_login_at?->toIso8601String(),
            ],
            'representative' => $this->whenLoaded('representative', fn () => $this->representative === null ? null : [
                'id' => $this->representative->id,
                'full_name' => $this->representative->full_name,
                'job_title' => $this->representative->job_title,
                'national_id_type' => $this->representative->national_id_type,
                'national_id_masked' => $this->representative->national_id_masked,
                'national_id_expiry_date' => $this->representative->national_id_expiry_date?->toDateString(),
                'phone' => $this->representative->phone,
                'email' => $this->representative->email,
                'is_owner' => (bool) $this->representative->is_owner,
            ]),
            'documents' => $this->whenLoaded('documents', fn () => $this->documents->map(static fn ($d): array => [
                'id' => $d->id,
                'document_type' => $d->document_type,
                'title' => $d->title,
                'document_number' => $d->document_number,
                'original_name' => $d->original_name,
                'mime_type' => $d->mime_type,
                'file_size' => (int) $d->file_size,
                'issue_date' => $d->issue_date?->toDateString(),
                'expiry_date' => $d->expiry_date?->toDateString(),
                'verification_status' => $d->isExpired() ? 'expired' : $d->verification_status,
                'rejection_reason' => $d->rejection_reason,
                'reviewed_at' => $d->reviewed_at?->toIso8601String(),
            ])->values()->all()),
            'bank_accounts' => $this->whenLoaded('bankAccounts', fn () => $this->bankAccounts->map(static fn ($b): array => [
                'id' => $b->id,
                'bank_name' => $b->bank_name,
                'beneficiary_name' => $b->beneficiary_name,
                'iban_masked' => $b->iban_masked,
                'currency' => $b->currency,
                'verification_status' => $b->verification_status,
                'rejection_reason' => $b->rejection_reason,
                'is_primary' => (bool) $b->is_primary,
                'verified_at' => $b->verified_at?->toIso8601String(),
            ])->values()->all()),
            'onboarding_reviews' => $this->whenLoaded('onboardingReviews', fn () => $this->onboardingReviews->take(20)->map(static fn ($r): array => [
                'id' => $r->id,
                'action' => $r->action,
                'previous_status' => $r->previous_status,
                'new_status' => $r->new_status,
                'notes' => $r->notes,
                'requested_items' => $r->requested_items ?? [],
                'created_at' => $r->created_at?->toIso8601String(),
            ])->values()->all()),
            'metrics' => [
                'products' => $this->whenCounted('products'),
                'services' => $this->whenCounted('services'),
            ],
        ];
    }

    private function effectiveStatus(): string
    {
        if ($this->user?->status === 'suspended' || $this->status === 'suspended') {
            return 'suspended';
        }
        if ($this->user?->status === 'pending' || $this->status === 'pending') {
            return 'pending';
        }
        if ($this->user?->status === 'rejected' || $this->status === 'rejected') {
            return 'rejected';
        }
        return 'active';
    }
}
