<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('products', function (Blueprint $table): void {
            $table->string('subtitle', 220)->nullable();
            $table->string('brand', 120)->nullable();
            $table->string('model_number', 120)->nullable();
            $table->string('barcode', 80)->nullable()->index();
            $table->string('unit', 40)->default('piece');
            $table->unsignedInteger('min_order_quantity')->default(1);
            $table->unsignedInteger('max_order_quantity')->nullable();
            $table->boolean('tax_included')->default(true);
            $table->unsignedInteger('low_stock_threshold')->default(5);
            $table->unsignedInteger('reserved_quantity')->default(0);
            $table->boolean('track_inventory')->default(true);
            $table->boolean('allow_backorder')->default(false);
            $table->decimal('weight_kg', 8, 3)->nullable();
            $table->decimal('length_cm', 8, 2)->nullable();
            $table->decimal('width_cm', 8, 2)->nullable();
            $table->decimal('height_cm', 8, 2)->nullable();
            $table->json('safety_certifications')->nullable();
            $table->string('country_of_origin', 80)->nullable();
            $table->string('manufacturer_name', 160)->nullable();
            $table->unsignedSmallInteger('inspection_validity_months')->nullable();
            $table->boolean('installation_required')->default(false);
            $table->string('catalog_pdf_url', 500)->nullable();
            $table->string('certification_pdf_url', 500)->nullable();
            $table->unsignedSmallInteger('warranty_months')->default(0);
            $table->text('warranty_terms')->nullable();
            $table->string('visibility', 20)->default('visible')->index();
        });

        Schema::table('product_variants', function (Blueprint $table): void {
            $table->unsignedInteger('reserved_quantity')->default(0);
            $table->unsignedInteger('low_stock_threshold')->default(3);
            $table->string('barcode', 80)->nullable();
        });

        Schema::table('services', function (Blueprint $table): void {
            $table->string('service_type', 40)->default('maintenance')->index();
            $table->string('pricing_mode', 30)->default('fixed');
            $table->boolean('emergency_supported')->default(false);
            $table->boolean('site_visit_required')->default(true);
            $table->json('requirements')->nullable();
            $table->unsignedSmallInteger('sla_response_hours')->nullable();
            $table->unsignedSmallInteger('max_daily_bookings')->nullable();
        });

        Schema::create('inventory_locations', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->string('name', 140);
            $table->string('code', 40);
            $table->string('type', 30)->default('warehouse');
            $table->string('city', 100);
            $table->string('address', 300)->nullable();
            $table->string('contact_phone', 40)->nullable();
            $table->boolean('is_default')->default(false);
            $table->boolean('is_active')->default(true);
            $table->timestamps();

            $table->unique(['vendor_id', 'code'], 'inv_loc_vendor_code_unique');
        });

        Schema::create('inventory_stocks', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('location_id')->constrained('inventory_locations')->cascadeOnDelete();
            $table->foreignId('product_id')->constrained('products')->cascadeOnDelete();
            $table->foreignId('product_variant_id')->nullable()->constrained('product_variants')->cascadeOnDelete();
            $table->integer('available_quantity')->default(0);
            $table->integer('reserved_quantity')->default(0);
            $table->integer('damaged_quantity')->default(0);
            $table->timestamps();

            $table->unique(['location_id', 'product_id', 'product_variant_id'], 'inv_stock_loc_prod_var_unique');
        });

        Schema::create('inventory_movements', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->foreignId('product_id')->constrained('products')->cascadeOnDelete();
            $table->foreignId('product_variant_id')->nullable()->constrained('product_variants')->nullOnDelete();
            $table->foreignId('location_id')->nullable()->constrained('inventory_locations')->nullOnDelete();
            $table->foreignId('target_location_id')->nullable()->constrained('inventory_locations')->nullOnDelete();
            $table->string('movement_type', 40)->index();
            $table->integer('quantity_change');
            $table->integer('quantity_before');
            $table->integer('quantity_after');
            $table->string('reason', 255);
            $table->text('notes')->nullable();
            $table->string('reference_type', 60)->nullable();
            $table->unsignedBigInteger('reference_id')->nullable();
            $table->foreignId('performed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();

            $table->index(['vendor_id', 'created_at']);
            $table->index(['product_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('inventory_movements');
        Schema::dropIfExists('inventory_stocks');
        Schema::dropIfExists('inventory_locations');

        Schema::table('services', function (Blueprint $table): void {
            $table->dropIndex(['service_type']);
            $table->dropColumn([
                'service_type',
                'pricing_mode',
                'emergency_supported',
                'site_visit_required',
                'requirements',
                'sla_response_hours',
                'max_daily_bookings',
            ]);
        });

        Schema::table('product_variants', function (Blueprint $table): void {
            $table->dropColumn(['reserved_quantity', 'low_stock_threshold', 'barcode']);
        });

        Schema::table('products', function (Blueprint $table): void {
            $table->dropIndex(['barcode']);
            $table->dropIndex(['visibility']);
            $table->dropColumn([
                'subtitle',
                'brand',
                'model_number',
                'barcode',
                'unit',
                'min_order_quantity',
                'max_order_quantity',
                'tax_included',
                'low_stock_threshold',
                'reserved_quantity',
                'track_inventory',
                'allow_backorder',
                'weight_kg',
                'length_cm',
                'width_cm',
                'height_cm',
                'safety_certifications',
                'country_of_origin',
                'manufacturer_name',
                'inspection_validity_months',
                'installation_required',
                'catalog_pdf_url',
                'certification_pdf_url',
                'warranty_months',
                'warranty_terms',
                'visibility',
            ]);
        });
    }
};
