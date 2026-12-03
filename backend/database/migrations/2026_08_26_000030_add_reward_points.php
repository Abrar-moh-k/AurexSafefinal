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
            $table->unsignedInteger('reward_points')->default(0)->after('status');
        });
        Schema::table('orders', function (Blueprint $table): void {
            $table->unsignedInteger('reward_points_earned')->default(0)->after('discount');
            $table->timestamp('reward_points_granted_at')->nullable()->after('reward_points_earned');
        });
    }

    public function down(): void
    {
        Schema::table('orders', function (Blueprint $table): void {
            $table->dropColumn(['reward_points_earned', 'reward_points_granted_at']);
        });
        Schema::table('users', function (Blueprint $table): void {
            $table->dropColumn('reward_points');
        });
    }
};
