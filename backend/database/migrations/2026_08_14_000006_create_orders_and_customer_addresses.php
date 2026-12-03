<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            $table->string('address_governorate', 100)->nullable()->after('phone');
            $table->string('address_city', 100)->nullable()->after('address_governorate');
            $table->string('address_district', 120)->nullable()->after('address_city');
            $table->string('address_street', 180)->nullable()->after('address_district');
            $table->text('address_details')->nullable()->after('address_street');
        });

        Schema::create('orders', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('customer_id')->constrained('users')->cascadeOnDelete();
            $table->string('order_number', 40)->unique();
            $table->string('status', 30)->default('pending')->index();
            $table->string('payment_method', 40)->default('cash_on_delivery');
            $table->string('payment_status', 30)->default('pending');
            $table->decimal('subtotal', 12, 2);
            $table->decimal('shipping_fee', 12, 2)->default(0);
            $table->decimal('tax', 12, 2)->default(0);
            $table->decimal('discount', 12, 2)->default(0);
            $table->decimal('total', 12, 2);
            $table->json('delivery_address');
            $table->text('notes')->nullable();
            $table->timestamp('placed_at')->nullable();
            $table->timestamp('accepted_at')->nullable();
            $table->timestamp('processing_at')->nullable();
            $table->timestamp('shipped_at')->nullable();
            $table->timestamp('delivered_at')->nullable();
            $table->timestamps();
            $table->index(['customer_id', 'status']);
        });

        Schema::create('order_items', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('order_id')->constrained('orders')->cascadeOnDelete();
            $table->foreignId('product_id')->nullable()->constrained('products')->nullOnDelete();
            $table->foreignId('vendor_id')->nullable()->constrained('vendors')->nullOnDelete();
            $table->string('product_name', 180);
            $table->decimal('unit_price', 12, 2);
            $table->unsignedInteger('quantity');
            $table->decimal('line_total', 12, 2);
            $table->string('image_url')->nullable();
            $table->timestamps();
        });

        Schema::create('vendor_notifications', function (Blueprint $table): void {
            $table->id();
            $table->foreignId('vendor_id')->constrained('vendors')->cascadeOnDelete();
            $table->foreignId('order_id')->nullable()->constrained('orders')->nullOnDelete();
            $table->string('title', 180);
            $table->text('body');
            $table->string('type', 40)->default('order');
            $table->timestamp('read_at')->nullable();
            $table->timestamps();
            $table->index(['vendor_id', 'read_at']);
        });

        Schema::table('customer_notifications', function (Blueprint $table): void {
            $table->foreignId('order_id')->nullable()->after('customer_id')->constrained('orders')->nullOnDelete();
            $table->index(['order_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::table('customer_notifications', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('order_id');
        });
        Schema::dropIfExists('vendor_notifications');
        Schema::dropIfExists('order_items');
        Schema::dropIfExists('orders');
        Schema::table('users', function (Blueprint $table): void {
            $table->dropColumn([
                'address_governorate',
                'address_city',
                'address_district',
                'address_street',
                'address_details',
            ]);
        });
    }
};
