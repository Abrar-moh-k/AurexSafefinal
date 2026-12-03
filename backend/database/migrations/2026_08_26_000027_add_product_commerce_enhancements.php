<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('products', function (Blueprint $table): void {
            $table->decimal('compare_at_price', 12, 2)->nullable()->after('price');
            $table->timestamp('promotion_starts_at')->nullable()->after('compare_at_price');
            $table->timestamp('promotion_ends_at')->nullable()->after('promotion_starts_at');
            $table->string('model_3d_url', 1000)->nullable()->after('image_url');
            $table->index(['promotion_starts_at', 'promotion_ends_at']);
        });

        Schema::create('product_variants', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('product_id')->constrained('products')->cascadeOnDelete();
            $table->string('name', 120);
            $table->string('value', 180);
            $table->string('sku', 80)->nullable();
            $table->decimal('price', 12, 2)->nullable();
            $table->unsignedInteger('stock_quantity')->default(0);
            $table->string('image_url', 1000)->nullable();
            $table->boolean('is_active')->default(true);
            $table->timestamps();
            $table->index(['product_id', 'is_active']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('product_variants');
        Schema::table('products', function (Blueprint $table): void {
            $table->dropIndex(['promotion_starts_at', 'promotion_ends_at']);
            $table->dropColumn(['compare_at_price', 'promotion_starts_at', 'promotion_ends_at', 'model_3d_url']);
        });
    }
};
