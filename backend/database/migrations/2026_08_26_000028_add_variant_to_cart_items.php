<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasColumn('cart_items', 'product_variant_id')) {
            Schema::table('cart_items', function (Blueprint $table): void {
                $table->foreignId('product_variant_id')
                    ->nullable()
                    ->after('product_id')
                    ->constrained('product_variants')
                    ->nullOnDelete();
            });
        }

        // Add a standalone index on cart_id first so MySQL InnoDB's foreign key
        // constraint on cart_id remains backed by an index when dropping the
        // legacy (cart_id, product_id) composite unique index.
        if (!Schema::hasIndex('cart_items', 'cart_items_cart_id_idx')) {
            Schema::table('cart_items', function (Blueprint $table): void {
                $table->index('cart_id', 'cart_items_cart_id_idx');
            });
        }

        if (Schema::hasIndex('cart_items', 'cart_items_cart_id_product_id_unique')) {
            Schema::table('cart_items', function (Blueprint $table): void {
                $table->dropUnique('cart_items_cart_id_product_id_unique');
            });
        }

        if (!Schema::hasIndex('cart_items', 'cart_items_cart_product_variant_idx')) {
            Schema::table('cart_items', function (Blueprint $table): void {
                $table->index(['cart_id', 'product_id', 'product_variant_id'], 'cart_items_cart_product_variant_idx');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasIndex('cart_items', 'cart_items_cart_product_variant_idx')) {
            Schema::table('cart_items', function (Blueprint $table): void {
                $table->dropIndex('cart_items_cart_product_variant_idx');
            });
        }

        if (!Schema::hasIndex('cart_items', 'cart_items_cart_id_product_id_unique')) {
            Schema::table('cart_items', function (Blueprint $table): void {
                $table->unique(['cart_id', 'product_id'], 'cart_items_cart_id_product_id_unique');
            });
        }

        if (Schema::hasIndex('cart_items', 'cart_items_cart_id_idx')) {
            Schema::table('cart_items', function (Blueprint $table): void {
                $table->dropIndex('cart_items_cart_id_idx');
            });
        }

        if (Schema::hasColumn('cart_items', 'product_variant_id')) {
            Schema::table('cart_items', function (Blueprint $table): void {
                $table->dropConstrainedForeignId('product_variant_id');
            });
        }
    }
};
