<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Category;
use App\Models\ChatThread;
use App\Models\CustomerDevice;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Product;
use App\Models\Service;
use App\Models\ServiceRequest;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Tests\TestCase;

class SecurityAuthorizationApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_login_rate_limit_blocks_repeated_attempts(): void
    {
        for ($attempt = 0; $attempt < 10; $attempt++) {
            $this->postJson('/api/customer/login', ['email' => 'rate-limit@example.com', 'password' => 'wrong-password'])
                ->assertUnauthorized();
        }

        $this->postJson('/api/customer/login', ['email' => 'rate-limit@example.com', 'password' => 'wrong-password'])
            ->assertStatus(429);
    }

    public function test_public_registration_cannot_select_vendor_role(): void
    {
        $response = $this->postJson('/api/auth/register', [
            'name' => 'Untrusted Registrant',
            'email' => 'untrusted-registrant@example.com',
            'phone' => '771234567',
            'password' => 'StrongPassword123!',
            'password_confirmation' => 'StrongPassword123!',
            'role' => 'vendor',
        ]);

        $response->assertCreated();
        $user = User::query()->where('email', 'untrusted-registrant@example.com')->firstOrFail();
        $this->assertSame('customer', $user->role);
        $this->assertSame('active', $user->status);
    }

    public function test_customer_cannot_access_vendor_or_admin_routes(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/vendor/me')
            ->assertForbidden();

        $this->actingAs($customer, 'sanctum')
            ->getJson('/api/admin/me')
            ->assertForbidden();
    }

    public function test_customer_cannot_read_another_customers_order(): void
    {
        $owner = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $attacker = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $order = Order::create([
            'customer_id' => $owner->id,
            'order_number' => 'AS-OWNED-001',
            'status' => 'pending',
            'payment_method' => 'cash_on_delivery',
            'payment_status' => 'pending',
            'subtotal' => 100,
            'shipping_fee' => 20,
            'tax' => 15,
            'discount' => 0,
            'total' => 135,
            'delivery_address' => ['city' => 'صنعاء'],
        ]);

        $this->actingAs($attacker, 'sanctum')
            ->getJson('/api/customer/orders/'.$order->id)
            ->assertNotFound();
    }

    public function test_customer_cannot_open_a_chat_for_an_order_belonging_to_another_vendor(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $vendorAUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendorA = Vendor::create(['user_id' => $vendorAUser->id, 'store_name' => 'Vendor A', 'status' => 'active']);
        $vendorBUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendorB = Vendor::create(['user_id' => $vendorBUser->id, 'store_name' => 'Vendor B', 'status' => 'active']);
        $order = Order::create([
            'customer_id' => $customer->id,
            'order_number' => 'AS-CHAT-001',
            'status' => 'pending',
            'payment_method' => 'cash_on_delivery',
            'payment_status' => 'pending',
            'subtotal' => 100,
            'shipping_fee' => 20,
            'tax' => 15,
            'discount' => 0,
            'total' => 135,
            'delivery_address' => ['city' => 'صنعاء'],
        ]);
        OrderItem::create([
            'order_id' => $order->id,
            'vendor_id' => $vendorB->id,
            'product_name' => 'Vendor B Product',
            'unit_price' => 100,
            'quantity' => 1,
            'line_total' => 100,
        ]);

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/chat/open', ['vendor_id' => $vendorA->id, 'order_id' => $order->id])
            ->assertForbidden();
    }

    public function test_vendor_upload_rejects_executable_or_mismatched_content(): void
    {
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Upload Store', 'status' => 'active']);

        $this->actingAs($vendorUser, 'sanctum')
            ->withHeaders(['Accept' => 'application/json'])
            ->post('/api/vendor/uploads', ['file' => UploadedFile::fake()->createWithContent('malicious.php', '<?php echo "owned";')])
            ->assertUnprocessable();
    }

    public function test_chat_rejects_external_attachment_urls(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $vendorUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorUser->id, 'store_name' => 'Attachment Store', 'status' => 'active']);
        $thread = ChatThread::create(['customer_id' => $customer->id, 'vendor_id' => $vendor->id, 'unread_count' => 0]);

        $this->actingAs($customer, 'sanctum')
            ->postJson('/api/customer/chat/'.$thread->id.'/messages', ['attachment_url' => 'https://evil.example/attachment.pdf', 'message_type' => 'file'])
            ->assertUnprocessable();
    }

    public function test_customer_and_vendor_cannot_read_another_partys_service_request(): void
    {
        $owner = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $attacker = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $vendorOwner = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendorAttacker = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $vendor = Vendor::create(['user_id' => $vendorOwner->id, 'store_name' => 'Service Owner', 'status' => 'active']);
        Vendor::create(['user_id' => $vendorAttacker->id, 'store_name' => 'Service Attacker', 'status' => 'active']);
        $category = Category::create(['name' => 'Service Security Category', 'icon' => 'security', 'status' => 'active']);
        $service = Service::create([
            'vendor_id' => $vendor->id,
            'category_id' => $category->id,
            'name' => 'Owned Security Service',
            'description' => 'Service used to verify service request ownership boundaries.',
            'price' => 250,
            'price_unit' => 'per visit',
            'currency' => 'SAR',
            'availability_status' => 'available',
            'status' => 'approved',
        ]);
        $request = ServiceRequest::create([
            'customer_id' => $owner->id,
            'service_id' => $service->id,
            'vendor_id' => $vendor->id,
            'request_number' => 'SR-SECURITY-001',
            'request_details' => 'Private service request for authorization testing.',
            'request_status' => 'pending',
            'request_date' => now(),
        ]);

        $this->actingAs($attacker, 'sanctum')
            ->getJson('/api/customer/service-requests/'.$request->id)
            ->assertNotFound();
        $this->actingAs($vendorAttacker, 'sanctum')
            ->getJson('/api/vendor/service-requests/'.$request->id)
            ->assertNotFound();
    }

    public function test_customer_cannot_claim_another_customers_push_token(): void
    {
        $owner = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $attacker = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $device = CustomerDevice::create(['customer_id' => $owner->id, 'platform' => 'android', 'push_token' => 'shared-push-token']);

        $this->actingAs($attacker, 'sanctum')
            ->postJson('/api/customer/devices', ['platform' => 'android', 'push_token' => $device->push_token])
            ->assertStatus(409);

        $this->assertSame($owner->id, $device->fresh()->customer_id);
    }

    public function test_vendor_cannot_update_another_vendors_product(): void
    {
        $ownerUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        $owner = Vendor::create(['user_id' => $ownerUser->id, 'store_name' => 'Owner Store', 'status' => 'active']);
        $attackerUser = User::factory()->create(['role' => 'vendor', 'status' => 'active']);
        Vendor::create(['user_id' => $attackerUser->id, 'store_name' => 'Attacker Store', 'status' => 'active']);
        $category = Category::create(['name' => 'Security Test Category', 'icon' => 'security', 'status' => 'active']);
        $product = Product::create([
            'vendor_id' => $owner->id,
            'category_id' => $category->id,
            'name' => 'Owner Product',
            'description' => 'Product owned by another vendor for authorization testing.',
            'price' => 100,
            'currency' => 'SAR',
            'stock_quantity' => 5,
            'status' => 'pending',
        ]);

        $this->actingAs($attackerUser, 'sanctum')
            ->putJson('/api/vendor/products/'.$product->id, [
                'name' => 'Tampered Product',
                'description' => 'Attempted unauthorized modification of another vendor product.',
                'category_id' => $category->id,
                'price' => 1,
                'currency' => 'SAR',
                'stock_quantity' => 1,
            ])
            ->assertNotFound();

        $this->assertSame('Owner Product', $product->fresh()->name);
    }
}
