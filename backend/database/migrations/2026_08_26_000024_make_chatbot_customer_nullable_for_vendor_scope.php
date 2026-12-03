<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('chatbot_conversations', function (Blueprint $table): void {
            $table->dropForeign(['customer_id']);
            $table->foreignId('customer_id')->nullable()->change();
            $table->foreign('customer_id')->references('id')->on('users')->cascadeOnDelete();
            $table->unique('vendor_id', 'chatbot_conversations_vendor_id_unique');
        });
    }

    public function down(): void
    {
        Schema::table('chatbot_conversations', function (Blueprint $table): void {
            $table->dropUnique('chatbot_conversations_vendor_id_unique');
            $table->dropForeign(['customer_id']);
            $table->foreignId('customer_id')->nullable(false)->change();
            $table->foreign('customer_id')->references('id')->on('users')->cascadeOnDelete();
        });
    }
};
