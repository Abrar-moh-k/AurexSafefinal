<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Appearance preferences (dark mode + font size) must be stored per-account so
 * they follow the user across devices instead of living in local storage only.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('user_settings', function (Blueprint $table): void {
            if (!Schema::hasColumn('user_settings', 'font_size')) {
                $table->string('font_size', 20)->default('default')->after('theme');
            }
            if (!Schema::hasColumn('user_settings', 'notification_marketing')) {
                $table->boolean('notification_marketing')->default(false)->after('notification_chat');
            }
            if (!Schema::hasColumn('user_settings', 'notifications_enabled')) {
                $table->boolean('notifications_enabled')->default(true)->after('notification_marketing');
            }
        });

        // Device/session metadata captured when a token is issued so "manage
        // sessions" can show something meaningful without storing raw tokens.
        Schema::table('personal_access_tokens', function (Blueprint $table): void {
            if (!Schema::hasColumn('personal_access_tokens', 'device_identifier')) {
                $table->string('device_identifier', 191)->nullable()->after('abilities');
            }
            if (!Schema::hasColumn('personal_access_tokens', 'platform')) {
                $table->string('platform', 30)->nullable()->after('device_identifier');
            }
        });
    }

    public function down(): void
    {
        Schema::table('personal_access_tokens', function (Blueprint $table): void {
            $table->dropColumn(['device_identifier', 'platform']);
        });

        Schema::table('user_settings', function (Blueprint $table): void {
            $table->dropColumn(['font_size', 'notification_marketing', 'notifications_enabled']);
        });
    }
};
