<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('vendors', function (Blueprint $table): void {
            if (!Schema::hasColumn('vendors', 'onboarding_status')) {
                $table->string('onboarding_status', 40)->default('draft')->index();
            }
            if (!Schema::hasColumn('vendors', 'onboarding_step')) {
                $table->unsignedTinyInteger('onboarding_step')->default(1);
            }
            if (!Schema::hasColumn('vendors', 'completion_percentage')) {
                $table->unsignedTinyInteger('completion_percentage')->default(0);
            }

            if (!Schema::hasColumn('vendors', 'legal_business_name')) {
                $table->string('legal_business_name', 200)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'trade_name_ar')) {
                $table->string('trade_name_ar', 180)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'trade_name_en')) {
                $table->string('trade_name_en', 180)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'store_slug')) {
                $table->string('store_slug', 190)->nullable()->unique();
            }

            if (!Schema::hasColumn('vendors', 'commercial_registration_number')) {
                $table->string('commercial_registration_number', 80)->nullable()->index();
            }
            if (!Schema::hasColumn('vendors', 'commercial_registration_issue_date')) {
                $table->date('commercial_registration_issue_date')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'commercial_registration_expiry_date')) {
                $table->date('commercial_registration_expiry_date')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'tax_number')) {
                $table->string('tax_number', 80)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'is_vat_registered')) {
                $table->boolean('is_vat_registered')->default(false);
            }
            if (!Schema::hasColumn('vendors', 'municipality_license_number')) {
                $table->string('municipality_license_number', 80)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'practitioner_license_number')) {
                $table->string('practitioner_license_number', 80)->nullable();
            }

            if (!Schema::hasColumn('vendors', 'country')) {
                $table->string('country', 10)->default('YE');
            }
            if (!Schema::hasColumn('vendors', 'region')) {
                $table->string('region', 120)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'city')) {
                $table->string('city', 120)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'district')) {
                $table->string('district', 120)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'street_address')) {
                $table->string('street_address', 255)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'postal_code')) {
                $table->string('postal_code', 30)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'national_address')) {
                $table->string('national_address', 160)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'latitude')) {
                $table->decimal('latitude', 10, 7)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'longitude')) {
                $table->decimal('longitude', 10, 7)->nullable();
            }

            if (!Schema::hasColumn('vendors', 'banner_url')) {
                $table->string('banner_url', 500)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'support_email')) {
                $table->string('support_email', 160)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'support_phone')) {
                $table->string('support_phone', 40)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'whatsapp_phone')) {
                $table->string('whatsapp_phone', 40)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'website_url')) {
                $table->string('website_url', 300)->nullable();
            }

            if (!Schema::hasColumn('vendors', 'covered_cities')) {
                $table->json('covered_cities')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'working_hours')) {
                $table->json('working_hours')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'offers_products')) {
                $table->boolean('offers_products')->default(true);
            }
            if (!Schema::hasColumn('vendors', 'offers_services')) {
                $table->boolean('offers_services')->default(false);
            }
            if (!Schema::hasColumn('vendors', 'emergency_service_supported')) {
                $table->boolean('emergency_service_supported')->default(false);
            }

            if (!Schema::hasColumn('vendors', 'order_preparation_hours')) {
                $table->unsignedSmallInteger('order_preparation_hours')->default(24);
            }
            if (!Schema::hasColumn('vendors', 'shipping_partner_preference')) {
                $table->string('shipping_partner_preference', 120)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'warehouse_address')) {
                $table->string('warehouse_address', 500)->nullable();
            }
            if (!Schema::hasColumn('vendors', 'return_policy_ar')) {
                $table->text('return_policy_ar')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'warranty_policy_ar')) {
                $table->text('warranty_policy_ar')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'cancellation_policy_ar')) {
                $table->text('cancellation_policy_ar')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'installation_terms_ar')) {
                $table->text('installation_terms_ar')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'service_sla_hours')) {
                $table->unsignedSmallInteger('service_sla_hours')->nullable();
            }

            if (!Schema::hasColumn('vendors', 'email_verified_at')) {
                $table->timestamp('email_verified_at')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'phone_verified_at')) {
                $table->timestamp('phone_verified_at')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'submitted_at')) {
                $table->timestamp('submitted_at')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'under_review_at')) {
                $table->timestamp('under_review_at')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'additional_info_requested_at')) {
                $table->timestamp('additional_info_requested_at')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'additional_info_notes')) {
                $table->text('additional_info_notes')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'additional_info_items')) {
                $table->json('additional_info_items')->nullable();
            }
            if (!Schema::hasColumn('vendors', 'compliance_expired_at')) {
                $table->timestamp('compliance_expired_at')->nullable();
            }
        });

        if (!Schema::hasTable('vendor_documents')) {
            Schema::create('vendor_documents', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->string('document_type', 80);
            $table->string('category_scope', 80)->nullable();
            $table->string('title', 180);
            $table->string('document_number', 100)->nullable();
            $table->string('disk', 30)->default('local');
            $table->string('file_path', 500);
            $table->string('original_name', 255);
            $table->string('mime_type', 100);
            $table->unsignedBigInteger('file_size')->default(0);
            $table->string('checksum_sha256', 64)->nullable();
            $table->date('issue_date')->nullable();
            $table->date('expiry_date')->nullable();
            $table->boolean('is_mandatory')->default(true);
            $table->string('verification_status', 40)->default('pending')->index();
            $table->text('rejection_reason')->nullable();
            $table->foreignId('reviewed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('reviewed_at')->nullable();
            $table->timestamp('expiry_notified_at')->nullable();
            $table->timestamps();

            $table->index(['vendor_id', 'document_type']);
            $table->index(['verification_status', 'expiry_date']);
            });
        }

        if (!Schema::hasTable('vendor_representatives')) {
            Schema::create('vendor_representatives', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('vendor_id')->unique()->constrained('vendors')->cascadeOnDelete();
            $table->string('full_name', 160);
            $table->string('job_title', 120);
            $table->string('national_id_type', 40)->default('national_id');
            $table->string('national_id_masked', 40);
            $table->string('national_id_hash', 64);
            $table->text('national_id_encrypted')->nullable();
            $table->date('national_id_expiry_date')->nullable();
            $table->string('phone', 40);
            $table->string('email', 160);
            $table->boolean('is_owner')->default(true);
            $table->foreignId('authorization_document_id')->nullable()->constrained('vendor_documents')->nullOnDelete();
            $table->timestamps();
            });
        }

        if (!Schema::hasTable('vendor_bank_accounts')) {
            Schema::create('vendor_bank_accounts', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->string('bank_name', 140);
            $table->string('beneficiary_name', 180);
            $table->text('iban_encrypted');
            $table->string('iban_masked', 40);
            $table->string('iban_last4', 4);
            $table->text('account_number_encrypted')->nullable();
            $table->string('account_number_last4', 4)->nullable();
            $table->string('swift_code', 20)->nullable();
            $table->string('branch_name', 140)->nullable();
            $table->string('currency', 3)->default('SAR');
            $table->foreignId('bank_certificate_document_id')->nullable()->constrained('vendor_documents')->nullOnDelete();
            $table->string('verification_status', 30)->default('pending')->index();
            $table->text('rejection_reason')->nullable();
            $table->boolean('is_primary')->default(true);
            $table->foreignId('verified_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('verified_at')->nullable();
            $table->timestamps();

            $table->index(['vendor_id', 'is_primary']);
            });
        }

        if (!Schema::hasTable('vendor_contact_verifications')) {
            Schema::create('vendor_contact_verifications', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->string('channel', 20);
            $table->string('target', 180);
            $table->string('code_hash');
            $table->unsignedTinyInteger('attempts')->default(0);
            $table->unsignedTinyInteger('max_attempts')->default(5);
            $table->unsignedTinyInteger('resend_count')->default(0);
            $table->timestamp('last_sent_at')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->timestamp('verified_at')->nullable();
            $table->timestamps();

            $table->index(['vendor_id', 'channel', 'verified_at']);
            });
        }

        if (!Schema::hasTable('vendor_onboarding_reviews')) {
            Schema::create('vendor_onboarding_reviews', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->foreignId('reviewer_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('action', 60)->index();
            $table->string('previous_status', 40)->nullable();
            $table->string('new_status', 40)->nullable();
            $table->text('notes')->nullable();
            $table->json('requested_items')->nullable();
            $table->json('metadata')->nullable();
            $table->timestamps();

            $table->index(['vendor_id', 'created_at']);
            });
        }

        if (!Schema::hasTable('vendor_category_qualifications')) {
            Schema::create('vendor_category_qualifications', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->foreignId('category_id')->constrained('categories')->cascadeOnDelete();
            $table->string('scope_type', 20)->default('product');
            $table->string('status', 30)->default('pending')->index();
            $table->foreignId('certificate_document_id')->nullable()->constrained('vendor_documents')->nullOnDelete();
            $table->text('notes')->nullable();
            $table->text('rejection_reason')->nullable();
            $table->foreignId('reviewed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('reviewed_at')->nullable();
            $table->timestamps();

            $table->unique(['vendor_id', 'category_id', 'scope_type'], 'vendor_cat_qual_unique');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('vendor_category_qualifications');
        Schema::dropIfExists('vendor_onboarding_reviews');
        Schema::dropIfExists('vendor_contact_verifications');
        Schema::dropIfExists('vendor_bank_accounts');
        Schema::dropIfExists('vendor_representatives');
        Schema::dropIfExists('vendor_documents');

        Schema::table('vendors', function (Blueprint $table): void {
            $table->dropUnique(['store_slug']);
            $table->dropIndex(['onboarding_status']);
            $table->dropIndex(['commercial_registration_number']);
            $table->dropColumn([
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
                'banner_url',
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
            ]);
        });
    }
};
