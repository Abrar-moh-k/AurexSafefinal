<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table): void {
            $table->text('packing_notes')->nullable();
            $table->timestamp('ready_for_pickup_at')->nullable();
            $table->text('vendor_cancellation_reason')->nullable();
        });

        Schema::table('service_requests', function (Blueprint $table): void {
            $table->string('site_city', 100)->nullable();
            $table->string('site_address', 300)->nullable();
            $table->decimal('quoted_price', 12, 2)->nullable();
            $table->text('quote_notes')->nullable();
            $table->string('quote_status', 30)->default('not_required');
            $table->text('rejection_reason')->nullable();
            $table->text('reschedule_reason')->nullable();
        });

        Schema::create('service_visit_reports', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('service_request_id')->constrained('service_requests')->cascadeOnDelete();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->string('report_number', 48)->unique();
            $table->string('technician_name', 160);
            $table->string('technician_phone', 40)->nullable();
            $table->string('visit_status', 40)->default('completed');
            $table->text('findings');
            $table->text('actions_taken');
            $table->text('recommendations')->nullable();
            $table->string('safety_compliance_result', 40)->default('compliant');
            $table->date('next_inspection_due_at')->nullable();
            $table->json('before_images')->nullable();
            $table->json('after_images')->nullable();
            $table->string('report_pdf_url', 500)->nullable();
            $table->timestamp('customer_acknowledged_at')->nullable();
            $table->timestamps();

            $table->index(['vendor_id', 'created_at']);
        });

        Schema::create('quote_requests', function (Blueprint $table): void {
            $table->id();
            $table->string('rfq_number', 48)->unique();
            $table->foreignId('customer_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('target_vendor_id')->nullable()->constrained('vendors')->nullOnDelete();
            $table->foreignId('category_id')->nullable()->constrained('categories')->nullOnDelete();
            $table->string('title', 200);
            $table->string('organization_name', 180)->nullable();
            $table->text('description');
            $table->json('items');
            $table->json('attachments')->nullable();
            $table->string('delivery_city', 100);
            $table->string('delivery_address', 300)->nullable();
            $table->date('required_by_date')->nullable();
            $table->decimal('budget_estimate', 12, 2)->nullable();
            $table->string('currency', 3)->default('SAR');
            $table->string('status', 30)->default('open')->index();
            $table->timestamps();

            $table->index(['target_vendor_id', 'status']);
        });

        Schema::create('vendor_quotations', function (Blueprint $table): void {
            $table->id();
            $table->string('quotation_number', 48)->unique();
            $table->foreignId('quote_request_id')->constrained('quote_requests')->cascadeOnDelete();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->decimal('subtotal', 12, 2);
            $table->decimal('tax_amount', 12, 2)->default(0);
            $table->decimal('shipping_fee', 12, 2)->default(0);
            $table->decimal('discount_amount', 12, 2)->default(0);
            $table->decimal('total_amount', 12, 2);
            $table->string('currency', 3)->default('SAR');
            $table->unsignedSmallInteger('delivery_days')->default(3);
            $table->unsignedSmallInteger('validity_days')->default(15);
            $table->date('valid_until');
            $table->text('warranty_terms')->nullable();
            $table->string('payment_terms', 200)->nullable();
            $table->text('technical_notes')->nullable();
            $table->string('attachment_url', 500)->nullable();
            $table->string('status', 40)->default('submitted')->index();
            $table->foreignId('converted_order_id')->nullable()->constrained('orders')->nullOnDelete();
            $table->timestamp('submitted_at')->nullable();
            $table->timestamp('responded_at')->nullable();
            $table->timestamps();

            $table->unique(['quote_request_id', 'vendor_id'], 'vendor_quote_req_unique');
        });

        Schema::create('vendor_quotation_items', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('vendor_quotation_id')->constrained('vendor_quotations')->cascadeOnDelete();
            $table->foreignId('product_id')->nullable()->constrained('products')->nullOnDelete();
            $table->foreignId('service_id')->nullable()->constrained('services')->nullOnDelete();
            $table->string('item_name', 180);
            $table->string('description', 500)->nullable();
            $table->string('unit', 40)->default('piece');
            $table->unsignedInteger('quantity');
            $table->decimal('unit_price', 12, 2);
            $table->decimal('line_total', 12, 2);
            $table->unsignedSmallInteger('warranty_months')->default(0);
            $table->timestamps();
        });

        Schema::create('product_returns', function (Blueprint $table): void {
            $table->id();
            $table->string('return_number', 48)->unique();
            $table->foreignId('order_id')->constrained('orders')->cascadeOnDelete();
            $table->foreignId('customer_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->string('return_type', 40)->default('return');
            $table->string('reason', 255);
            $table->text('customer_notes')->nullable();
            $table->json('evidence_images')->nullable();
            $table->string('status', 40)->default('requested')->index();
            $table->text('vendor_response_notes')->nullable();
            $table->text('inspection_notes')->nullable();
            $table->boolean('restock_approved')->default(false);
            $table->decimal('requested_refund_amount', 12, 2)->default(0);
            $table->decimal('approved_refund_amount', 12, 2)->default(0);
            $table->foreignId('refund_request_id')->nullable()->constrained('refund_requests')->nullOnDelete();
            $table->foreignId('dispute_id')->nullable()->constrained('disputes')->nullOnDelete();
            $table->foreignId('reviewed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('reviewed_at')->nullable();
            $table->timestamp('received_at')->nullable();
            $table->timestamp('completed_at')->nullable();
            $table->timestamps();

            $table->index(['vendor_id', 'status']);
        });

        Schema::create('product_return_items', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('product_return_id')->constrained('product_returns')->cascadeOnDelete();
            $table->foreignId('order_item_id')->constrained('order_items')->cascadeOnDelete();
            $table->foreignId('product_id')->nullable()->constrained('products')->nullOnDelete();
            $table->string('product_name', 180);
            $table->unsignedInteger('quantity');
            $table->decimal('unit_price', 12, 2);
            $table->decimal('line_total', 12, 2);
            $table->string('condition_status', 30)->default('unopened');
            $table->unsignedInteger('restocked_quantity')->default(0);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('product_return_items');
        Schema::dropIfExists('product_returns');
        Schema::dropIfExists('vendor_quotation_items');
        Schema::dropIfExists('vendor_quotations');
        Schema::dropIfExists('quote_requests');
        Schema::dropIfExists('service_visit_reports');

        Schema::table('service_requests', function (Blueprint $table): void {
            $table->dropColumn([
                'site_city',
                'site_address',
                'quoted_price',
                'quote_notes',
                'quote_status',
                'rejection_reason',
                'reschedule_reason',
            ]);
        });

        Schema::table('orders', function (Blueprint $table): void {
            $table->dropColumn([
                'packing_notes',
                'ready_for_pickup_at',
                'vendor_cancellation_reason',
            ]);
        });
    }
};
