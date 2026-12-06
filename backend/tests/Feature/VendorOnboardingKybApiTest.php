<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\User;
use App\Models\Vendor;
use App\Models\VendorContactVerification;
use App\Models\VendorWallet;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class VendorOnboardingKybApiTest extends TestCase
{
    use RefreshDatabase;

    // Simulate independent HTTP request guards when switching Bearer identities.
    private function asBearer(string $token): static
    {
        app('auth')->forgetGuards();
        return $this->withHeader('Authorization', 'Bearer ' . $token);
    }

    public function test_vendor_progressive_kyb_onboarding_admin_review_and_document_expiry_lifecycle(): void
    {
        Storage::fake('local');
        $this->seed();

        // 1. Public dynamic requirements matrix
        $this->getJson('/api/vendor/onboarding/requirements?business_type=company')
            ->assertOk()
            ->assertJsonPath('data.business_type.code', 'company');

        // 2. Progressive registration returns onboarding_token while account is pending
        $reg = $this->postJson('/api/vendor/register', [
            'owner_name' => 'أحمد الحربي',
            'terms_accepted' => true,
            'email' => 'kyb-vendor@local.test',
            'phone' => '+966559998877',
            'password' => 'StrongPass#2026',
            'password_confirmation' => 'StrongPass#2026',
            'business_type' => 'company',
            'store_name' => 'شركة الدرع الآمن لأنظمة الإطفاء',
            'store_description' => 'توريد وتركيب أنظمة إطفاء الحريق والإنذار المبكر المعتمدة.',
        ])->assertCreated()
            ->assertJsonPath('requires_approval', true)
            ->assertJsonPath('data.vendor.status', 'pending');

        $onboardingToken = (string) $reg->json('data.onboarding_token');
        $this->assertNotEmpty($onboardingToken);

        // Operational route must still block non-active vendor
        $this->asBearer($onboardingToken)
            ->getJson('/api/vendor/products')
            ->assertForbidden();

        // 3. Contact OTP verification (email + phone)
        $vendor = Vendor::query()->where('store_name', 'شركة الدرع الآمن لأنظمة الإطفاء')->firstOrFail();

        foreach (['email', 'phone'] as $channel) {
            $this->asBearer($onboardingToken)
                ->postJson('/api/vendor/onboarding/contact/send-otp', ['channel' => $channel])
                ->assertOk();

            $record = VendorContactVerification::query()
                ->where('vendor_id', $vendor->id)
                ->where('channel', $channel)
                ->latest('id')
                ->firstOrFail();
            // Override hash with known test OTP so we test verify endpoint deterministically
            $record->update(['code_hash' => Hash::make('123456')]);

            $this->asBearer($onboardingToken)
                ->postJson('/api/vendor/onboarding/contact/verify-otp', ['channel' => $channel, 'code' => '123456'])
                ->assertOk();
        }

        // 4. Business type & legal info
        $this->asBearer($onboardingToken)
            ->putJson('/api/vendor/onboarding/business-type', [
                'business_type' => 'company',
                'offers_products' => true,
                'offers_services' => true,
            ])->assertOk();

        $this->asBearer($onboardingToken)
            ->putJson('/api/vendor/onboarding/business-info', [
                'legal_business_name' => 'شركة الدرع الآمن المحدودة',
            'trade_name_ar' => 'شركة الدرع الآمن',
                'commercial_registration_number' => '1010998877',
                'commercial_registration_issue_date' => '2024-01-01',
                'commercial_registration_expiry_date' => '2028-01-01',
                'tax_number' => '300998877600003',
                'country' => 'SA',
                'region' => 'الرياض',
                'city' => 'الرياض',
                'street_address' => 'طريق الملك فهد - حي العليا',
                'national_address' => 'RRRD2929',
            ])->assertOk();

        // 5. Authorized representative
        $this->asBearer($onboardingToken)
            ->putJson('/api/vendor/onboarding/representative', [
                'full_name' => 'أحمد الحربي',
                'job_title' => 'المدير العام',
                'national_id_number' => '1099887766',
                'national_id_expiry_date' => '2029-05-01',
                'phone' => '+966559998877',
                'email' => 'kyb-vendor@local.test',
                'national_id_type' => 'national_id',
            'is_owner' => true,
            ])->assertOk();

        // Premature submit must fail because mandatory documents are missing
        $this->asBearer($onboardingToken)
            ->postJson('/api/vendor/onboarding/submit', ['declaration_accepted' => true])
            ->assertStatus(422);

        // 6. Upload mandatory private KYB documents
        $mandatoryDocs = [
            'commercial_registration' => '2027-12-31',
            'tax_certificate' => null,
            'national_address_proof' => null,
            'representative_id' => '2028-06-30',
            'bank_certificate' => null,
            'civil_defense_license' => '2028-12-31',
        ];
        $firstDocId = null;
        foreach ($mandatoryDocs as $docType => $expiry) {
            $res = $this->asBearer($onboardingToken)
                ->post('/api/vendor/onboarding/documents', array_filter([
                    'document_type' => $docType,
                    'document_number' => 'DOC-' . strtoupper(substr($docType, 0, 4)),
                    'expiry_date' => $expiry,
                    'file' => UploadedFile::fake()->createWithContent($docType . '.pdf', "%PDF-1.4\n% synthetic testing fixture\n%%EOF\n"),
                ]), ['Accept' => 'application/json'])
                ->assertCreated();
            $firstDocId ??= (int) $res->json('data.id');
        }

        // Another vendor cannot download private KYB document
        $otherUser = User::factory()->create(['role' => 'vendor', 'status' => 'pending']);
        Vendor::create(['user_id' => $otherUser->id, 'store_name' => 'Other Store', 'status' => 'pending']);
        $otherToken = $otherUser->createToken('other', ['vendor:onboarding'])->plainTextToken;

        $this->asBearer($otherToken)
            ->get('/api/vendor/onboarding/documents/' . $firstDocId . '/download')
            ->assertNotFound();

        // 7. Storefront, operations, and encrypted bank IBAN
        $this->asBearer($onboardingToken)
            ->putJson('/api/vendor/onboarding/store-setup', [
                'store_name' => 'شركة الدرع الآمن لأنظمة الإطفاء',
                'store_description' => 'توريد وتركيب أنظمة إطفاء الحريق والإنذار المبكر المعتمدة للمنشآت.',
                'support_email' => 'support@safeshield.test',
                'support_phone' => '+966559998877',
                'covered_cities' => ['الرياض'],
            ])->assertOk();

        $this->asBearer($onboardingToken)
            ->putJson('/api/vendor/onboarding/operations', [
                'order_preparation_hours' => 24,
                'warehouse_address' => 'المستودع الرئيسي - الصناعية الثانية بالرياض',
                'return_policy_ar' => 'استرجاع خلال 14 يومًا للمنتجات بحالتها الأصلية.',
                'warranty_policy_ar' => 'ضمان سنتين ضد عيوب التصنيع.',
                'cancellation_policy_ar' => 'يمكن الإلغاء قبل خروج الشحنة للمندوب.',
                'service_sla_hours' => 12,
                'installation_terms_ar' => 'يشمل التركيب فحص الضغط والتشغيل التجريبي.',
            ])->assertOk();

        $this->asBearer($onboardingToken)
            ->putJson('/api/vendor/onboarding/financial', [
                'bank_name' => 'مصرف الراجحي',
                'beneficiary_name' => 'شركة الدرع الآمن المحدودة',
                'iban' => 'SA4420000001234567891234',
                'currency' => 'SAR',
                'terms_accepted' => true,
                'kyb_declaration_accepted' => true,
            ])->assertOk()
            ->assertJsonPath('data.bank_account.iban_masked', 'SA******************1234');
        $bank = $vendor->primaryBankAccount()->firstOrFail();
        $this->assertNotSame('SA4420000001234567891234', $bank->iban_encrypted);
        $this->assertSame('SA4420000001234567891234', \Illuminate\Support\Facades\Crypt::decryptString($bank->iban_encrypted));

        // 8. Submit application
        $this->asBearer($onboardingToken)
            ->postJson('/api/vendor/onboarding/submit', ['declaration_accepted' => true])
            ->assertOk()
            ->assertJsonPath('data.vendor.onboarding_status', 'submitted');

        // 9. Admin KYB review workflow: under-review -> request-info -> resubmit -> verify bank -> approve
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $adminToken = $admin->createToken('admin-kyb')->plainTextToken;

        $this->asBearer($adminToken)
            ->postJson('/api/admin/vendors/' . $vendor->id . '/under-review')
            ->assertOk()
            ->assertJsonPath('data.onboarding_status', 'under_review');

        $this->asBearer($adminToken)
            ->postJson('/api/admin/vendors/' . $vendor->id . '/request-info', [
                'notes' => 'يرجى التأكد من وضوح ختم الغرفة التجارية.',
                'requested_items' => ['commercial_registration'],
            ])->assertOk()
            ->assertJsonPath('data.onboarding_status', 'additional_information_required');

        $this->asBearer($onboardingToken)
            ->postJson('/api/vendor/onboarding/submit', ['declaration_accepted' => true])
            ->assertOk()
            ->assertJsonPath('data.vendor.onboarding_status', 'submitted');

        // Submission does not approve documents. The admin must review each
        // uploaded document before the final vendor approval can succeed.
        foreach ($vendor->fresh()->documents as $document) {
            $this->asBearer($adminToken)
                ->postJson('/api/admin/vendors/' . $vendor->id . '/documents/' . $document->id . '/review', [
                    'status' => 'approved',
                ])->assertOk();
        }

        $bankId = $vendor->primaryBankAccount()->firstOrFail()->id;
        $this->asBearer($adminToken)
            ->postJson('/api/admin/vendors/' . $vendor->id . '/bank-accounts/' . $bankId . '/review', [
                'status' => 'verified',
            ])->assertOk();

        $this->asBearer($adminToken)
            ->postJson('/api/admin/vendors/' . $vendor->id . '/approve')
            ->assertOk()
            ->assertJsonPath('data.status', 'active')
            ->assertJsonPath('data.onboarding_status', 'active');

        // 10. Active vendor login & withdrawal succeeds with verified bank
        $activeLogin = $this->postJson('/api/vendor/login', [
            'email' => 'kyb-vendor@local.test',
            'password' => 'StrongPass#2026',
        ])->assertOk();
        $activeToken = (string) $activeLogin->json('token');
        $this->assertNotSame('', $activeToken);

        VendorWallet::query()->updateOrCreate(
            ['vendor_id' => $vendor->id],
            ['balance' => 1200, 'currency' => 'SAR', 'status' => 'active']
        );

        $this->asBearer($activeToken)
            ->postJson('/api/vendor/wallet/withdrawals', [
                'amount' => 300,
                'reason' => 'دفعة تشغيلية',
                'idempotency_key' => 'kyb-wd-001',
            ])->assertCreated();

        // 11. Document expiry command marks expired mandatory doc & restricts new withdrawals
        $vendor->documents()->where('document_type', 'commercial_registration')->update([
            'expiry_date' => now()->subDay()->toDateString(),
            'verification_status' => 'approved',
        ]);

        $this->artisan('vendors:check-document-expiry')->assertExitCode(0);
        $this->assertSame('expired', $vendor->fresh()->onboarding_status);

        $this->asBearer($activeToken)
            ->postJson('/api/vendor/wallet/withdrawals', [
                'amount' => 100,
                'reason' => 'محاولة بعد انتهاء السجل',
                'idempotency_key' => 'kyb-wd-002',
            ])->assertStatus(422);
    }
}
