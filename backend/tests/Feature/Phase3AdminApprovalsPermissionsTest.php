<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\DeliveryDocument;
use App\Models\DeliveryDriver;
use App\Models\Permission;
use App\Models\Role;
use App\Models\User;
use App\Models\Vendor;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class Phase3AdminApprovalsPermissionsTest extends TestCase
{
    use RefreshDatabase;

    private function tokenFor(User $user): string
    {
        return $user->createToken('phase-3-test')->plainTextToken;
    }

    public function test_vendor_cannot_be_approved_while_mandatory_documents_are_pending(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $vendorUser = User::factory()->create([
            'role' => 'vendor',
            'status' => 'pending',
            'name' => 'Synthetic Pending Vendor',
            'email' => 'phase3-vendor@example.test',
        ]);
        $vendor = Vendor::create([
            'user_id' => $vendorUser->id,
            'store_name' => 'Synthetic Pending Store',
            'status' => 'pending',
            'onboarding_status' => 'submitted',
            'business_type' => 'company',
            'terms_accepted_at' => now(),
            'email_verified_at' => now(),
            'phone_verified_at' => now(),
        ]);
        $document = $vendor->documents()->create([
            'document_type' => 'commercial_registration',
            'title' => 'سجل تجاري اصطناعي',
            'file_path' => 'private/vendor-kyb/' . $vendor->id . '/synthetic.pdf',
            'original_name' => 'synthetic.pdf',
            'mime_type' => 'application/pdf',
            'file_size' => 10,
            'disk' => 'local',
            'is_mandatory' => true,
            'verification_status' => 'pending',
        ]);

        $response = $this->withToken($this->tokenFor($admin))
            ->postJson('/api/admin/vendors/' . $vendor->id . '/approve');

        $response->assertStatus(422)
            ->assertJsonPath('code', 'approval_requirements_incomplete');
        $this->assertSame('pending', $vendorUser->fresh()->status);
        $this->assertSame('pending', $document->fresh()->verification_status);
        $this->assertSame('pending', $vendor->fresh()->status);
    }

    public function test_admin_delivery_permissions_do_not_expose_documents_to_support_role(): void
    {
        $this->seed();
        $supportRole = Role::query()->where('slug', 'support')->firstOrFail();
        $support = User::factory()->create([
            'role' => 'admin',
            'status' => 'active',
            'email' => 'phase3-support@example.test',
        ]);
        $support->adminRoles()->attach($supportRole);

        $this->withToken($this->tokenFor($support))
            ->getJson('/api/admin/delivery/documents')
            ->assertForbidden();

        $this->withToken($this->tokenFor($support))
            ->getJson('/api/admin/delivery/support-tickets')
            ->assertOk();
    }

    public function test_delivery_document_download_requires_document_permission_not_order_permission(): void
    {
        $this->seed();
        $operationsRole = Role::query()->where('slug', 'operations-manager')->firstOrFail();
        $operations = User::factory()->create([
            'role' => 'admin',
            'status' => 'active',
            'email' => 'phase3-operations@example.test',
        ]);
        $operations->adminRoles()->attach($operationsRole);
        $driverUser = User::factory()->create(['role' => 'delivery', 'status' => 'active']);
        $driver = DeliveryDriver::create(['user_id' => $driverUser->id, 'status' => 'pending', 'is_available' => false]);
        $document = DeliveryDocument::create([
            'delivery_driver_id' => $driver->id,
            'document_type' => 'national_id',
            'disk' => 'local',
            'file_path' => 'delivery/documents/' . $driver->id . '/synthetic.pdf',
            'review_status' => 'pending',
        ]);

        $this->withToken($this->tokenFor($operations))
            ->getJson('/api/admin/delivery/documents/' . $document->id . '/download')
            ->assertForbidden();
    }
}
