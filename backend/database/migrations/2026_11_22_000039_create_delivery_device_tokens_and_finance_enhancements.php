<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * AurexSafe Delivery — commercial-grade extensions:
 * 1) Push device tokens table (`delivery_device_tokens`).
 * 2) Detailed financial breakdown columns on `delivery_earnings`.
 * 3) Payout idempotency key on `delivery_payouts`.
 * 4) Driver application number & live shift timestamp on `delivery_drivers`.
 * 5) Idempotent offline location event identifier on `delivery_location_logs`.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('delivery_device_tokens')) {
            Schema::create('delivery_device_tokens', function (Blueprint $table): void {
                $table->id();
                $table->foreignId('delivery_driver_id')->constrained('delivery_drivers')->cascadeOnDelete();
                $table->string('device_token', 512);
                $table->string('platform', 20)->default('android')->index();
                $table->string('device_name', 120)->nullable();
                $table->timestamp('last_seen_at')->useCurrent();
                $table->timestamps();
                $table->index(['delivery_driver_id', 'platform']);
            });
        }

        Schema::table('delivery_earnings', function (Blueprint $table): void {
            if (!Schema::hasColumn('delivery_earnings', 'commission_amount')) {
                $table->decimal('commission_amount', 12, 2)->default(0)->after('amount');
            }
            if (!Schema::hasColumn('delivery_earnings', 'bonus_amount')) {
                $table->decimal('bonus_amount', 12, 2)->default(0)->after('commission_amount');
            }
            if (!Schema::hasColumn('delivery_earnings', 'deduction_amount')) {
                $table->decimal('deduction_amount', 12, 2)->default(0)->after('bonus_amount');
            }
            if (!Schema::hasColumn('delivery_earnings', 'net_amount')) {
                $table->decimal('net_amount', 12, 2)->nullable()->after('deduction_amount');
            }
        });

        Schema::table('delivery_payouts', function (Blueprint $table): void {
            if (!Schema::hasColumn('delivery_payouts', 'idempotency_key')) {
                $table->string('idempotency_key', 120)->nullable()->after('reference');
                $table->unique(['delivery_driver_id', 'idempotency_key'], 'delivery_payouts_driver_idempotency_unique');
            }
        });

        Schema::table('delivery_drivers', function (Blueprint $table): void {
            if (!Schema::hasColumn('delivery_drivers', 'application_number')) {
                $table->string('application_number', 40)->nullable()->unique()->after('user_id');
            }
            if (!Schema::hasColumn('delivery_drivers', 'shift_started_at')) {
                $table->timestamp('shift_started_at')->nullable()->after('is_available');
            }
        });

        Schema::table('delivery_location_logs', function (Blueprint $table): void {
            if (!Schema::hasColumn('delivery_location_logs', 'client_event_id')) {
                $table->string('client_event_id', 100)->nullable()->after('heading');
                $table->unique(['delivery_driver_id', 'client_event_id'], 'delivery_location_driver_event_unique');
            }
        });
    }

    public function down(): void
    {
        Schema::table('delivery_location_logs', function (Blueprint $table): void {
            if (Schema::hasColumn('delivery_location_logs', 'client_event_id')) {
                $table->dropUnique('delivery_location_driver_event_unique');
                $table->dropColumn('client_event_id');
            }
        });

        Schema::table('delivery_drivers', function (Blueprint $table): void {
            $cols = array_values(array_filter(
                ['application_number', 'shift_started_at'],
                static fn (string $c): bool => Schema::hasColumn('delivery_drivers', $c),
            ));
            if ($cols !== []) {
                $table->dropColumn($cols);
            }
        });

        Schema::table('delivery_payouts', function (Blueprint $table): void {
            if (Schema::hasColumn('delivery_payouts', 'idempotency_key')) {
                $table->dropUnique('delivery_payouts_driver_idempotency_unique');
                $table->dropColumn('idempotency_key');
            }
        });

        Schema::table('delivery_earnings', function (Blueprint $table): void {
            $cols = array_values(array_filter(
                ['commission_amount', 'bonus_amount', 'deduction_amount', 'net_amount'],
                static fn (string $c): bool => Schema::hasColumn('delivery_earnings', $c),
            ));
            if ($cols !== []) {
                $table->dropColumn($cols);
            }
        });

        Schema::dropIfExists('delivery_device_tokens');
    }
};
