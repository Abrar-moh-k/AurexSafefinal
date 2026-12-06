<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Models\Vendor;
use App\Models\VendorBankAccount;
use App\Models\VendorCategoryQualification;
use App\Models\VendorContactVerification;
use App\Models\VendorDocument;
use App\Models\VendorOnboardingReview;
use App\Models\VendorRepresentative;
use App\Services\SmsGateway;
use App\Services\VendorEligibilityService;
use App\Services\VendorOnboardingRequirementsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

class VendorOnboardingController extends Controller
{
    public function __construct(
        private readonly VendorOnboardingRequirementsService $requirements,
        private readonly VendorEligibilityService $eligibility,
        private readonly SmsGateway $sms,
    ) {
    }

    public function requirements(Request $request): JsonResponse
    {
        $vendor = $request->user()?->vendor;
        $businessType = $request->string('business_type', $vendor?->business_type ?? 'company')->toString();
        $offersProducts = $request->has('offers_products')
            ? $request->boolean('offers_products')
            : (bool) ($vendor?->offers_products ?? true);
        $offersServices = $request->has('offers_services')
            ? $request->boolean('offers_services')
            : (bool) ($vendor?->offers_services ?? false);
        $isOwner = $request->has('is_owner')
            ? $request->boolean('is_owner')
            : (bool) ($vendor?->representative?->is_owner ?? true);

        return response()->json([
            'success' => true,
            'data' => $this->requirements->requirementsFor($businessType, $offersProducts, $offersServices, $isOwner),
        ]);
    }

    public function onboardingLogin(Request $request): JsonResponse
    {
        $credentials = $request->validate([
            'email' => ['required', 'email:rfc'],
            'password' => ['required', 'string'],
        ]);

        $user = User::query()
            ->with('vendor')
            ->where('email', strtolower(trim($credentials['email'])))
            ->where('role', 'vendor')
            ->first();

        if ($user === null || $user->vendor === null || !Hash::check($credentials['password'], $user->password)) {
            return response()->json([
                'success' => false,
                'message' => 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
            ], Response::HTTP_UNAUTHORIZED);
        }

        if ($user->status === 'suspended' || $user->vendor->status === 'suspended') {
            return response()->json([
                'success' => false,
                'message' => 'الحساب موقوف مؤقتًا من الإدارة.',
                'account_status' => 'suspended',
                'status_reason' => $user->vendor->status_reason ?: $user->status_reason,
            ], Response::HTTP_FORBIDDEN);
        }

        $abilities = $user->isActive() && $user->vendor->status === 'active'
            ? ['*']
            : ['vendor:onboarding'];

        $token = $user->createToken('aurexsafe-vendor-onboarding', $abilities)->plainTextToken;

        return response()->json([
            'success' => true,
            'token' => $token,
            'access_token' => $token,
            'token_type' => 'Bearer',
            'is_full_access' => $abilities === ['*'],
            'data' => $this->fullStatusPayload($user->vendor),
        ]);
    }

    public function status(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);

        return response()->json([
            'success' => true,
            'data' => $this->fullStatusPayload($vendor),
        ]);
    }

    public function sendContactOtp(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);
        $user = $request->user();

        $data = $request->validate([
            'channel' => ['required', 'in:email,phone'],
            'target' => ['nullable', 'string', 'max:180'],
        ]);

        $channel = $data['channel'];
        $target = trim((string) ($data['target'] ?? ($channel === 'email' ? $user->email : $user->phone)));

        if ($target === '') {
            return response()->json(['success' => false, 'message' => 'بيانات جهة الاتصال غير متوفرة.'], 422);
        }

        if ($channel === 'email' && strtolower($target) !== strtolower($user->email)) {
            $request->validate(['target' => ['email:rfc', Rule::unique('users', 'email')->ignore($user->id)]]);
            $user->update(['email' => strtolower($target)]);
            $vendor->update(['email_verified_at' => null]);
            $target = strtolower($target);
        } elseif ($channel === 'phone' && $target !== $user->phone) {
            $request->validate(['target' => ['string', 'min:7', 'max:30', Rule::unique('users', 'phone')->ignore($user->id)]]);
            $user->update(['phone' => $target]);
            $vendor->update(['phone_verified_at' => null]);
        }

        $latest = VendorContactVerification::query()
            ->where('vendor_id', $vendor->id)
            ->where('channel', $channel)
            ->whereNull('verified_at')
            ->latest('id')
            ->first();

        if ($latest !== null && $latest->last_sent_at !== null && $latest->last_sent_at->gt(now()->subSeconds(60))) {
            $wait = (int) now()->diffInSeconds($latest->last_sent_at->addSeconds(60));
            return response()->json([
                'success' => false,
                'message' => "يرجى الانتظار {$wait} ثانية قبل طلب رمز تحقق جديد.",
                'retry_after_seconds' => max(1, $wait),
            ], Response::HTTP_TOO_MANY_REQUESTS);
        }

        $recentHourCount = VendorContactVerification::query()
            ->where('vendor_id', $vendor->id)
            ->where('channel', $channel)
            ->where('created_at', '>=', now()->subHour())
            ->count();

        if ($recentHourCount >= 5) {
            return response()->json([
                'success' => false,
                'message' => 'تم تجاوز الحد الأقصى لطلبات رمز التحقق خلال الساعة الحالية.',
            ], Response::HTTP_TOO_MANY_REQUESTS);
        }

        $code = (string) random_int(100000, 999999);
        VendorContactVerification::create([
            'user_id' => $user->id,
            'vendor_id' => $vendor->id,
            'channel' => $channel,
            'target' => $target,
            'code_hash' => Hash::make($code),
            'attempts' => 0,
            'max_attempts' => 5,
            'resend_count' => $recentHourCount,
            'last_sent_at' => now(),
            'expires_at' => now()->addMinutes(10),
        ]);

        try {
            if ($channel === 'email') {
                Mail::raw("رمز التحقق الخاص بتاجر AurexSafe هو: {$code} (صالح لمدة 10 دقائق).", function ($msg) use ($target): void {
                    $msg->to($target)->subject('AurexSafe Vendor — رمز توثيق البريد الإلكتروني');
                });
            } else {
                $this->sms->send($target, "رمز التحقق لتوثيق حساب التاجر في AurexSafe هو: {$code}. صالح لمدة 10 دقائق.");
            }
        } catch (\Throwable $e) {
            $verification->delete();
            report($e);

            return response()->json([
                'success' => false,
                'code' => 'delivery_failed',
                'message' => 'تعذر إرسال رمز التحقق حاليًا. تحقق من إعدادات مزود الرسائل أو البريد وحاول لاحقًا.',
            ], Response::HTTP_SERVICE_UNAVAILABLE);
        }

        $response = [
            'success' => true,
            'message' => $channel === 'email'
                ? 'تم إرسال رمز التحقق المكون من 6 أرقام إلى البريد الإلكتروني.'
                : 'تم إرسال رمز التحقق المكون من 6 أرقام إلى رقم الجوال.',
            'channel' => $channel,
            'target' => $target,
            'expires_in_seconds' => 600,
        ];

        if (app()->environment(['testing', 'local'])) {
            $response['debug_code'] = $code;
        }

        return response()->json($response);
    }

    public function verifyContactOtp(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);
        $data = $request->validate([
            'channel' => ['required', 'in:email,phone'],
            'code' => ['required', 'digits:6'],
        ]);

        $record = VendorContactVerification::query()
            ->where('vendor_id', $vendor->id)
            ->where('channel', $data['channel'])
            ->whereNull('verified_at')
            ->latest('id')
            ->first();

        if ($record === null || $record->isExpired()) {
            return response()->json([
                'success' => false,
                'message' => 'رمز التحقق منتهي الصلاحية أو غير موجود. يرجى طلب رمز جديد.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        if ($record->attempts >= $record->max_attempts) {
            return response()->json([
                'success' => false,
                'message' => 'تم استنفاد محاولات التحقق المسموحة لهذا الرمز. اطلب رمزًا جديدًا.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        if (!Hash::check($data['code'], $record->code_hash)) {
            $record->increment('attempts');
            return response()->json([
                'success' => false,
                'message' => 'رمز التحقق غير صحيح.',
                'remaining_attempts' => max(0, $record->max_attempts - $record->attempts),
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        DB::transaction(function () use ($record, $vendor, $data): void {
            $record->update(['verified_at' => now()]);
            if ($data['channel'] === 'email') {
                $vendor->update(['email_verified_at' => now()]);
                $vendor->user?->forceFill(['email_verified_at' => now()])->save();
            } else {
                $vendor->update(['phone_verified_at' => now()]);
            }
            $this->requirements->syncAutoProgressState($vendor->refresh());
        });

        return response()->json([
            'success' => true,
            'message' => $data['channel'] === 'email' ? 'تم توثيق البريد الإلكتروني بنجاح.' : 'تم توثيق رقم الجوال بنجاح.',
            'data' => $this->fullStatusPayload($vendor->refresh()),
        ]);
    }

    public function updateBusinessType(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);
        $this->ensureEditable($vendor);

        $data = $request->validate([
            'business_type' => ['required', 'string', Rule::in(array_keys(VendorOnboardingRequirementsService::BUSINESS_TYPES))],
            'offers_products' => ['required', 'boolean'],
            'offers_services' => ['required', 'boolean'],
        ]);

        $typeSpec = VendorOnboardingRequirementsService::BUSINESS_TYPES[$data['business_type']];
        if (!$typeSpec['allows_products']) {
            $data['offers_products'] = false;
            $data['offers_services'] = true;
        }

        if (!$data['offers_products'] && !$data['offers_services']) {
            return response()->json([
                'success' => false,
                'message' => 'يجب اختيار تقديم المنتجات أو الخدمات أو كليهما.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $vendor->update($data);
        $this->requirements->syncAutoProgressState($vendor->refresh());

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ نوع النشاط التجاري وتحديث المتطلبات الديناميكية.',
            'data' => $this->fullStatusPayload($vendor->refresh()),
        ]);
    }

    public function updateBusinessInfo(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);
        $this->ensureEditable($vendor);

        $normalizedType = $this->requirements->normalizeBusinessType($vendor->business_type);
        $typeSpec = VendorOnboardingRequirementsService::BUSINESS_TYPES[$normalizedType];

        $data = $request->validate([
            'legal_business_name' => ['required', 'string', 'min:3', 'max:200'],
            'trade_name_ar' => ['required', 'string', 'min:2', 'max:180'],
            'trade_name_en' => ['nullable', 'string', 'max:180'],
            'commercial_registration_number' => [$typeSpec['requires_cr'] ? 'required' : 'nullable', 'string', 'max:80'],
            'commercial_registration_issue_date' => ['nullable', 'date'],
            'commercial_registration_expiry_date' => [$typeSpec['requires_cr'] ? 'required' : 'nullable', 'date', 'after:today'],
            'is_vat_registered' => ['nullable', 'boolean'],
            'tax_number' => [$typeSpec['requires_tax'] ? 'required' : 'nullable', 'string', 'max:80'],
            'municipality_license_number' => [$typeSpec['requires_municipality'] ? 'required' : 'nullable', 'string', 'max:80'],
            'practitioner_license_number' => [$typeSpec['requires_practitioner_license'] ? 'required' : 'nullable', 'string', 'max:80'],
            'country' => ['nullable', 'string', 'max:10'],
            'region' => ['required', 'string', 'max:120'],
            'city' => ['required', 'string', 'max:120'],
            'district' => ['nullable', 'string', 'max:120'],
            'street_address' => ['required', 'string', 'min:4', 'max:255'],
            'postal_code' => ['nullable', 'string', 'max:30'],
            'national_address' => ['nullable', 'string', 'max:160'],
        ]);

        if (trim((string) $vendor->store_name) === '' || str_starts_with((string) $vendor->store_name, 'متجر ')) {
            $data['store_name'] = $data['trade_name_ar'];
        }

        $vendor->update($data);
        $this->requirements->syncAutoProgressState($vendor->refresh());

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ البيانات القانونية والتجارية للمنشأة.',
            'data' => $this->fullStatusPayload($vendor->refresh()),
        ]);
    }

    public function updateRepresentative(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);
        $this->ensureEditable($vendor);

        $data = $request->validate([
            'full_name' => ['required', 'string', 'min:3', 'max:160'],
            'job_title' => ['required', 'string', 'min:2', 'max:120'],
            'national_id_type' => ['required', 'in:national_id,iqama,passport'],
            'national_id_number' => ['required', 'string', 'min:6', 'max:30'],
            'national_id_expiry_date' => ['required', 'date', 'after:today'],
            'phone' => ['required', 'string', 'min:7', 'max:40'],
            'email' => ['required', 'email:rfc', 'max:160'],
            'is_owner' => ['required', 'boolean'],
            'authorization_document_id' => ['nullable', 'integer'],
        ]);

        $rawId = preg_replace('/\s+/', '', $data['national_id_number']) ?: $data['national_id_number'];
        $masked = VendorBankAccount::maskIdentifier($rawId);

        VendorRepresentative::query()->updateOrCreate(
            ['vendor_id' => $vendor->id],
            [
                'full_name' => trim($data['full_name']),
                'job_title' => trim($data['job_title']),
                'national_id_type' => $data['national_id_type'],
                'national_id_masked' => $masked,
                'national_id_hash' => hash('sha256', $rawId),
                'national_id_encrypted' => Crypt::encryptString($rawId),
                'national_id_expiry_date' => $data['national_id_expiry_date'],
                'phone' => trim($data['phone']),
                'email' => strtolower(trim($data['email'])),
                'is_owner' => (bool) $data['is_owner'],
                'authorization_document_id' => $data['authorization_document_id'] ?? null,
            ]
        );

        $this->requirements->syncAutoProgressState($vendor->refresh());

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ بيانات المالك / المفوض الرسمي بنجاح.',
            'data' => $this->fullStatusPayload($vendor->refresh()),
        ]);
    }

    public function documents(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);
        $eval = $this->requirements->evaluateVendor($vendor);

        return response()->json([
            'success' => true,
            'data' => [
                'checklist' => $eval['document_checklist'],
                'documents' => $vendor->documents()->latest()->get()->map(fn (VendorDocument $d): array => $this->requirements->formatDocument($d))->values()->all(),
            ],
        ]);
    }

    public function uploadDocument(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);

        $data = $request->validate([
            'document_type' => ['required', 'string', Rule::in(array_keys(VendorOnboardingRequirementsService::DOCUMENT_CATALOG))],
            'document_number' => ['nullable', 'string', 'max:100'],
            'category_scope' => ['nullable', 'string', 'max:80'],
            'issue_date' => ['nullable', 'date'],
            'expiry_date' => ['nullable', 'date', 'after:today'],
            'file' => ['required', 'file', 'max:10240', 'mimes:pdf,jpg,jpeg,png'],
        ]);

        $docMeta = VendorOnboardingRequirementsService::DOCUMENT_CATALOG[$data['document_type']];
        if ($docMeta['requires_expiry'] && empty($data['expiry_date'])) {
            return response()->json([
                'success' => false,
                'message' => 'تاريخ انتهاء الصلاحية إلزامي لهذه الوثيقة.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $file = $request->file('file');
        $realMime = (string) $file->getMimeType();
        if (!in_array($realMime, ['application/pdf', 'image/jpeg', 'image/png'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'نوع الملف غير مدعوم أمنيًا. يُسمح فقط بملفات PDF وJPG وPNG.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $ext = strtolower($file->getClientOriginalExtension() ?: 'pdf');
        $safeName = Str::uuid()->toString() . '.' . $ext;
        $dir = 'private/vendor-kyb/' . $vendor->id;
        $storedPath = Storage::disk('local')->putFileAs($dir, $file, $safeName);
        $checksum = hash_file('sha256', $file->getRealPath());

        $doc = DB::transaction(function () use ($vendor, $data, $docMeta, $storedPath, $file, $realMime, $checksum): VendorDocument {
            $created = VendorDocument::create([
                'vendor_id' => $vendor->id,
                'document_type' => $data['document_type'],
                'category_scope' => $data['category_scope'] ?? null,
                'title' => $docMeta['title_ar'],
                'document_number' => $data['document_number'] ?? null,
                'disk' => 'local',
                'file_path' => (string) $storedPath,
                'original_name' => $file->getClientOriginalName(),
                'mime_type' => $realMime,
                'file_size' => (int) $file->getSize(),
                'checksum_sha256' => $checksum ?: null,
                'issue_date' => $data['issue_date'] ?? null,
                'expiry_date' => $data['expiry_date'] ?? null,
                'is_mandatory' => true,
                'verification_status' => 'pending',
            ]);

            $this->requirements->syncAutoProgressState($vendor->refresh());
            return $created;
        });

        return response()->json([
            'success' => true,
            'message' => 'تم رفع الوثيقة وحفظها في الخزنة المشفرة للمراجعة.',
            'data' => $this->requirements->formatDocument($doc),
        ], Response::HTTP_CREATED);
    }

    public function downloadDocument(Request $request, VendorDocument $document): StreamedResponse
    {
        $vendor = $this->vendor($request);
        abort_unless((int) $document->vendor_id === (int) $vendor->id, Response::HTTP_NOT_FOUND, 'الوثيقة غير موجودة.');
        abort_unless(Storage::disk($document->disk)->exists($document->file_path), Response::HTTP_NOT_FOUND, 'ملف الوثيقة غير متاح.');

        return Storage::disk($document->disk)->download(
            $document->file_path,
            $document->original_name,
            ['Content-Type' => $document->mime_type]
        );
    }

    public function deleteDocument(Request $request, VendorDocument $document): JsonResponse
    {
        $vendor = $this->vendor($request);
        abort_unless((int) $document->vendor_id === (int) $vendor->id, Response::HTTP_NOT_FOUND, 'الوثيقة غير موجودة.');
        abort_if($document->verification_status === 'approved', Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن حذف وثيقة معتمدة؛ يمكنك رفع نسخة محدثة للتجديد.');

        Storage::disk($document->disk)->delete($document->file_path);
        $document->delete();
        $this->requirements->syncAutoProgressState($vendor->refresh());

        return response()->json([
            'success' => true,
            'message' => 'تم حذف الوثيقة.',
        ]);
    }

    public function updateStoreSetup(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);
        $this->ensureEditable($vendor);

        $data = $request->validate([
            'store_name' => ['required', 'string', 'min:2', 'max:160'],
            'store_description' => ['required', 'string', 'min:15', 'max:5000'],
            'logo_url' => ['nullable', 'string', 'max:500'],
            'banner_url' => ['nullable', 'string', 'max:500'],
            'support_email' => ['nullable', 'email:rfc', 'max:160'],
            'support_phone' => ['required', 'string', 'min:7', 'max:40'],
            'whatsapp_phone' => ['nullable', 'string', 'max:40'],
            'website_url' => ['nullable', 'url', 'max:300'],
            'covered_cities' => ['required', 'array', 'min:1'],
            'covered_cities.*' => ['string', 'max:100'],
            'working_hours' => ['nullable', 'array'],
            'emergency_service_supported' => ['nullable', 'boolean'],
        ]);

        $slugBase = Str::slug($data['store_name']) ?: ('vendor-' . $vendor->id);
        $slug = $slugBase . '-' . $vendor->id;

        $vendor->update($data + ['store_slug' => $slug]);
        $this->requirements->syncAutoProgressState($vendor->refresh());

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ هوية المتجر ونطاق التغطية.',
            'data' => $this->fullStatusPayload($vendor->refresh()),
        ]);
    }

    public function updateOperations(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);

        $offersProducts = (bool) ($vendor->offers_products ?? true);
        $offersServices = (bool) ($vendor->offers_services ?? false);

        $data = $request->validate([
            'order_preparation_hours' => ['nullable', 'integer', 'min:1', 'max:720'],
            'shipping_partner_preference' => ['nullable', 'string', 'max:120'],
            'warehouse_address' => [$offersProducts ? 'required' : 'nullable', 'string', 'min:4', 'max:500'],
            'return_policy_ar' => [$offersProducts ? 'required' : 'nullable', 'string', 'min:10', 'max:4000'],
            'warranty_policy_ar' => [$offersProducts ? 'required' : 'nullable', 'string', 'min:10', 'max:4000'],
            'cancellation_policy_ar' => ['nullable', 'string', 'max:4000'],
            'installation_terms_ar' => [$offersServices ? 'required' : 'nullable', 'string', 'min:10', 'max:4000'],
            'service_sla_hours' => [$offersServices ? 'required' : 'nullable', 'integer', 'min:1', 'max:720'],
        ]);

        $vendor->update($data);
        $this->requirements->syncAutoProgressState($vendor->refresh());

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ إعدادات التشغيل والسياسات المعتمدة.',
            'data' => $this->fullStatusPayload($vendor->refresh()),
        ]);
    }

    public function updateFinancial(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);

        $data = $request->validate([
            'bank_name' => ['required', 'string', 'min:2', 'max:140'],
            'beneficiary_name' => ['required', 'string', 'min:3', 'max:180'],
            'iban' => ['required', 'string', 'min:10', 'max:34', 'regex:/^[A-Za-z0-9\s]+$/'],
            'account_number' => ['nullable', 'string', 'min:6', 'max:34'],
            'swift_code' => ['nullable', 'string', 'max:20'],
            'branch_name' => ['nullable', 'string', 'max:140'],
            'currency' => ['nullable', 'string', 'size:3'],
            'bank_certificate_document_id' => ['nullable', 'integer'],
        ]);

        $cleanIban = strtoupper(preg_replace('/\s+/', '', $data['iban']) ?: $data['iban']);
        $cleanAcc = !empty($data['account_number']) ? (preg_replace('/\s+/', '', $data['account_number']) ?: null) : null;

        DB::transaction(function () use ($vendor, $data, $cleanIban, $cleanAcc): void {
            VendorBankAccount::query()->where('vendor_id', $vendor->id)->update(['is_primary' => false]);

            VendorBankAccount::create([
                'vendor_id' => $vendor->id,
                'bank_name' => trim($data['bank_name']),
                'beneficiary_name' => trim($data['beneficiary_name']),
                'iban_encrypted' => Crypt::encryptString($cleanIban),
                'iban_masked' => VendorBankAccount::maskIdentifier($cleanIban),
                'iban_last4' => substr($cleanIban, -4),
                'account_number_encrypted' => $cleanAcc !== null ? Crypt::encryptString($cleanAcc) : null,
                'account_number_last4' => $cleanAcc !== null ? substr($cleanAcc, -4) : null,
                'swift_code' => $data['swift_code'] ?? null,
                'branch_name' => $data['branch_name'] ?? null,
                'currency' => strtoupper($data['currency'] ?? 'SAR'),
                'bank_certificate_document_id' => $data['bank_certificate_document_id'] ?? null,
                'verification_status' => 'pending',
                'is_primary' => true,
            ]);

            $this->requirements->syncAutoProgressState($vendor->refresh());
        });

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ البيانات البنكية بنجاح وإرسالها للتوثيق المالي.',
            'data' => $this->fullStatusPayload($vendor->refresh()),
        ]);
    }

    public function storeCategoryQualification(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);

        $data = $request->validate([
            'category_id' => ['required', 'integer', 'exists:categories,id'],
            'scope_type' => ['required', 'in:product,service'],
            'certificate_document_id' => ['nullable', 'integer'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);

        if (!empty($data['certificate_document_id'])) {
            abort_unless(
                VendorDocument::query()->where('vendor_id', $vendor->id)->where('id', $data['certificate_document_id'])->exists(),
                422,
                'وثيقة الشهادة المحددة غير تابعة لهذا المتجر.'
            );
        }

        $qualification = VendorCategoryQualification::query()->updateOrCreate(
            [
                'vendor_id' => $vendor->id,
                'category_id' => $data['category_id'],
                'scope_type' => $data['scope_type'],
            ],
            [
                'status' => 'pending',
                'certificate_document_id' => $data['certificate_document_id'] ?? null,
                'notes' => $data['notes'] ?? null,
                'rejection_reason' => null,
            ]
        );

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال طلب التأهيل الفني للفئة للمراجعة.',
            'data' => [
                'id' => $qualification->id,
                'category_id' => $qualification->category_id,
                'scope_type' => $qualification->scope_type,
                'status' => $qualification->status,
            ],
        ], Response::HTTP_CREATED);
    }

    public function submit(Request $request): JsonResponse
    {
        $vendor = $this->vendor($request);
        $request->validate([
            'declaration_accepted' => ['accepted'],
        ]);

        $eval = $this->requirements->evaluateVendor($vendor);
        if (!empty($eval['approval_missing_items'])) {
            return response()->json([
                'success' => false,
                'message' => 'لا يمكن إرسال الطلب للمراجعة قبل استكمال جميع المتطلبات الإلزامية.',
                'missing_items' => $eval['approval_missing_items'],
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $previous = (string) ($vendor->onboarding_status ?: 'draft');
        if (!$this->requirements->canTransition($previous, 'submitted')) {
            return response()->json([
                'success' => false,
                'message' => 'حالة الطلب الحالية لا تسمح بإعادة الإرسال الآن.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        DB::transaction(function () use ($vendor, $request, $previous, $eval): void {
            $vendor->update([
                'onboarding_status' => 'submitted',
                'status' => $vendor->status === 'active' ? 'active' : 'pending',
                'onboarding_step' => 10,
                'completion_percentage' => $eval['completion_percentage'],
                'submitted_at' => now(),
                'additional_info_notes' => null,
                'additional_info_items' => null,
            ]);

            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $request->user()?->id,
                'action' => 'submitted',
                'previous_status' => $previous,
                'new_status' => 'submitted',
                'notes' => 'قدم التاجر ملف التوثيق والامتثال الكامل للمراجعة.',
            ]);

            DB::table('admin_notifications')->insert([
                'title' => 'طلب توثيق تاجر جديد جاهز للمراجعة',
                'body' => "قدم المتجر ({$vendor->store_name}) ملف الاعتماد الكامل للمراجعة.",
                'type' => 'vendor_onboarding',
                'read_at' => null,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال ملف المتجر والوثائق الرسمية لفريق المراجعة والاعتماد بنجاح.',
            'data' => $this->fullStatusPayload($vendor->refresh()),
        ]);
    }

    private function vendor(Request $request): Vendor
    {
        $vendor = $request->user()?->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');
        return $vendor;
    }

    private function ensureEditable(Vendor $vendor): void
    {
        abort_if(
            in_array($vendor->onboarding_status, ['under_review', 'suspended'], true),
            Response::HTTP_UNPROCESSABLE_ENTITY,
            'الملف قيد المراجعة الإدارية حاليًا ولا يمكن تعديل بياناته القانونية حتى انتهاء المراجعة.'
        );
    }

    private function fullStatusPayload(Vendor $vendor): array
    {
        $vendor->load(['user', 'representative', 'documents', 'primaryBankAccount', 'onboardingReviews', 'categoryQualifications.category']);
        $eval = $this->requirements->evaluateVendor($vendor);
        $bank = $vendor->primaryBankAccount;
        $rep = $vendor->representative;

        return [
            'vendor' => [
                'id' => $vendor->id,
                'store_name' => $vendor->store_name,
                'store_description' => $vendor->store_description,
                'legal_business_name' => $vendor->legal_business_name,
                'trade_name_ar' => $vendor->trade_name_ar,
                'trade_name_en' => $vendor->trade_name_en,
                'business_type' => $vendor->business_type,
                'commercial_registration_number' => $vendor->commercial_registration_number,
                'commercial_registration_issue_date' => $vendor->commercial_registration_issue_date?->toDateString(),
                'commercial_registration_expiry_date' => $vendor->commercial_registration_expiry_date?->toDateString(),
                'tax_number' => $vendor->tax_number,
                'is_vat_registered' => (bool) $vendor->is_vat_registered,
                'municipality_license_number' => $vendor->municipality_license_number,
                'practitioner_license_number' => $vendor->practitioner_license_number,
                'country' => $vendor->country ?? 'YE',
                'region' => $vendor->region,
                'city' => $vendor->city ?: $vendor->user?->address_city,
                'district' => $vendor->district,
                'street_address' => $vendor->street_address ?: $vendor->user?->address_details,
                'postal_code' => $vendor->postal_code,
                'national_address' => $vendor->national_address,
                'logo_url' => $vendor->logo_url,
                'banner_url' => $vendor->banner_url,
                'support_email' => $vendor->support_email ?: $vendor->user?->email,
                'support_phone' => $vendor->support_phone ?: $vendor->user?->phone,
                'whatsapp_phone' => $vendor->whatsapp_phone,
                'website_url' => $vendor->website_url,
                'covered_cities' => $vendor->covered_cities ?? [],
                'working_hours' => $vendor->working_hours ?? [],
                'offers_products' => (bool) ($vendor->offers_products ?? true),
                'offers_services' => (bool) ($vendor->offers_services ?? false),
                'emergency_service_supported' => (bool) ($vendor->emergency_service_supported ?? false),
                'order_preparation_hours' => (int) ($vendor->order_preparation_hours ?? 24),
                'shipping_partner_preference' => $vendor->shipping_partner_preference,
                'warehouse_address' => $vendor->warehouse_address,
                'return_policy_ar' => $vendor->return_policy_ar,
                'warranty_policy_ar' => $vendor->warranty_policy_ar,
                'cancellation_policy_ar' => $vendor->cancellation_policy_ar,
                'installation_terms_ar' => $vendor->installation_terms_ar,
                'service_sla_hours' => $vendor->service_sla_hours,
                'status' => $vendor->status,
                'status_reason' => $vendor->status_reason,
                'onboarding_status' => $eval['onboarding_status'],
                'onboarding_status_label_ar' => $eval['onboarding_status_label_ar'],
                'onboarding_step' => (int) ($vendor->onboarding_step ?? 1),
                'completion_percentage' => $eval['completion_percentage'],
                'email_verified' => $vendor->email_verified_at !== null || $vendor->status === 'active',
                'phone_verified' => $vendor->phone_verified_at !== null || $vendor->status === 'active',
                'email' => $vendor->user?->email,
                'phone' => $vendor->user?->phone,
                'additional_info_notes' => $vendor->additional_info_notes,
                'additional_info_items' => $vendor->additional_info_items ?? [],
                'submitted_at' => $vendor->submitted_at?->toIso8601String(),
                'approved_at' => $vendor->approved_at?->toIso8601String(),
            ],
            'representative' => $rep === null ? null : [
                'id' => $rep->id,
                'full_name' => $rep->full_name,
                'job_title' => $rep->job_title,
                'national_id_type' => $rep->national_id_type,
                'national_id_masked' => $rep->national_id_masked,
                'national_id_expiry_date' => $rep->national_id_expiry_date?->toDateString(),
                'phone' => $rep->phone,
                'email' => $rep->email,
                'is_owner' => (bool) $rep->is_owner,
                'authorization_document_id' => $rep->authorization_document_id,
            ],
            'bank_account' => $bank === null ? null : [
                'id' => $bank->id,
                'bank_name' => $bank->bank_name,
                'beneficiary_name' => $bank->beneficiary_name,
                'iban_masked' => $bank->iban_masked,
                'iban_last4' => $bank->iban_last4,
                'account_number_last4' => $bank->account_number_last4,
                'swift_code' => $bank->swift_code,
                'branch_name' => $bank->branch_name,
                'currency' => $bank->currency,
                'verification_status' => $bank->verification_status,
                'rejection_reason' => $bank->rejection_reason,
                'verified_at' => $bank->verified_at?->toIso8601String(),
            ],
            'category_qualifications' => $vendor->categoryQualifications->map(static fn ($q): array => [
                'id' => $q->id,
                'category_id' => $q->category_id,
                'category_name' => $q->category?->name,
                'scope_type' => $q->scope_type,
                'status' => $q->status,
                'notes' => $q->notes,
                'rejection_reason' => $q->rejection_reason,
            ])->values()->all(),
            'reviews_history' => $vendor->onboardingReviews()->latest()->limit(15)->get()->map(static fn ($r): array => [
                'id' => $r->id,
                'action' => $r->action,
                'previous_status' => $r->previous_status,
                'new_status' => $r->new_status,
                'notes' => $r->notes,
                'requested_items' => $r->requested_items ?? [],
                'created_at' => $r->created_at?->toIso8601String(),
            ])->values()->all(),
            'evaluation' => $eval,
            'eligibility' => $this->eligibility->summary($vendor),
        ];
    }
}
