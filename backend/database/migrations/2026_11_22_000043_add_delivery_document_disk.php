<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasColumn('delivery_documents', 'disk')) {
            Schema::table('delivery_documents', function (Blueprint $table): void {
                // Existing installations stored these files on the public disk.
                // This migration does not move, delete, or claim to hide them.
                $table->string('disk', 30)->default('public')->after('file_path');
            });
        }
    }

    public function down(): void
    {
        if (!Schema::hasColumn('delivery_documents', 'disk')) {
            return;
        }
        if (DB::table('delivery_documents')->where('disk', 'local')->whereNotNull('file_path')->exists()) {
            throw new RuntimeException('Move and verify private delivery documents before dropping the disk column.');
        }
        Schema::table('delivery_documents', function (Blueprint $table): void {
            $table->dropColumn('disk');
        });
    }
};
