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
        if (Schema::hasTable('delivery_payout_allocations')) {
            return;
        }
        Schema::create('delivery_payout_allocations', function (Blueprint $table): void {
            $table->id();
            // Restrict deletion: these links are accounting evidence.
            $table->foreignId('delivery_payout_id')->constrained('delivery_payouts')->restrictOnDelete();
            $table->foreignId('delivery_earning_id')->constrained('delivery_earnings')->restrictOnDelete();
            $table->decimal('amount', 12, 2);
            $table->timestamps();
            $table->unique(['delivery_payout_id', 'delivery_earning_id'], 'delivery_payout_earning_unique');
            $table->index('delivery_earning_id');
        });
    }

    public function down(): void
    {
        if (Schema::hasTable('delivery_payout_allocations') && DB::table('delivery_payout_allocations')->exists()) {
            throw new RuntimeException('Payout allocation evidence exists; export and reconcile before removing it.');
        }
        Schema::dropIfExists('delivery_payout_allocations');
    }
};
