<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Hardening batch for the customer app:
 *
 *  * keeps a real follow-up history for every complaint (the customer side had
 *    no way to show what happened after submission),
 *  * stores the customer's preferred contact channel and the explicit consent
 *    timestamp required before support data is forwarded to the vendor,
 *  * records when a phone number was proven (email already had
 *    `email_verified_at`), and
 *  * adds the inbox index used by the notifications screen (`unread` tab).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            if (!Schema::hasColumn('users', 'phone_verified_at')) {
                $table->timestamp('phone_verified_at')->nullable()->after('phone');
            }
        });

        Schema::table('complaints', function (Blueprint $table): void {
            if (!Schema::hasColumn('complaints', 'preferred_contact')) {
                $table->string('preferred_contact', 20)->nullable()->after('description');
            }
            if (!Schema::hasColumn('complaints', 'consent_at')) {
                $table->timestamp('consent_at')->nullable()->after('preferred_contact');
            }
        });

        if (!Schema::hasTable('complaint_updates')) {
            Schema::create('complaint_updates', function (Blueprint $table): void {
                $table->id();

                $table->foreignId('complaint_id')
                    ->constrained('complaints')
                    ->cascadeOnDelete();

                $table->string('status', 30);
                $table->text('note')->nullable();
                $table->string('actor_type', 20)->default('system');
                $table->unsignedBigInteger('actor_id')->nullable();

                $table->timestamps();

                $table->index(['complaint_id', 'created_at']);
            });
        }

        Schema::table('customer_notifications', function (Blueprint $table): void {
            $table->index(['customer_id', 'read_at'], 'customer_notifications_customer_read_index');
        });
    }

    public function down(): void
    {
        Schema::table('customer_notifications', function (Blueprint $table): void {
            $table->dropIndex('customer_notifications_customer_read_index');
        });

        Schema::dropIfExists('complaint_updates');

        Schema::table('complaints', function (Blueprint $table): void {
            $table->dropColumn(['preferred_contact', 'consent_at']);
        });

        Schema::table('users', function (Blueprint $table): void {
            $table->dropColumn('phone_verified_at');
        });
    }
};
