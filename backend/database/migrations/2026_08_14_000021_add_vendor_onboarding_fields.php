<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('vendors', function (Blueprint $table): void {
            $table->text('store_description')->nullable()->after('store_name');
            $table->string('business_type', 100)->nullable()->after('store_description');
            $table->timestamp('terms_accepted_at')->nullable()->after('status');
        });
    }

    public function down(): void
    {
        Schema::table('vendors', function (Blueprint $table): void {
            $table->dropColumn(['store_description', 'business_type', 'terms_accepted_at']);
        });
    }
};
