<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('commission_rules')) {
            Schema::create('commission_rules', function (Blueprint $table): void {
                $table->id();
                $table->string('name', 160);
                $table->string('scope_type', 30)->default('global')->index();
                $table->foreignId('category_id')->nullable()->constrained()->nullOnDelete();
                $table->foreignId('vendor_id')->nullable()->constrained()->nullOnDelete();
                $table->decimal('product_rate', 5, 2)->default(0);
                $table->decimal('service_rate', 5, 2)->default(0);
                $table->string('status', 20)->default('active')->index();
                $table->date('effective_from')->nullable();
                $table->date('effective_to')->nullable();
                $table->foreignId('created_by')->nullable()->constrained('users')->nullOnDelete();
                $table->timestamps();
                $table->index(['scope_type', 'status']);
            });
        }

        if (!Schema::hasTable('commission_entries')) {
            Schema::create('commission_entries', function (Blueprint $table): void {
                $table->id();
                $table->foreignId('order_id')->nullable()->constrained()->nullOnDelete();
                $table->foreignId('service_request_id')->nullable()->constrained()->nullOnDelete();
                $table->foreignId('vendor_id')->constrained()->cascadeOnDelete();
                $table->foreignId('commission_rule_id')->nullable()->constrained()->nullOnDelete();
                $table->decimal('gross_amount', 12, 2);
                $table->decimal('commission_rate', 5, 2);
                $table->decimal('platform_amount', 12, 2);
                $table->decimal('vendor_amount', 12, 2);
                $table->string('status', 20)->default('pending')->index();
                $table->timestamp('calculated_at')->nullable();
                $table->timestamp('paid_at')->nullable();
                $table->json('metadata')->nullable();
                $table->timestamps();
                $table->index(['vendor_id', 'status']);
                $table->index(['order_id', 'service_request_id']);
            });
        }

        if (!Schema::hasTable('vendor_wallets')) {
            Schema::create('vendor_wallets', function (Blueprint $table): void {
                $table->id();
                $table->foreignId('vendor_id')->unique()->constrained()->cascadeOnDelete();
                $table->decimal('balance', 12, 2)->default(0);
                $table->decimal('pending_balance', 12, 2)->default(0);
                $table->decimal('lifetime_earnings', 12, 2)->default(0);
                $table->decimal('total_withdrawn', 12, 2)->default(0);
                $table->string('currency', 3)->default('SAR');
                $table->string('status', 20)->default('active')->index();
                $table->timestamps();
            });
        }

        if (!Schema::hasTable('wallet_transactions')) {
            Schema::create('wallet_transactions', function (Blueprint $table): void {
                $table->id();
                $table->foreignId('wallet_id')->constrained('vendor_wallets')->cascadeOnDelete();
                $table->foreignId('vendor_id')->constrained()->cascadeOnDelete();
                $table->string('type', 30)->index();
                $table->decimal('amount', 12, 2);
                $table->decimal('balance_after', 12, 2);
                $table->nullableMorphs('reference');
                $table->string('status', 20)->default('completed')->index();
                $table->string('description', 255)->nullable();
                $table->json('metadata')->nullable();
                $table->timestamps();
                $table->index(['vendor_id', 'created_at']);
            });
        }

        if (!Schema::hasTable('disputes')) {
            Schema::create('disputes', function (Blueprint $table): void {
                $table->id();
                $table->foreignId('complaint_id')->nullable()->unique()->constrained()->nullOnDelete();
                $table->foreignId('order_id')->nullable()->constrained()->nullOnDelete();
                $table->foreignId('service_request_id')->nullable()->constrained()->nullOnDelete();
                $table->foreignId('customer_id')->constrained('users')->cascadeOnDelete();
                $table->foreignId('vendor_id')->nullable()->constrained()->nullOnDelete();
                $table->string('case_number', 50)->unique();
                $table->string('priority', 20)->default('medium')->index();
                $table->string('status', 30)->default('new')->index();
                $table->text('decision')->nullable();
                $table->text('resolution')->nullable();
                $table->decimal('refund_amount', 12, 2)->default(0);
                $table->decimal('vendor_liability_amount', 12, 2)->default(0);
                $table->string('evidence_url')->nullable();
                $table->string('evidence_name')->nullable();
                $table->foreignId('decided_by')->nullable()->constrained('users')->nullOnDelete();
                $table->timestamp('decided_at')->nullable();
                $table->timestamps();
                $table->index(['customer_id', 'vendor_id', 'status']);
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('disputes');
        Schema::dropIfExists('wallet_transactions');
        Schema::dropIfExists('vendor_wallets');
        Schema::dropIfExists('commission_entries');
        Schema::dropIfExists('commission_rules');
    }
};