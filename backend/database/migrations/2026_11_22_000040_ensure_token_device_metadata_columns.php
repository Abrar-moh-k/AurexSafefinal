<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Repair migration for installs where `2026_11_22_000037_user_appearance_preferences`
 * is already recorded in the `migrations` table but the two token columns were
 * never created on the live database (e.g. the schema was imported from another
 * environment, or the earlier migration ran against a different database).
 *
 * Symptom it fixes: login fails with
 *   SQLSTATE[42S22]: Column not found: 1054 Unknown column 'device_identifier'
 *   ... update `personal_access_tokens` set `device_identifier` = ?, `platform` = ?
 *
 * The migration is idempotent: running it on an already-correct database only
 * records itself and changes nothing.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('personal_access_tokens')) {
            return;
        }

        $needsDeviceIdentifier = !Schema::hasColumn('personal_access_tokens', 'device_identifier');
        $needsPlatform = !Schema::hasColumn('personal_access_tokens', 'platform');

        if (!$needsDeviceIdentifier && !$needsPlatform) {
            return;
        }

        Schema::table('personal_access_tokens', function (Blueprint $table) use ($needsDeviceIdentifier, $needsPlatform): void {
            if ($needsDeviceIdentifier) {
                $table->string('device_identifier', 191)->nullable();
            }
            if ($needsPlatform) {
                $table->string('platform', 30)->nullable();
            }
        });
    }

    public function down(): void
    {
        // Intentionally a no-op: this migration only repairs missing columns that
        // other features depend on, it does not own a schema change of its own.
    }
};
