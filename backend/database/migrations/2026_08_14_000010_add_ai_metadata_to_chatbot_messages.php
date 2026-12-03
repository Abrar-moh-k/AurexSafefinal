<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('chatbot_messages', function (Blueprint $table): void {
            $table->string('intent', 50)->nullable()->after('sender');
            $table->decimal('confidence', 5, 4)->nullable()->after('intent');
            $table->boolean('handoff')->default(false)->after('confidence');
            $table->json('metadata')->nullable()->after('handoff');
        });
    }

    public function down(): void
    {
        Schema::table('chatbot_messages', function (Blueprint $table): void {
            $table->dropColumn(['intent', 'confidence', 'handoff', 'metadata']);
        });
    }
};
