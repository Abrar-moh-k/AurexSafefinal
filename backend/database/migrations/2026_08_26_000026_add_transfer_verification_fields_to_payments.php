<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('payments', function (Blueprint $table): void {
            $table->string('payment_proof_url', 500)->nullable()->after('raw_response');
            $table->foreignId('verified_by')->nullable()->after('payment_proof_url')->constrained('users')->nullOnDelete();
            $table->timestamp('verified_at')->nullable()->after('verified_by');
            $table->text('verification_note')->nullable()->after('verified_at');
            $table->index(['provider', 'status']);
        });
    }

    public function down(): void
    {
        Schema::table('payments', function (Blueprint $table): void {
            $table->dropForeign(['verified_by']);
            $table->dropIndex(['provider', 'status']);
            $table->dropColumn(['payment_proof_url', 'verified_by', 'verified_at', 'verification_note']);
        });
    }
};
