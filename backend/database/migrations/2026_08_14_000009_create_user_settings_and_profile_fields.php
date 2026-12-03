<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            $table->string('profile_image')->nullable()->after('phone');
        });

        Schema::create('user_settings', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained('users')->cascadeOnDelete();
            $table->string('language', 10)->default('ar');
            $table->string('theme', 20)->default('light');
            $table->boolean('notification_orders')->default(true);
            $table->boolean('notification_services')->default(true);
            $table->boolean('notification_offers')->default(true);
            $table->boolean('notification_chat')->default(false);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('user_settings');
        Schema::table('users', function (Blueprint $table): void {
            $table->dropColumn('profile_image');
        });
    }
};
