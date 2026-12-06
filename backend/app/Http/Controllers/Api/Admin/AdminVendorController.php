<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminVendorResource;
use App\Models\Vendor;
use App\Models\VendorBankAccount;
use App\Models\VendorCategoryQualification;
use App\Models\VendorDocument;
use App\Models\VendorOnboardingReview;
use App\Services\ActivityLogger;
use App\Services\VendorOnboardingRequirementsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

class AdminVendorController extends Controller
{
    public function __construct(private readonly VendorOnboardingRequirementsService $requirements) {}

    public function index(Request $request): JsonResponse
    {
        $query = Vendor::query()->with('user')->withCount(['products', 'services']);
        $search = trim($request->string('search')->toString());
        if ($search !== '') {
            $query->where(static fn ($builder) => $builder
                ->where('store_name', 'like', '%' . $search . '%')
                ->orWhere('commercial_registration_number', 'like', '%' . $search . '%')
                ->orWhereHas('user', static fn ($user) => $user
                    ->where('name', 'like', '%' . $search . '%')
                    ->orWhere('email', 'like', '%' . $search . '%')
                    ->orWhere('phone', 'like', '%' . $search . '%')));
        }
        if ($request->filled('status')) {
            $status = $request->string('status')->toString();
            if ($status === 'pending') {
                $query->where(static fn ($builder) => $builder
                    ->where('status', 'pending')
                    ->orWhereHas('user', static fn ($user) => $user->where('status', 'pending')));
            } elseif ($status === 'suspended') {
                $query->where(static fn ($builder) => $builder
                    ->where('status', 'suspended')
                    ->orWhereHas('user', static fn ($user) => $user->where('status', 'suspended')));
            } else {
                $query->where('status', $status);
            }
        }
        if ($request->filled('onboarding_status')) {
            $query->where('onboarding_status', $request->string('onboarding_status')->toString());
        }

        $perPage = min(max($request->integer('per_page', 15), 1), 100);
        $paginator = $query->latest()->paginate($perPage)->withQueryString();

        return response()->json([
            'success' => true,
            'data' => AdminVendorResource::collection($paginator)->resolve(),
            'meta' => $this->meta($paginator),
            'stats' => $this->stats(),
        ]);
    }

    public function show(Vendor $vendor): JsonResponse
    {
        $vendor->load([
            'user',
            'representative',
            'documents',
            'bankAccounts',
            'onboardingReviews',
        ])->loadCount(['products', 'services']);

        return response()->json([
            'success' => true,
            'data' => (new AdminVendorResource($vendor))->resolve(),
        ]);
    }

    public function markUnderReview(Request $request, Vendor $vendor, ActivityLogger $activityLogger): JsonResponse
    {
        $previous = (string) ($vendor->onboarding_status ?: 'submitted');
        DB::transaction(function () use ($request, $vendor, $previous, $activityLogger): void {
            $vendor->update([
                'onboarding_status' => 'under_review',
                'under_review_at' => now(),
            ]);
            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $request->user()?->id,
                'action' => 'under_review',
                'previous_status' => $previous,
                'new_status' => 'under_review',
                'notes' => 'بدأ فريق الاعتماد بمراجعة ملف التاجر.',
            ]);
            $activityLogger->record($request, 'admin.vendor.under_review', $vendor, 'بدء مراجعة ملف التوثيق للتاجر.');
            $this->notifyVendor($vendor, 'ملفك قيد المراجعة', 'يقوم فريق الاعتماد حاليًا بمراجعة وثائق وبيانات متجرك.');
        });

        return $this->show($vendor->fresh());
    }

    public function requestAdditionalInfo(Request $request, Vendor $vendor, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate([
            'notes' => ['required', 'string', 'min:5', 'max:2000'],
            'requested_items' => ['nullable', 'array', 'max:20'],
            'requested_items.*' => ['string', 'max:200'],
        ]);

        $previous = (string) ($vendor->onboarding_status ?: 'submitted');
        DB::transaction(function () use ($request, $vendor, $data, $previous, $activityLogger): void {
            $vendor->update([
                'onboarding_status' => 'additional_information_required',
                'additional_info_requested_at' => now(),
                'additional_info_notes' => trim($data['notes']),
                'additional_info_items' => $data['requested_items'] ?? [],
                'status_reason' => trim($data['notes']),
            ]);
            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $request->user()?->id,
                'action' => 'request_additional_info',
                'previous_status' => $previous,
                'new_status' => 'additional_information_required',
                'notes' => trim($data['notes']),
                'requested_items' => $data['requested_items'] ?? [],
            ]);
            $activityLogger->record($request, 'admin.vendor.requested_info', $vendor, 'طلب معلومات إضافية من التاجر.', ['notes' => $data['notes']]);
            $this->notifyVendor($vendor, 'مطلوب استكمال بيانات لطلب الاعتماد', trim($data['notes']));
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال طلب استكمال المعلومات إلى التاجر.',
            'data' => (new AdminVendorResource($vendor->fresh()->load(['user', 'documents', 'bankAccounts'])->loadCount(['products', 'services'])))->resolve(),
        ]);
    }

    public function reviewDocument(Request $request, Vendor $vendor, VendorDocument $document, ActivityLogger $activityLogger): JsonResponse
    {
        abort_unless((int) $document->vendor_id === (int) $vendor->id, 404, 'الوثيقة غير تابعة لهذا التاجر.');

        $data = $request->validate([
            'status' => ['required', Rule::in(['approved', 'rejected', 'resubmission_required'])],
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        if (in_array($data['status'], ['rejected', 'resubmission_required'], true) && trim((string) ($data['reason'] ?? '')) === '') {
            return response()->json(['success' => false, 'message' => 'يرجى كتابة سبب رفض الوثيقة أو طلب إعادة الرفع.'], 422);
        }

        DB::transaction(function () use ($request, $vendor, $document, $data, $activityLogger): void {
            $document->update([
                'verification_status' => $data['status'],
                'rejection_reason' => $data['status'] === 'approved' ? null : trim((string) $data['reason']),
                'reviewed_by' => $request->user()?->id,
                'reviewed_at' => now(),
            ]);

            $previous = (string) ($vendor->onboarding_status ?: 'submitted');
            if (in_array($data['status'], ['rejected', 'resubmission_required'], true) && $vendor->status !== 'active') {
                $vendor->update([
                    'onboarding_status' => 'resubmission_required',
                    'status_reason' => trim((string) $data['reason']),
                ]);
            } elseif ($data['status'] === 'approved' && $vendor->onboarding_status === 'expired') {
                $stillExpired = $vendor->documents()->where('is_mandatory', true)->where('verification_status', 'expired')->exists();
                if (!$stillExpired) {
                    $vendor->update(['onboarding_status' => 'active', 'compliance_expired_at' => null]);
                }
            }

            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $request->user()?->id,
                'action' => $data['status'] === 'approved' ? 'document_approved' : 'document_rejected',
                'previous_status' => $previous,
                'new_status' => $vendor->fresh()->onboarding_status,
                'notes' => ($document->title . ': ' . ($data['reason'] ?? 'تمت الموافقة')),
                'metadata' => ['document_id' => $document->id, 'document_type' => $document->document_type],
            ]);

            $activityLogger->record($request, 'admin.vendor.document_reviewed', $vendor, 'مراجعة وثيقة التاجر: ' . $document->title, [
                'document_id' => $document->id,
                'status' => $data['status'],
            ]);

            if ($data['status'] !== 'approved') {
                $this->notifyVendor($vendor, 'مطلوب إعادة رفع وثيقة: ' . $document->title, (string) $data['reason']);
            }
        });

        return $this->show($vendor->fresh());
    }

    public function downloadDocument(Vendor $vendor, VendorDocument $document): StreamedResponse
    {
        abort_unless((int) $document->vendor_id === (int) $vendor->id, 404, 'الوثيقة غير موجودة.');
        abort_unless(Storage::disk($document->disk)->exists($document->file_path), 404, 'ملف الوثيقة غير متاح.');

        return Storage::disk($document->disk)->download(
            $document->file_path,
            $document->original_name,
            ['Content-Type' => $document->mime_type]
        );
    }

    public function reviewBankAccount(Request $request, Vendor $vendor, VendorBankAccount $bankAccount, ActivityLogger $activityLogger): JsonResponse
    {
        abort_unless((int) $bankAccount->vendor_id === (int) $vendor->id, 404, 'الحساب البنكي غير تابع لهذا التاجر.');

        $data = $request->validate([
            'status' => ['required', Rule::in(['verified', 'rejected'])],
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        if ($data['status'] === 'rejected' && trim((string) ($data['reason'] ?? '')) === '') {
            return response()->json(['success' => false, 'message' => 'سبب رفض الحساب البنكي مطلوب.'], 422);
        }

        DB::transaction(function () use ($request, $vendor, $bankAccount, $data, $activityLogger): void {
            $bankAccount->update([
                'verification_status' => $data['status'],
                'rejection_reason' => $data['status'] === 'verified' ? null : trim((string) $data['reason']),
                'verified_by' => $request->user()?->id,
                'verified_at' => $data['status'] === 'verified' ? now() : null,
            ]);

            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $request->user()?->id,
                'action' => $data['status'] === 'verified' ? 'bank_verified' : 'bank_rejected',
                'previous_status' => $vendor->onboarding_status,
                'new_status' => $vendor->onboarding_status,
                'notes' => $data['status'] === 'verified' ? 'تم توثيق الحساب البنكي واعتماده للتحويلات.' : (string) $data['reason'],
            ]);

            $activityLogger->record($request, 'admin.vendor.bank_reviewed', $vendor, 'مراجعة الحساب البنكي للتاجر.', [
                'bank_account_id' => $bankAccount->id,
                'status' => $data['status'],
            ]);

            $this->notifyVendor(
                $vendor,
                $data['status'] === 'verified' ? 'تم توثيق حسابك البنكي' : 'تم رفض الحساب البنكي المرفوع',
                $data['status'] === 'verified' ? 'أصبح بإمكانك الآن طلب سحب الأرباح إلى حسابك البنكي المعتمد.' : (string) $data['reason']
            );
        });

        return $this->show($vendor->fresh());
    }

    public function reviewQualification(Request $request, Vendor $vendor, VendorCategoryQualification $qualification, ActivityLogger $activityLogger): JsonResponse
    {
        abort_unless((int) $qualification->vendor_id === (int) $vendor->id, 404, 'طلب التأهيل غير موجود.');
        $data = $request->validate([
            'status' => ['required', Rule::in(['approved', 'rejected'])],
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        $qualification->update([
            'status' => $data['status'],
            'rejection_reason' => $data['status'] === 'approved' ? null : ($data['reason'] ?? 'غير مستوفٍ للمتطلبات الفنية'),
            'reviewed_by' => $request->user()?->id,
            'reviewed_at' => now(),
        ]);
        $activityLogger->record($request, 'admin.vendor.qualification_reviewed', $vendor, 'مراجعة تأهيل فئة للتاجر.');

        return $this->show($vendor->fresh());
    }

    public function approve(Request $request, Vendor $vendor, ActivityLogger $activityLogger): JsonResponse
    {
        if ($vendor->user === null) {
            return response()->json(['success' => false, 'message' => 'لا يوجد حساب مستخدم مرتبط بهذا التاجر.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $blockers = $this->requirements->approvalBlockers($vendor);
        if ($blockers !== []) {
            return response()->json([
                'success' => false,
                'code' => 'approval_requirements_incomplete',
                'message' => 'لا يمكن اعتماد التاجر قبل استكمال ومراجعة جميع متطلبات الاعتماد.',
                'data' => ['blockers' => $blockers],
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $previous = (string) ($vendor->onboarding_status ?: 'pending');
        DB::transaction(function () use ($vendor, $previous, $activityLogger, $request): void {
            $vendor->update([
                'status' => 'active',
                'onboarding_status' => 'active',
                'completion_percentage' => 100,
                'status_reason' => null,
                'additional_info_notes' => null,
                'approved_at' => now(),
                'suspended_at' => null,
            ]);
            $vendor->user->update(['status' => 'active', 'status_reason' => null, 'status_changed_at' => now()]);
            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $request->user()?->id,
                'action' => 'approved',
                'previous_status' => $previous,
                'new_status' => 'active',
                'notes' => 'تم اعتماد التاجر وتفعيل المتجر.',
            ]);
            $activityLogger->record($request, 'admin.vendor.approved', $vendor, 'تم اعتماد التاجر.');
            $this->notifyVendor($vendor, 'تم اعتماد حسابك', 'تم اعتماد متجرك وأصبح متاحًا للعمل على منصة AurexSafe.');
        });

        return response()->json([
            'success' => true,
            'message' => 'تم اعتماد التاجر.',
            'data' => (new AdminVendorResource($vendor->fresh()->load('user')->loadCount(['products', 'services'])))->resolve(),
        ]);
    }

    public function reject(Request $request, Vendor $vendor, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'min:3', 'max:1000']]);
        if ($vendor->user === null) {
            return response()->json(['success' => false, 'message' => 'لا يوجد حساب مستخدم مرتبط بهذا التاجر.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $previous = (string) ($vendor->onboarding_status ?: 'pending');
        DB::transaction(function () use ($vendor, $previous, $data, $activityLogger, $request): void {
            $vendor->update([
                'status' => 'rejected',
                'onboarding_status' => 'rejected',
                'status_reason' => $data['reason'],
                'approved_at' => null,
            ]);
            $vendor->user->update(['status' => 'rejected', 'status_reason' => $data['reason'], 'status_changed_at' => now()]);
            $vendor->user->tokens()->delete();
            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $request->user()?->id,
                'action' => 'rejected',
                'previous_status' => $previous,
                'new_status' => 'rejected',
                'notes' => $data['reason'],
            ]);
            $activityLogger->record($request, 'admin.vendor.rejected', $vendor, 'تم رفض التاجر.', ['reason' => $data['reason']]);
            $this->notifyVendor($vendor, 'تم رفض طلب التاجر', $data['reason']);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم رفض التاجر بسبب مسجل.',
            'data' => (new AdminVendorResource($vendor->fresh()->load('user')->loadCount(['products', 'services'])))->resolve(),
        ]);
    }

    public function suspend(Request $request, Vendor $vendor, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'min:3', 'max:1000']]);
        if ($vendor->user === null) {
            return response()->json(['success' => false, 'message' => 'لا يوجد حساب مستخدم مرتبط بهذا التاجر.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $previous = (string) ($vendor->onboarding_status ?: 'active');
        DB::transaction(function () use ($vendor, $previous, $data, $activityLogger, $request): void {
            $vendor->update([
                'status' => 'suspended',
                'onboarding_status' => 'suspended',
                'status_reason' => $data['reason'],
                'suspended_at' => now(),
            ]);
            $vendor->user->update(['status' => 'suspended', 'status_reason' => $data['reason'], 'status_changed_at' => now()]);
            $vendor->user->tokens()->delete();
            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $request->user()?->id,
                'action' => 'suspended',
                'previous_status' => $previous,
                'new_status' => 'suspended',
                'notes' => $data['reason'],
            ]);
            $activityLogger->record($request, 'admin.vendor.suspended', $vendor, 'تم إيقاف التاجر.', ['reason' => $data['reason']]);
            $this->notifyVendor($vendor, 'تم إيقاف المتجر', $data['reason']);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إيقاف التاجر.',
            'data' => (new AdminVendorResource($vendor->fresh()->load('user')->loadCount(['products', 'services'])))->resolve(),
        ]);
    }

    public function reactivate(Request $request, Vendor $vendor, ActivityLogger $activityLogger): JsonResponse
    {
        if ($vendor->user === null) {
            return response()->json(['success' => false, 'message' => 'لا يوجد حساب مستخدم مرتبط بهذا التاجر.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $previous = (string) ($vendor->onboarding_status ?: 'suspended');
        DB::transaction(function () use ($vendor, $previous, $activityLogger, $request): void {
            $vendor->update([
                'status' => 'active',
                'onboarding_status' => 'active',
                'status_reason' => null,
                'suspended_at' => null,
            ]);
            $vendor->user->update(['status' => 'active', 'status_reason' => null, 'status_changed_at' => now()]);
            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $request->user()?->id,
                'action' => 'reactivated',
                'previous_status' => $previous,
                'new_status' => 'active',
                'notes' => 'تمت إعادة تفعيل التاجر.',
            ]);
            $activityLogger->record($request, 'admin.vendor.reactivated', $vendor, 'تمت إعادة تفعيل التاجر.');
            $this->notifyVendor($vendor, 'تمت إعادة تفعيل المتجر', 'تمت إعادة تفعيل حساب متجرك.');
        });

        return response()->json([
            'success' => true,
            'message' => 'تمت إعادة تفعيل التاجر.',
            'data' => (new AdminVendorResource($vendor->fresh()->load('user')->loadCount(['products', 'services'])))->resolve(),
        ]);
    }

    private function notifyVendor(Vendor $vendor, string $title, string $body): void
    {
        DB::table('vendor_notifications')->insert([
            'vendor_id' => $vendor->id,
            'title' => $title,
            'body' => $body,
            'type' => 'account',
            'read_at' => null,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function stats(): array
    {
        return [
            'total' => Vendor::query()->count(),
            'pending' => Vendor::query()->where(static fn ($query) => $query->where('status', 'pending')->orWhereHas('user', static fn ($user) => $user->where('status', 'pending')))->count(),
            'submitted' => Vendor::query()->whereIn('onboarding_status', ['submitted', 'under_review'])->count(),
            'active' => Vendor::query()->where('status', 'active')->whereHas('user', static fn ($user) => $user->where('status', 'active'))->count(),
            'rejected' => Vendor::query()->where('status', 'rejected')->count(),
            'suspended' => Vendor::query()->where(static fn ($query) => $query->where('status', 'suspended')->orWhereHas('user', static fn ($user) => $user->where('status', 'suspended')))->count(),
        ];
    }

    private function meta($paginator): array
    {
        return [
            'current_page' => $paginator->currentPage(),
            'last_page' => $paginator->lastPage(),
            'per_page' => $paginator->perPage(),
            'total' => $paginator->total(),
        ];
    }
}
