<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('delivery_proofs', function (Blueprint $table): void {
            $table->string('recipient_name', 120)->nullable();
            $table->text('notes')->nullable();
            $table->longText('signature_data')->nullable();
            $table->decimal('latitude', 10, 7)->nullable();
            $table->decimal('longitude', 10, 7)->nullable();
            $table->string('proof_image_path', 500)->nullable();
        });
    }

    public function down(): void
    {
        // Proof evidence may have legal and financial significance. Do not
        // silently destroy it on rollback; a reviewed archival procedure is needed.
    }
};
