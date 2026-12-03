<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Hybrid courier matching engine tables.
 *
 * `delivery_offers`     - one pending offer per (delivery, driver) attempt. The
 *                         backend owns the lifecycle (accept/reject/expiry); the
 *                         driver app never decides assignment.
 * `delivery_matching_logs` - full audit trail of evaluation, scoring, ranking,
 *                         offers and manual intervention for algorithm analytics.
 */
return new class extends Migration
{
    public function up(): void
    {
        // Safe guard: never drops existing tables or columns.
        if (!Schema::hasTable('delivery_offers')) {
            Schema::create('delivery_offers', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_id')->constrained('deliveries')->cascadeOnDelete();
            $table->foreignId('delivery_driver_id')->nullable()->constrained('delivery_drivers')->nullOnDelete();
            $table->string('status', 20)->default('pending')->index();
            $table->decimal('score', 6, 2)->default(0);
            $table->unsignedTinyInteger('rank')->default(0);
            $table->string('reason', 255)->nullable();
            $table->timestamp('offered_at')->nullable();
            $table->timestamp('expires_at')->nullable()->index();
            $table->timestamp('responded_at')->nullable();
            $table->timestamps();

            $table->index(['delivery_id', 'status'], 'delivery_offers_delivery_status_index');
            $table->index(['delivery_driver_id', 'status'], 'delivery_offers_driver_status_index');
            });
        }

        if (!Schema::hasTable('delivery_matching_logs')) {
            Schema::create('delivery_matching_logs', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_id')->constrained('deliveries')->cascadeOnDelete();
            $table->foreignId('delivery_driver_id')->nullable()->constrained('delivery_drivers')->nullOnDelete();
            $table->boolean('excluded')->default(false)->index();
            $table->string('exclusion_reason', 255)->nullable();
            $table->string('event', 40)->index();
            $table->unsignedTinyInteger('candidate_rank')->default(0);
            $table->decimal('score_eta', 6, 2)->default(0);
            $table->decimal('score_rating', 6, 2)->default(0);
            $table->decimal('score_completion', 6, 2)->default(0);
            $table->decimal('score_acceptance', 6, 2)->default(0);
            $table->decimal('score_workload', 6, 2)->default(0);
            $table->decimal('score_gps', 6, 2)->default(0);
            $table->decimal('total_score', 6, 2)->default(0);
            $table->unsignedBigInteger('offer_id')->nullable();
            $table->json('details')->nullable();
            $table->timestamps();

            $table->index(['delivery_id', 'created_at'], 'delivery_matching_logs_delivery_time_index');
            });
        }
    }


    public function down(): void
    {
        Schema::dropIfExists('delivery_matching_logs');
        Schema::dropIfExists('delivery_offers');
    }
};
