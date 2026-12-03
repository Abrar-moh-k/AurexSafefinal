<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('services', function (Blueprint $table): void {
            $table->json('images')->nullable()->after('image_url');
            $table->json('inclusions')->nullable()->after('images');
            $table->json('coverage_areas')->nullable()->after('inclusions');
            $table->json('available_time_slots')->nullable()->after('coverage_areas');
            $table->unsignedInteger('duration_minutes')->nullable()->after('price_unit');
            $table->unsignedInteger('warranty_months')->nullable()->after('duration_minutes');
            $table->string('availability_status', 30)->default('available')->after('status');
        });

        Schema::create('service_requests', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('customer_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('service_id')->constrained('services')->cascadeOnDelete();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->string('request_number', 48)->unique();
            $table->text('request_details');
            $table->string('request_status', 40)->default('pending')->index();
            $table->timestamp('request_date')->nullable();
            $table->date('scheduled_date')->nullable();
            $table->string('scheduled_time', 40)->nullable();
            $table->unsignedInteger('estimated_duration_minutes')->nullable();
            $table->unsignedInteger('estimated_arrival_minutes')->nullable();
            $table->string('technician_name', 160)->nullable();
            $table->string('technician_avatar_url')->nullable();
            $table->string('technician_phone', 40)->nullable();
            $table->timestamp('completed_date')->nullable();
            $table->boolean('received_confirmation')->default(false);
            $table->timestamp('confirmed_at')->nullable();
            $table->timestamps();
            $table->index(['customer_id', 'request_status']);
            $table->index(['vendor_id', 'request_status']);
        });

        Schema::table('customer_notifications', function (Blueprint $table): void {
            $table->foreignId('service_request_id')->nullable()->after('order_id')->constrained('service_requests')->nullOnDelete();
            $table->index(['service_request_id', 'created_at']);
        });

        Schema::table('vendor_notifications', function (Blueprint $table): void {
            $table->foreignId('service_request_id')->nullable()->after('order_id')->constrained('service_requests')->nullOnDelete();
            $table->index(['service_request_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::table('vendor_notifications', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('service_request_id');
        });
        Schema::table('customer_notifications', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('service_request_id');
        });
        Schema::dropIfExists('service_requests');
        Schema::table('services', function (Blueprint $table): void {
            $table->dropColumn([
                'images',
                'inclusions',
                'coverage_areas',
                'available_time_slots',
                'duration_minutes',
                'warranty_months',
                'availability_status',
            ]);
        });
    }
};
