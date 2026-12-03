<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasColumn('chatbot_conversations', 'admin_id')) {
            Schema::table('chatbot_conversations', function (Blueprint $table): void {
                $table->foreignId('admin_id')->nullable()->after('vendor_id')->constrained('users')->nullOnDelete();
                $table->index(['admin_id', 'updated_at'], 'chatbot_conversations_admin_id_updated_at_index');
                $table->unique('admin_id', 'chatbot_conversations_admin_id_unique');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasColumn('chatbot_conversations', 'admin_id')) {
            Schema::table('chatbot_conversations', function (Blueprint $table): void {
                $table->dropForeign(['admin_id']);
                $table->dropUnique('chatbot_conversations_admin_id_unique');
                $table->dropIndex('chatbot_conversations_admin_id_updated_at_index');
                $table->dropColumn('admin_id');
            });
        }
    }
};
