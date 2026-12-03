<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('delivery_drivers', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained('users')->cascadeOnDelete();
            $table->string('city', 120)->nullable();
            $table->string('area', 120)->nullable();
            $table->string('vehicle_type', 80)->nullable();
            $table->string('vehicle_number', 80)->nullable();
            $table->json('identity_data')->nullable();
            $table->string('status', 30)->default('pending')->index();
            $table->boolean('is_available')->default(false)->index();
            $table->timestamps();
        });

        Schema::create('deliveries', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('order_id')->unique()->constrained('orders')->cascadeOnDelete();
            $table->foreignId('delivery_driver_id')->nullable()->constrained('delivery_drivers')->nullOnDelete();
            $table->foreignId('pickup_vendor_id')->nullable()->constrained('vendors')->nullOnDelete();
            $table->json('pickup_address')->nullable();
            $table->decimal('pickup_latitude', 10, 7)->nullable();
            $table->decimal('pickup_longitude', 10, 7)->nullable();
            $table->json('delivery_address');
            $table->decimal('delivery_latitude', 10, 7)->nullable();
            $table->decimal('delivery_longitude', 10, 7)->nullable();
            $table->string('status', 40)->default('unassigned')->index();
            $table->decimal('delivery_fee', 12, 2)->default(0);
            $table->timestamp('assigned_at')->nullable();
            $table->timestamp('accepted_at')->nullable();
            $table->timestamp('picked_up_at')->nullable();
            $table->timestamp('out_for_delivery_at')->nullable();
            $table->timestamp('arrived_at')->nullable();
            $table->timestamp('delivered_at')->nullable();
            $table->string('delivery_otp_hash', 255)->nullable();
            $table->timestamp('delivery_otp_expires_at')->nullable();
            $table->timestamps();
            $table->index(['delivery_driver_id', 'status']);
        });

        Schema::create('delivery_status_logs', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_id')->constrained('deliveries')->cascadeOnDelete();
            $table->foreignId('actor_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('from_status', 40)->nullable();
            $table->string('to_status', 40);
            $table->text('note')->nullable();
            $table->timestamps();
            $table->index(['delivery_id', 'created_at']);
        });

        Schema::create('delivery_proofs', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_id')->constrained('deliveries')->cascadeOnDelete();
            $table->foreignId('verified_by_user_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('method', 30)->default('otp');
            $table->string('reference', 500)->nullable();
            $table->timestamp('verified_at')->nullable();
            $table->timestamps();
        });

        Schema::create('delivery_earnings', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_id')->unique()->constrained('deliveries')->cascadeOnDelete();
            $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
            $table->decimal('amount', 12, 2)->default(0);
            $table->string('status', 30)->default('pending')->index();
            $table->timestamp('paid_at')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('delivery_earnings');
        Schema::dropIfExists('delivery_proofs');
        Schema::dropIfExists('delivery_status_logs');
        Schema::dropIfExists('deliveries');
        Schema::dropIfExists('delivery_drivers');
    }
};
