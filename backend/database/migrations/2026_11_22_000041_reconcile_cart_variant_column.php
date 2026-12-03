<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Repair installations that recorded an older cart migration with variant_id.
 * The canonical existing schema uses product_variant_id; the public JSON key
 * remains variant_id. No legacy column is dropped and no conflicting data is
 * overwritten. Test on a backup before applying to an existing installation.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('cart_items')) {
            return;
        }

        if (!Schema::hasColumn('cart_items', 'product_variant_id')) {
            Schema::table('cart_items', function (Blueprint $table): void {
                $table->foreignId('product_variant_id')->nullable()->constrained('product_variants')->nullOnDelete();
            });
        }

        if (!Schema::hasColumn('cart_items', 'variant_id')) {
            return;
        }

        $conflicts = DB::table('cart_items')
            ->whereNotNull('variant_id')->whereNotNull('product_variant_id')
            ->whereColumn('variant_id', '!=', 'product_variant_id')->exists();
        $orphans = DB::table('cart_items')->whereNotNull('variant_id')
            ->whereNotIn('variant_id', DB::table('product_variants')->select('id'))->exists();
        if ($conflicts || $orphans) {
            throw new RuntimeException('Cart variant reconciliation requires manual review: conflicting or orphaned legacy variant references. No existing values were overwritten.');
        }

        DB::table('cart_items')->whereNull('product_variant_id')->whereNotNull('variant_id')
            ->update(['product_variant_id' => DB::raw('variant_id')]);
    }

    public function down(): void
    {
        // This is a non-destructive data repair; never drop user data on rollback.
    }
};
