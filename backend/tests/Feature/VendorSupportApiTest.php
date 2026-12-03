<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Complaint;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class VendorSupportApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_vendor_can_read_owned_complaints_and_upload_safe_attachment(): void
    {
        $this->seed();
        [$vendorUser, $vendor] = $this->vendor('support-vendor@example.com');
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $complaint = Complaint::create(['customer_id' => $customer->id, 'vendor_id' => $vendor->id, 'ticket_number' => 'CMP-SUPPORT-1', 'complaint_type' => 'order', 'title' => 'مشكلة في المنتج', 'description' => 'وصف شكوى اختبارية.', 'status' => 'pending']);
        $token = $vendorUser->createToken('vendor-support')->plainTextToken;
        $headers = ['Authorization' => 'Bearer ' . $token];
        $this->withHeaders($headers)->getJson('/api/vendor/complaints')->assertOk()->assertJsonPath('data.0.id', $complaint->id);
        $this->withHeaders($headers)->getJson('/api/vendor/complaints/' . $complaint->id . '/status')->assertOk()->assertJsonPath('data.status', 'pending');
        Storage::fake('public');
        $response = $this->withHeaders($headers)->post('/api/vendor/uploads', ['file' => UploadedFile::fake()->createWithContent('evidence.pdf', "%PDF-1.4\n% AurexSafe test attachment")]);
        $response->assertCreated()->assertJsonPath('data.mime_type', 'application/pdf');
        Storage::disk('public')->assertExists($response->json('data.path'));
    }

    public function test_vendor_cannot_read_another_vendors_complaint(): void
    {
        $this->seed();
        [$ownerUser, $owner] = $this->vendor('support-owner@example.com');
        [, $other] = $this->vendor('support-other@example.com');
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $complaint = Complaint::create(['customer_id' => $customer->id, 'vendor_id' => $owner->id, 'ticket_number' => 'CMP-SUPPORT-2', 'complaint_type' => 'service', 'title' => 'شكوى خاصة', 'description' => 'يجب ألا تظهر لتاجر آخر.', 'status' => 'pending']);
        $token = $other->user->createToken('vendor-support-other')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer ' . $token)->getJson('/api/vendor/complaints/' . $complaint->id)->assertNotFound();
    }

    private function vendor(string $email): array
    {
        $user = User::factory()->create(['email' => $email, 'role' => 'vendor', 'status' => 'active']);
        $vendor = $user->vendor()->create(['store_name' => 'Support Store', 'store_description' => 'متجر دعم اختباري.', 'business_type' => 'security', 'status' => 'active']);
        return [$user, $vendor];
    }
}
