<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('chat_threads', function (Blueprint $table): void {
            $table->dropForeign(['customer_id']);
            $table->dropUnique(['customer_id']);

            $table->foreign('customer_id')
                ->references('id')
                ->on('users')
                ->cascadeOnDelete();

            $table->foreignId('vendor_id')
                ->nullable()
                ->after('customer_id')
                ->constrained('vendors')
                ->nullOnDelete();

            $table->foreignId('order_id')
                ->nullable()
                ->after('vendor_id')
                ->constrained('orders')
                ->nullOnDelete();

            $table->foreignId('service_request_id')
                ->nullable()
                ->after('order_id')
                ->constrained('service_requests')
                ->nullOnDelete();

            $table->string('last_message_preview', 240)
                ->nullable()
                ->after('last_message_at');

            $table->index(['customer_id', 'vendor_id']);
            $table->index(['order_id', 'service_request_id']);
        });

        Schema::create('messages', function (Blueprint $table): void {
            $table->id();

            $table->foreignId('chat_thread_id')
                ->constrained('chat_threads')
                ->cascadeOnDelete();

            $table->string('sender_type', 20);
            $table->unsignedBigInteger('sender_id');
            $table->text('body')->nullable();
            $table->string('message_type', 20)->default('text');
            $table->string('attachment_url')->nullable();
            $table->string('attachment_name')->nullable();
            $table->boolean('is_read')->default(false);
            $table->timestamp('sent_at')->nullable();
            $table->timestamps();

            $table->index(['chat_thread_id', 'sent_at']);
            $table->index(['sender_type', 'sender_id']);
        });

        Schema::create('complaints', function (Blueprint $table): void {
            $table->id();

            $table->foreignId('customer_id')
                ->constrained('users')
                ->cascadeOnDelete();

            $table->foreignId('vendor_id')
                ->nullable()
                ->constrained('vendors')
                ->nullOnDelete();

            $table->foreignId('order_id')
                ->nullable()
                ->constrained('orders')
                ->nullOnDelete();

            $table->foreignId('service_request_id')
                ->nullable()
                ->constrained('service_requests')
                ->nullOnDelete();

            $table->string('ticket_number', 48)->unique();
            $table->string('complaint_type', 30);
            $table->string('title', 180);
            $table->text('description');
            $table->string('attachment_url')->nullable();
            $table->string('attachment_name')->nullable();
            $table->string('status', 30)->default('pending')->index();
            $table->text('resolution')->nullable();
            $table->timestamp('reviewed_at')->nullable();
            $table->timestamps();

            $table->index(['customer_id', 'status']);
        });

        Schema::create('admin_notifications', function (Blueprint $table): void {
            $table->id();

            $table->foreignId('admin_id')
                ->nullable()
                ->constrained('users')
                ->nullOnDelete();

            $table->foreignId('complaint_id')
                ->nullable()
                ->constrained('complaints')
                ->nullOnDelete();

            $table->string('title', 180);
            $table->text('body');
            $table->string('type', 40)->default('system');
            $table->timestamp('read_at')->nullable();
            $table->timestamps();
        });

        Schema::create('faqs', function (Blueprint $table): void {
            $table->id();
            $table->string('question', 240);
            $table->text('answer');
            $table->string('status', 20)->default('active')->index();
            $table->timestamps();
        });

        Schema::create('chatbot_conversations', function (Blueprint $table): void {
            $table->id();

            $table->foreignId('customer_id')
                ->constrained('users')
                ->cascadeOnDelete();

            $table->timestamps();

            $table->index(['customer_id', 'updated_at']);
        });

        Schema::create('chatbot_messages', function (Blueprint $table): void {
            $table->id();

            $table->foreignId('conversation_id')
                ->constrained('chatbot_conversations')
                ->cascadeOnDelete();

            $table->string('sender', 20);
            $table->text('body');
            $table->string('message_type', 30)->default('text');
            $table->string('reference_type', 30)->nullable();
            $table->unsignedBigInteger('reference_id')->nullable();
            $table->timestamps();

            $table->index(['conversation_id', 'created_at']);
        });

        Schema::table('customer_notifications', function (Blueprint $table): void {
            $table->string('reference_type', 40)
                ->nullable()
                ->after('type');

            $table->unsignedBigInteger('reference_id')
                ->nullable()
                ->after('reference_type');

            $table->index(['reference_type', 'reference_id']);
        });
    }

    public function down(): void
    {
        Schema::table('customer_notifications', function (Blueprint $table): void {
            $table->dropIndex(['reference_type', 'reference_id']);
            $table->dropColumn(['reference_type', 'reference_id']);
        });

        Schema::dropIfExists('chatbot_messages');
        Schema::dropIfExists('chatbot_conversations');
        Schema::dropIfExists('faqs');
        Schema::dropIfExists('admin_notifications');
        Schema::dropIfExists('complaints');
        Schema::dropIfExists('messages');

        Schema::table('chat_threads', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('service_request_id');
            $table->dropConstrainedForeignId('order_id');
            $table->dropConstrainedForeignId('vendor_id');

            $table->dropForeign(['customer_id']);

            $table->dropColumn('last_message_preview');

            $table->unique('customer_id');

            $table->foreign('customer_id')
                ->references('id')
                ->on('users')
                ->cascadeOnDelete();
        });
    }
};