<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Transforms the flat `categories` table into a dynamic, multi-level,
 * bilingual taxonomy that backs the AurexSafe specialised marketplace.
 *
 * The existing columns (name, icon, description, status, sort_order) are kept
 * so no data or code that reads them breaks. New columns add:
 *   - parent_id        : hierarchical parent (section -> category -> detail)
 *   - name_en / description_en : English copies
 *   - category_type    : 'section' | 'category' | 'detail'
 *   - level            : derived depth (1/2/3) for fast filtering
 *   - image            : optional cover image
 *
 * Pivot tables `product_categories` and `service_categories` allow a product
 * or service to belong to several categories, with one marked as primary. The
 * legacy `category_id` column on products/services is kept and treated as the
 * primary category for backwards compatibility.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('categories', function (Blueprint $table): void {
            if (!Schema::hasColumn('categories', 'parent_id')) {
                $table->unsignedBigInteger('parent_id')->nullable()->after('id')->index();
            }
            if (!Schema::hasColumn('categories', 'name_en')) {
                $table->string('name_en', 120)->nullable()->after('name');
            }
            if (!Schema::hasColumn('categories', 'description_en')) {
                $table->text('description_en')->nullable()->after('description');
            }
            if (!Schema::hasColumn('categories', 'category_type')) {
                $table->string('category_type', 30)->default('category')->after('description_en');
            }
            if (!Schema::hasColumn('categories', 'level')) {
                $table->unsignedTinyInteger('level')->default(1)->after('category_type');
            }
            if (!Schema::hasColumn('categories', 'image')) {
                $table->string('image')->nullable()->after('icon');
            }
            if (Schema::hasColumn('categories', 'parent_id') && Schema::hasColumn('categories', 'category_type')) {
                if (empty(DB::select("SHOW INDEX FROM `categories` WHERE Key_name = 'categories_parent_type_index'"))) {
                    $table->index(['parent_id', 'category_type'], 'categories_parent_type_index');
                }
            }
            if (Schema::hasColumn('categories', 'category_type') && Schema::hasColumn('categories', 'status') && Schema::hasColumn('categories', 'sort_order')) {
                if (empty(DB::select("SHOW INDEX FROM `categories` WHERE Key_name = 'categories_type_status_sort_index'"))) {
                    $table->index(['category_type', 'status', 'sort_order'], 'categories_type_status_sort_index');
                }
            }

            // Self-referencing FK (added after index creation so it can resolve).
            if (Schema::hasColumn('categories', 'parent_id')) {
                if (!Schema::hasColumn('categories', 'parent_id')) {
                    $table->foreign('parent_id')->references('id')->on('categories')->nullOnDelete();
                }
            }
        });

        // --- Multi-category pivots -------------------------------------------
        Schema::create('product_categories', function (Blueprint $table): void {
            $table->id();
            if (!Schema::hasColumn('categories', 'product_id')) {
                $table->foreignId('product_id')->constrained('products')->cascadeOnDelete();
            }
            if (!Schema::hasColumn('categories', 'category_id')) {
                $table->foreignId('category_id')->constrained('categories')->cascadeOnDelete();
            }
            if (!Schema::hasColumn('categories', 'is_primary')) {
                $table->boolean('is_primary')->default(false)->index();
            }
            $table->timestamps();

            $table->unique(['product_id', 'category_id'], 'product_categories_unique');
            $table->index(['category_id', 'is_primary'], 'product_categories_cat_primary_index');
        });

        Schema::create('service_categories', function (Blueprint $table): void {
            $table->id();
            if (!Schema::hasColumn('categories', 'service_id')) {
                $table->foreignId('service_id')->constrained('services')->cascadeOnDelete();
            }
            if (!Schema::hasColumn('categories', 'category_id')) {
                $table->foreignId('category_id')->constrained('categories')->cascadeOnDelete();
            }
            if (!Schema::hasColumn('categories', 'is_primary')) {
                $table->boolean('is_primary')->default(false)->index();
            }
            $table->timestamps();

            $table->unique(['service_id', 'category_id'], 'service_categories_unique');
            $table->index(['category_id', 'is_primary'], 'service_categories_cat_primary_index');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('product_categories');
        Schema::dropIfExists('service_categories');

        Schema::table('categories', function (Blueprint $table): void {
            $table->dropForeign(['parent_id']);
            $table->dropIndex('categories_parent_type_index');
            $table->dropIndex('categories_type_status_sort_index');
            $table->dropColumn(['parent_id', 'name_en', 'description_en', 'category_type', 'level', 'image']);
        });
    }
};
