<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasColumn('chatbot_conversations', 'delivery_driver_id')) {
            Schema::table('chatbot_conversations', function (Blueprint $table): void {
                $table->foreignId('delivery_driver_id')
                    ->nullable()
                    ->after('admin_id')
                    ->constrained('delivery_drivers')
                    ->nullOnDelete();
                $table->index(['delivery_driver_id', 'updated_at'], 'chatbot_conversations_delivery_driver_id_updated_at_index');
                $table->unique('delivery_driver_id', 'chatbot_conversations_delivery_driver_id_unique');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasColumn('chatbot_conversations', 'delivery_driver_id')) {
            Schema::table('chatbot_conversations', function (Blueprint $table): void {
                $table->dropForeign(['delivery_driver_id']);
                $table->dropUnique('chatbot_conversations_delivery_driver_id_unique');
                $table->dropIndex('chatbot_conversations_delivery_driver_id_updated_at_index');
                $table->dropColumn('delivery_driver_id');
            });
        }
    }
};
