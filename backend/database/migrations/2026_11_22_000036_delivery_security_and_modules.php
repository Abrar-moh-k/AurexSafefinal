<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * AurexSafe — Delivery security hardening + missing delivery modules.
 *
 * 1) OTP brute-force protection on deliveries (attempts + lockout).
 * 2) Driver location log (driver position must never overwrite pickup/delivery coords).
 * 3) Delivery notifications / shifts / payouts / documents / support / safety / rewards / ratings.
 * 4) Customer contact verification (email/phone change requires OTP).
 */
return new class extends Migration
{
    public function up(): void
    {
        // --- 1) OTP hardening -------------------------------------------------
        Schema::table('deliveries', function (Blueprint $table): void {
            if (!Schema::hasColumn('deliveries', 'delivery_otp_attempts')) {
            if (!Schema::hasColumn('deliveries', 'delivery_otp_attempts')) {
                $table->unsignedTinyInteger('delivery_otp_attempts')->default(0);
            }
            }
            if (!Schema::hasColumn('deliveries', 'delivery_otp_locked_until')) {
            if (!Schema::hasColumn('deliveries', 'delivery_otp_locked_until')) {
                $table->timestamp('delivery_otp_locked_until')->nullable();
            }
            }
        });

        // --- 2) Driver location log -------------------------------------------
        if (!Schema::hasTable('delivery_location_logs')) {
            Schema::create('delivery_location_logs', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
            $table->foreignId('delivery_id')->nullable()->constrained('deliveries')->nullOnDelete();
            $table->decimal('latitude', 10, 7);
            $table->decimal('longitude', 10, 7);
            $table->decimal('accuracy', 8, 2)->nullable();
            $table->decimal('speed', 8, 2)->nullable();
            $table->decimal('heading', 8, 2)->nullable();
            $table->timestamp('recorded_at')->useCurrent();
            $table->index(['delivery_driver_id', 'recorded_at']);
            $table->index(['delivery_id', 'recorded_at']);
            });
        }

        // --- 3a) Delivery notifications ---------------------------------------
        if (!Schema::hasTable('delivery_notifications')) {
            Schema::create('delivery_notifications', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
            $table->string('type', 40)->index();
            $table->string('title', 180);
            $table->text('body')->nullable();
            $table->string('reference_type', 40)->nullable();
            $table->unsignedBigInteger('reference_id')->nullable();
            $table->timestamp('read_at')->nullable();
            $table->timestamps();
            $table->index(['delivery_driver_id', 'read_at']);
            });
        }

        // --- 3b) Shifts ---------------------------------------------------------
        if (!Schema::hasTable('delivery_shifts')) {
            Schema::create('delivery_shifts', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_driver_id')->nullable()->constrained('delivery_drivers')->nullOnDelete();
            $table->string('zone', 120)->nullable();
            $table->timestamp('start_at')->nullable();
            $table->timestamp('end_at')->nullable();
            $table->string('status', 30)->default('available')->index();
            $table->timestamp('booked_at')->nullable();
            $table->timestamp('started_at')->nullable();
            $table->timestamp('ended_at')->nullable();
            $table->timestamps();
            $table->index(['status', 'start_at']);
            $table->index(['delivery_driver_id', 'start_at', 'end_at']);
            });
        }

        // --- 3c) Payouts --------------------------------------------------------
        if (!Schema::hasTable('delivery_payouts')) {
            Schema::create('delivery_payouts', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
            $table->decimal('amount', 12, 2);
            $table->decimal('fee', 12, 2)->default(0);
            $table->decimal('net_amount', 12, 2);
            $table->string('payment_method', 50)->default('bank_transfer');
            $table->string('reference', 120)->nullable()->unique();
            $table->string('status', 30)->default('pending')->index();
            $table->timestamp('requested_at')->useCurrent();
            $table->timestamp('processed_at')->nullable();
            $table->text('failure_reason')->nullable();
            $table->timestamps();
            $table->index(['delivery_driver_id', 'status']);
            });
        }

        // --- 3d) Documents ------------------------------------------------------
        if (!Schema::hasTable('delivery_documents')) {
            Schema::create('delivery_documents', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
            $table->string('document_type', 60)->index();
            $table->string('document_number', 120)->nullable();
            $table->string('file_path', 500)->nullable();
            $table->date('issued_at')->nullable();
            $table->date('expires_at')->nullable()->index();
            $table->string('review_status', 30)->default('pending')->index();
            $table->foreignId('reviewed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('reviewed_at')->nullable();
            $table->text('rejection_reason')->nullable();
            $table->timestamps();
            $table->index(['delivery_driver_id', 'document_type']);
            });
        }

        // --- 3e) Support tickets ------------------------------------------------
        if (!Schema::hasTable('delivery_support_tickets')) {
            Schema::create('delivery_support_tickets', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
            $table->foreignId('delivery_id')->nullable()->constrained('deliveries')->nullOnDelete();
            $table->string('ticket_number', 40)->unique();
            $table->string('category', 60)->index();
            $table->string('subject', 255);
            $table->text('description');
            $table->string('priority', 20)->default('normal')->index();
            $table->string('status', 30)->default('open')->index();
            $table->foreignId('assigned_admin_id')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('resolved_at')->nullable();
            $table->timestamps();
            $table->index(['delivery_driver_id', 'status']);
            });
        }

        if (!Schema::hasTable('delivery_support_messages')) {
            Schema::create('delivery_support_messages', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('ticket_id')->constrained('delivery_support_tickets')->cascadeOnDelete();
            $table->foreignId('sender_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('sender_type', 20)->default('driver');
            $table->text('message');
            $table->string('attachment_path', 500)->nullable();
            $table->timestamps();
            });
        }

        // --- 3f) Safety incidents -----------------------------------------------
        if (!Schema::hasTable('delivery_safety_incidents')) {
            Schema::create('delivery_safety_incidents', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
            $table->foreignId('delivery_id')->nullable()->constrained('deliveries')->nullOnDelete();
            $table->string('incident_type', 60)->index();
            $table->text('description')->nullable();
            $table->decimal('latitude', 10, 7)->nullable();
            $table->decimal('longitude', 10, 7)->nullable();
            $table->string('attachment_path', 500)->nullable();
            $table->string('status', 30)->default('open')->index();
            $table->timestamps();
            $table->index(['delivery_driver_id', 'created_at']);
            });
        }

        // --- 3g) Rewards ----------------------------------------------------------
        if (!Schema::hasTable('delivery_rewards')) {
            Schema::create('delivery_rewards', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
            $table->string('reward_type', 60)->index();
            $table->string('title', 255);
            $table->decimal('amount', 12, 2)->default(0);
            $table->decimal('progress', 12, 2)->default(0);
            $table->decimal('target', 12, 2)->default(0);
            $table->string('status', 30)->default('pending')->index();
            $table->timestamp('starts_at')->nullable();
            $table->timestamp('ends_at')->nullable();
            $table->timestamp('awarded_at')->nullable();
            $table->timestamps();
            $table->index(['delivery_driver_id', 'status']);
            });
        }

        // --- 3h) Ratings ------------------------------------------------------------
        if (!Schema::hasTable('delivery_ratings')) {
            Schema::create('delivery_ratings', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
            $table->foreignId('delivery_id')->unique()->constrained('deliveries')->cascadeOnDelete();
            $table->foreignId('customer_id')->nullable()->constrained('users')->nullOnDelete();
            $table->unsignedTinyInteger('rating');
            $table->text('comment')->nullable();
            $table->timestamps();
            $table->index(['delivery_driver_id', 'rating']);
            });
        }

        // --- 4) Customer contact verification ---------------------------------------
        if (!Schema::hasTable('customer_contact_verifications')) {
            Schema::create('customer_contact_verifications', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->string('channel', 20)->index(); // email | phone
            $table->string('new_value', 255);
            $table->string('code_hash', 255);
            $table->timestamp('expires_at');
            $table->unsignedTinyInteger('attempts')->default(0);
            $table->timestamp('verified_at')->nullable();
            $table->timestamps();
            $table->index(['user_id', 'channel', 'verified_at']);
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('customer_contact_verifications');
        Schema::dropIfExists('delivery_ratings');
        Schema::dropIfExists('delivery_rewards');
        Schema::dropIfExists('delivery_safety_incidents');
        Schema::dropIfExists('delivery_support_messages');
        Schema::dropIfExists('delivery_support_tickets');
        Schema::dropIfExists('delivery_documents');
        Schema::dropIfExists('delivery_payouts');
        Schema::dropIfExists('delivery_shifts');
        Schema::dropIfExists('delivery_notifications');
        Schema::dropIfExists('delivery_location_logs');
        Schema::table('deliveries', function (Blueprint $table): void {
            $table->dropColumn(['delivery_otp_attempts', 'delivery_otp_locked_until']);
        });
    }
};
