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
        if (Schema::hasTable('order_item_stock_allocations')) return;
        Schema::create('order_item_stock_allocations', function (Blueprint $table): void {
            $table->id();
            // Keep source evidence: deleting an order, product stock row, or
            // location referenced by an allocation requires a deliberate plan.
            $table->foreignId('order_item_id')->constrained('order_items')->restrictOnDelete();
            $table->foreignId('inventory_stock_id')->constrained('inventory_stocks')->restrictOnDelete();
            $table->foreignId('location_id')->constrained('inventory_locations')->restrictOnDelete();
            $table->unsignedInteger('quantity');
            $table->timestamp('restored_at')->nullable();
            $table->timestamps();
            $table->unique(['order_item_id', 'inventory_stock_id'], 'order_item_stock_unique');
        });
    }

    public function down(): void
    {
        if (Schema::hasTable('order_item_stock_allocations') && DB::table('order_item_stock_allocations')->exists()) {
            throw new RuntimeException('Order stock allocation evidence exists; export and reconcile before removing it.');
        }
        Schema::dropIfExists('order_item_stock_allocations');
    }
};
