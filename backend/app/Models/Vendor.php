<?php

declare(strict_types=1);

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Vendor extends Model
{
    use HasFactory;

    public const ONBOARDING_STATES = [
        'draft',
        'email_pending',
        'phone_pending',
        'profile_incomplete',
        'documents_pending',
        'submitted',
        'under_review',
        'additional_information_required',
        'resubmission_required',
        'approved',
        'active',
        'rejected',
        'suspended',
        'expired',
    ];

    protected $fillable = [
        'user_id',
        'store_name',
        'store_description',
        'business_type',
        'logo_url',
        'banner_url',
        'status',
        'onboarding_status',
        'onboarding_step',
        'completion_percentage',
        'legal_business_name',
        'trade_name_ar',
        'trade_name_en',
        'store_slug',
        'commercial_registration_number',
        'commercial_registration_issue_date',
        'commercial_registration_expiry_date',
        'tax_number',
        'is_vat_registered',
        'municipality_license_number',
        'practitioner_license_number',
        'country',
        'region',
        'city',
        'district',
        'street_address',
        'postal_code',
        'national_address',
        'latitude',
        'longitude',
        'support_email',
        'support_phone',
        'whatsapp_phone',
        'website_url',
        'covered_cities',
        'working_hours',
        'offers_products',
        'offers_services',
        'emergency_service_supported',
        'order_preparation_hours',
        'shipping_partner_preference',
        'warehouse_address',
        'return_policy_ar',
        'warranty_policy_ar',
        'cancellation_policy_ar',
        'installation_terms_ar',
        'service_sla_hours',
        'email_verified_at',
        'phone_verified_at',
        'submitted_at',
        'under_review_at',
        'additional_info_requested_at',
        'additional_info_notes',
        'additional_info_items',
        'compliance_expired_at',
        'terms_accepted_at',
        'status_reason',
        'approved_at',
        'suspended_at',
    ];

    protected static function booted(): void
    {
        static::creating(function (Vendor $vendor): void {
            if (($vendor->status ?? 'active') === 'active' && empty($vendor->attributes['onboarding_status'])) {
                $vendor->onboarding_status = 'active';
                $vendor->completion_percentage = $vendor->completion_percentage ?: 100;
            } elseif (($vendor->status ?? null) === 'pending' && empty($vendor->attributes['onboarding_status'])) {
                $vendor->onboarding_status = 'draft';
            }
        });
    }

    protected function casts(): array
    {
        return [
            'onboarding_step' => 'integer',
            'completion_percentage' => 'integer',
            'is_vat_registered' => 'boolean',
            'offers_products' => 'boolean',
            'offers_services' => 'boolean',
            'emergency_service_supported' => 'boolean',
            'order_preparation_hours' => 'integer',
            'service_sla_hours' => 'integer',
            'latitude' => 'decimal:7',
            'longitude' => 'decimal:7',
            'covered_cities' => 'array',
            'working_hours' => 'array',
            'additional_info_items' => 'array',
            'commercial_registration_issue_date' => 'date',
            'commercial_registration_expiry_date' => 'date',
            'email_verified_at' => 'datetime',
            'phone_verified_at' => 'datetime',
            'submitted_at' => 'datetime',
            'under_review_at' => 'datetime',
            'additional_info_requested_at' => 'datetime',
            'compliance_expired_at' => 'datetime',
            'approved_at' => 'datetime',
            'suspended_at' => 'datetime',
            'terms_accepted_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function wallet(): HasOne
    {
        return $this->hasOne(VendorWallet::class);
    }

    public function representative(): HasOne
    {
        return $this->hasOne(VendorRepresentative::class);
    }

    public function documents(): HasMany
    {
        return $this->hasMany(VendorDocument::class);
    }

    public function bankAccounts(): HasMany
    {
        return $this->hasMany(VendorBankAccount::class);
    }

    public function primaryBankAccount(): HasOne
    {
        return $this->hasOne(VendorBankAccount::class)->where('is_primary', true)->latestOfMany();
    }

    public function contactVerifications(): HasMany
    {
        return $this->hasMany(VendorContactVerification::class);
    }

    public function onboardingReviews(): HasMany
    {
        return $this->hasMany(VendorOnboardingReview::class);
    }

    public function categoryQualifications(): HasMany
    {
        return $this->hasMany(VendorCategoryQualification::class);
    }

    public function inventoryLocations(): HasMany
    {
        return $this->hasMany(InventoryLocation::class);
    }

    public function inventoryMovements(): HasMany
    {
        return $this->hasMany(InventoryMovement::class);
    }

    public function quotations(): HasMany
    {
        return $this->hasMany(VendorQuotation::class);
    }

    public function productReturns(): HasMany
    {
        return $this->hasMany(ProductReturn::class);
    }

    public function commissionEntries(): HasMany
    {
        return $this->hasMany(CommissionEntry::class);
    }

    public function products(): HasMany
    {
        return $this->hasMany(Product::class);
    }

    public function services(): HasMany
    {
        return $this->hasMany(Service::class);
    }
}
