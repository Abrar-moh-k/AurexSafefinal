<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\DeliveryDocument;
use App\Models\DeliveryDriver;
use App\Models\Role;
use App\Models\User;
use App\Services\Delivery\DeliveryDocumentService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

/** Synthetic files only. Tests never access real user documents. */
class DeliveryDocumentPrivacyTest extends TestCase
{
    use RefreshDatabase;

    private function driver(): array
    {
        $user = User::factory()->create(['role' => 'delivery', 'status' => 'active']);
        $driver = DeliveryDriver::create(['user_id' => $user->id, 'status' => 'active', 'city' => 'Test', 'vehicle_type' => 'car', 'vehicle_number' => 'TEST']);
        return [$user, $driver];
    }

    private function png(): UploadedFile
    {
        $bytes = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aY0AAAAASUVORK5CYII=');
        return UploadedFile::fake()->createWithContent('identity.png', $bytes);
    }

    public function test_new_documents_are_private_and_download_is_scoped_to_owner_and_authorized_admin(): void
    {
        Storage::fake('local');
        Storage::fake('public');
        [$owner, $driver] = $this->driver();
        [$other] = $this->driver();
        $admin = User::factory()->create(['role' => 'admin', 'status' => 'active']);
        $role = Role::firstOrCreate(['slug' => 'super-admin'], ['name' => 'Super Admin', 'description' => 'Test']);
        $admin->adminRoles()->attach($role);
        $unprivilegedAdmin = User::factory()->create(['role' => 'admin', 'status' => 'active']);

        // Anonymous access must never receive a document.
        $this->getJson('/api/delivery/documents/1/download')->assertUnauthorized();
        $ownerToken = $owner->createToken('owner')->plainTextToken;
        $otherToken = $other->createToken('other')->plainTextToken;
        $adminToken = $admin->createToken('admin')->plainTextToken;
        $unprivilegedToken = $unprivilegedAdmin->createToken('no-permissions')->plainTextToken;

        app('auth')->forgetGuards();
        $upload = $this->withHeader('Authorization', 'Bearer ' . $ownerToken)
            ->post('/api/delivery/documents', ['document_type' => 'national_id', 'file' => $this->png()], ['Accept' => 'application/json'])->assertCreated();
        $doc = DeliveryDocument::findOrFail($upload->json('data.id'));
        $this->assertSame('local', $doc->disk);
        Storage::disk('local')->assertExists($doc->file_path);
        Storage::disk('public')->assertMissing($doc->file_path);
        $this->assertStringEndsWith('/api/delivery/documents/' . $doc->id . '/download', $upload->json('data.file_url'));
        $response = $this->withHeader('Authorization', 'Bearer ' . $ownerToken)
            ->get('/api/delivery/documents/' . $doc->id . '/download')->assertOk();
        $this->assertStringContainsString('no-store', (string) $response->headers->get('Cache-Control'));
        $this->assertSame(Storage::disk('local')->get($doc->file_path), $response->streamedContent());

        app('auth')->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $otherToken)
            ->getJson('/api/delivery/documents/' . $doc->id . '/download')->assertNotFound();
        app('auth')->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $unprivilegedToken)
            ->getJson('/api/admin/delivery/documents/' . $doc->id . '/download')->assertForbidden();
        app('auth')->forgetGuards();
        $list = $this->withHeader('Authorization', 'Bearer ' . $adminToken)
            ->getJson('/api/admin/delivery/documents')->assertOk();
        $this->assertStringEndsWith('/api/admin/delivery/documents/' . $doc->id . '/download', $list->json('data.0.file_url'));
        $this->withHeader('Authorization', 'Bearer ' . $adminToken)
            ->get('/api/admin/delivery/documents/' . $doc->id . '/download')->assertOk();
    }

    public function test_legacy_copy_is_dry_run_by_default_verified_and_never_deletes_public_original(): void
    {
        Storage::fake('local');
        Storage::fake('public');
        [, $driver] = $this->driver();
        $path = 'delivery/documents/' . $driver->id . '/legacy.png';
        Storage::disk('public')->put($path, 'synthetic legacy document');
        $doc = DeliveryDocument::create(['delivery_driver_id' => $driver->id, 'document_type' => 'national_id', 'disk' => 'public', 'file_path' => $path, 'review_status' => 'pending']);
        $this->artisan('delivery:copy-legacy-documents')->assertExitCode(0);
        $this->assertSame('public', $doc->fresh()->disk);
        Storage::disk('local')->assertMissing($path);
        $this->artisan('delivery:copy-legacy-documents', ['--apply' => true])->assertExitCode(0);
        $this->assertSame('local', $doc->fresh()->disk);
        Storage::disk('public')->assertExists($path);
        $this->assertSame('synthetic legacy document', Storage::disk('local')->get($path));
        $this->artisan('delivery:copy-legacy-documents', ['--apply' => true])->assertExitCode(0);
        Storage::disk('public')->assertExists($path);
    }

    public function test_legacy_copy_refuses_conflicting_or_missing_files(): void
    {
        Storage::fake('local');
        Storage::fake('public');
        [, $driver] = $this->driver();
        $path = 'delivery/documents/' . $driver->id . '/legacy.png';
        Storage::disk('public')->put($path, 'original synthetic bytes');
        Storage::disk('local')->put($path, 'conflicting synthetic bytes');
        $doc = DeliveryDocument::create(['delivery_driver_id' => $driver->id, 'document_type' => 'national_id', 'disk' => 'public', 'file_path' => $path, 'review_status' => 'pending']);
        $missing = DeliveryDocument::create(['delivery_driver_id' => $driver->id, 'document_type' => 'driver_license', 'disk' => 'public', 'file_path' => 'delivery/documents/' . $driver->id . '/missing.png', 'review_status' => 'pending']);
        $this->artisan('delivery:copy-legacy-documents', ['--apply' => true])->assertExitCode(1);
        $this->assertSame('public', $doc->fresh()->disk);
        $this->assertSame('public', $missing->fresh()->disk);
        $this->assertSame('original synthetic bytes', Storage::disk('public')->get($path));
        $this->assertSame('conflicting synthetic bytes', Storage::disk('local')->get($path));
    }

    public function test_replacement_failure_keeps_original_and_removes_new_private_file(): void
    {
        Storage::fake('local');
        Storage::fake('public');
        [, $driver] = $this->driver();
        $oldPath = 'delivery/documents/' . $driver->id . '/legacy.png';
        Storage::disk('public')->put($oldPath, 'original synthetic bytes');
        $doc = DeliveryDocument::create(['delivery_driver_id' => $driver->id, 'document_type' => 'national_id', 'disk' => 'public', 'file_path' => $oldPath, 'review_status' => 'pending']);
        DeliveryDocument::updating(static function (): void { throw new \RuntimeException('synthetic database failure'); });
        try {
            app(DeliveryDocumentService::class)->upsert($driver, ['document_type' => 'national_id'], $this->png());
            $this->fail('Expected injected database failure');
        } catch (\RuntimeException $e) {
            $this->assertSame('synthetic database failure', $e->getMessage());
        } finally {
            DeliveryDocument::flushEventListeners();
        }
        $this->assertSame('public', $doc->fresh()->disk);
        $this->assertSame($oldPath, $doc->fresh()->file_path);
        Storage::disk('public')->assertExists($oldPath);
        $this->assertCount(0, Storage::disk('local')->allFiles('delivery/documents'));
    }
}
