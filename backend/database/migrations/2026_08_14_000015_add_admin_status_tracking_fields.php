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
            $table->text('status_reason')->nullable()->after('status');
            $table->timestamp('status_changed_at')->nullable()->after('status_reason');
        });

        Schema::table('vendors', function (Blueprint $table): void {
            $table->text('status_reason')->nullable()->after('status');
            $table->timestamp('approved_at')->nullable()->after('status_reason');
            $table->timestamp('suspended_at')->nullable()->after('approved_at');
        });
    }

    public function down(): void
    {
        Schema::table('vendors', function (Blueprint $table): void {
            $table->dropColumn(['status_reason', 'approved_at', 'suspended_at']);
        });
        Schema::table('users', function (Blueprint $table): void {
            $table->dropColumn(['status_reason', 'status_changed_at']);
        });
    }
};
