<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Http\Requests\VendorForgotPasswordRequest;
use App\Http\Requests\VendorLoginRequest;
use App\Http\Requests\VendorRegisterRequest;
use App\Http\Requests\VendorResetPasswordRequest;
use App\Http\Requests\VendorVerifyResetCodeRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Models\VendorOnboardingReview;
use App\Models\VendorPasswordResetCode;
use App\Notifications\VendorPasswordResetCodeNotification;
use App\Services\VendorEligibilityService;
use App\Services\VendorOnboardingRequirementsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

class AuthController extends Controller
{
    public function __construct(
        private readonly VendorOnboardingRequirementsService $requirements,
        private readonly VendorEligibilityService $eligibility
    ) {
    }

    public function register(VendorRegisterRequest $request): JsonResponse
    {
        $data = $request->validated();
        $email = strtolower($data['email']);

        [$user, $onboardingToken] = DB::transaction(function () use ($data, $email): array {
            $user = User::create([
                'name' => $data['owner_name'],
                'email' => $email,
                'phone' => $data['phone'],
                'password' => $data['password'],
                'role' => 'vendor',
                'status' => 'pending',
                'address_city' => $data['city'] ?? null,
                'address_details' => $data['address'] ?? null,
            ]);

            $storeName = trim((string) ($data['store_name'] ?? ''));
            if ($storeName === '') {
                $storeName = 'متجر ' . $data['owner_name'];
            }

            $vendor = $user->vendor()->create([
                'store_name' => $storeName,
                'trade_name_ar' => $data['store_name'] ?? null,
                'store_description' => $data['store_description'] ?? null,
                'business_type' => $data['business_type'] ?? 'company',
                'city' => $data['city'] ?? null,
                'street_address' => $data['address'] ?? null,
                'support_email' => $email,
                'support_phone' => $data['phone'],
                'offers_products' => array_key_exists('offers_products', $data) ? (bool) $data['offers_products'] : true,
                'offers_services' => array_key_exists('offers_services', $data) ? (bool) $data['offers_services'] : false,
                'status' => 'pending',
                'onboarding_status' => 'email_pending',
                'onboarding_step' => 2,
                'completion_percentage' => 10,
                'terms_accepted_at' => now(),
            ]);

            VendorOnboardingReview::create([
                'vendor_id' => $vendor->id,
                'reviewer_id' => $user->id,
                'action' => 'registered',
                'previous_status' => null,
                'new_status' => 'email_pending',
                'notes' => 'تم إنشاء حساب التاجر المبدئي وبدء رحلة التوثيق.',
            ]);

            $token = $user->createToken('aurexsafe-vendor-onboarding', ['vendor:onboarding'])->plainTextToken;

            return [$user->load('vendor'), $token];
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إنشاء حساب التاجر المبدئي. يرجى استكمال خطوات التوثيق والاعتماد.',
            'requires_approval' => true,
            'onboarding_token' => $onboardingToken,
            'data' => [
                'user' => new UserResource($user),
                'vendor' => $this->vendorPayload($user),
                'onboarding_token' => $onboardingToken,
            ],
        ], Response::HTTP_CREATED);
    }

    public function login(VendorLoginRequest $request): JsonResponse
    {
        $user = User::query()
            ->with('vendor')
            ->where('email', strtolower($request->string('email')->toString()))
            ->where('role', 'vendor')
            ->first();

        if ($user === null || !Hash::check($request->string('password')->toString(), $user->password)) {
            return response()->json([
                'success' => false,
                'message' => 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
            ], Response::HTTP_UNAUTHORIZED);
        }

        if (!$user->isActive() || $user->vendor === null || $user->vendor->status !== 'active') {
            $onboardingToken = null;
            if ($user->vendor !== null && $user->status !== 'suspended' && $user->vendor->status !== 'suspended') {
                $onboardingToken = $user->createToken('aurexsafe-vendor-onboarding', ['vendor:onboarding'])->plainTextToken;
            }

            return response()->json([
                'success' => false,
                'message' => 'حساب التاجر غير متاح للدخول التشغيلي الكامل حاليًا. يمكنك متابعة حالة التوثيق والاعتماد.',
                'account_status' => $user->vendor?->status ?? $user->status,
                'onboarding_status' => $user->vendor?->onboarding_status ?? 'draft',
                'status_reason' => $user->vendor?->status_reason ?? $user->status_reason,
                'onboarding_token' => $onboardingToken,
                'data' => [
                    'user' => new UserResource($user),
                    'vendor' => $this->vendorPayload($user),
                    'onboarding_token' => $onboardingToken,
                ],
            ], Response::HTTP_FORBIDDEN);
        }

        $user->tokens()->delete();
        $user->forceFill(['last_login_at' => now()])->save();
        $token = $user->createToken('aurexsafe-vendor', ['*'])->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'تم تسجيل الدخول بنجاح.',
            'token' => $token,
            'access_token' => $token,
            'token_type' => 'Bearer',
            'user' => new UserResource($user),
            'vendor' => $this->vendorPayload($user),
            'eligibility' => $this->eligibility->summary($user->vendor),
        ]);
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user()->load('vendor');

        return response()->json([
            'success' => true,
            'user' => new UserResource($user),
            'vendor' => $this->vendorPayload($user),
            'eligibility' => $user->vendor ? $this->eligibility->summary($user->vendor) : null,
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()?->currentAccessToken()?->delete();

        return response()->json([
            'success' => true,
            'message' => 'تم تسجيل الخروج بنجاح.',
        ]);
    }

    public function forgotPassword(VendorForgotPasswordRequest $request): JsonResponse
    {
        $email = strtolower($request->string('email')->toString());
        $user = User::query()->where('email', $email)->where('role', 'vendor')->whereHas('vendor')->first();
        $response = ['success' => true, 'message' => 'إذا كان الحساب موجودًا، فسيتم إرسال رمز التحقق إلى البريد الإلكتروني.'];
        if ($user === null) {
            return response()->json($response);
        }
        VendorPasswordResetCode::query()->where('user_id', $user->id)->whereNull('used_at')->update(['used_at' => now()]);
        $code = (string) random_int(100000, 999999);
        VendorPasswordResetCode::create([
            'user_id' => $user->id,
            'email' => $email,
            'code_hash' => Hash::make($code),
            'expires_at' => now()->addMinutes(10),
        ]);
        try {
            Notification::route('mail', $email)->notify(new VendorPasswordResetCodeNotification($code));
        } catch (\Throwable $exception) {
            report($exception);
        }
        if (app()->environment('testing')) {
            $response['debug_code'] = $code;
        }
        return response()->json($response);
    }

    public function verifyResetCode(VendorVerifyResetCodeRequest $request): JsonResponse
    {
        $reset = $this->validReset($request->string('email')->lower()->toString(), $request->string('code')->toString());
        if ($reset === null) {
            return response()->json(['success' => false, 'message' => 'رمز التحقق غير صحيح أو منتهي الصلاحية.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }
        $reset->forceFill(['verified_at' => now()])->save();
        return response()->json(['success' => true, 'message' => 'تم التحقق من الرمز. يمكنك تعيين كلمة مرور جديدة.']);
    }

    public function resetPassword(VendorResetPasswordRequest $request): JsonResponse
    {
        $email = $request->string('email')->lower()->toString();
        $reset = $this->validReset($email, $request->string('code')->toString());
        if ($reset === null || $reset->verified_at === null) {
            return response()->json(['success' => false, 'message' => 'رمز التحقق غير صحيح أو لم يتم التحقق منه.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }
        DB::transaction(function () use ($reset, $request): void {
            $user = $reset->user;
            $user->forceFill([
                'password' => $request->string('new_password')->toString(),
                'remember_token' => Str::random(60),
            ])->save();
            $reset->forceFill(['used_at' => now()])->save();
            $user->tokens()->delete();
        });
        return response()->json(['success' => true, 'message' => 'تم تغيير كلمة المرور بنجاح.', 'next_route' => 'vendor_login']);
    }

    private function validReset(string $email, string $code): ?VendorPasswordResetCode
    {
        $reset = VendorPasswordResetCode::query()->with('user')->where('email', $email)->whereNull('used_at')->latest('id')->first();
        if ($reset === null || $reset->isExpired() || $reset->attempts >= 5 || $reset->user?->role !== 'vendor') {
            return null;
        }
        if (!Hash::check($code, $reset->code_hash)) {
            $reset->increment('attempts');
            return null;
        }
        return $reset;
    }

    private function vendorPayload(User $user): array
    {
        $vendor = $user->vendor;
        $onboardingStatus = $vendor?->onboarding_status ?: ($vendor?->status === 'active' ? 'active' : 'draft');

        return [
            'id' => $vendor?->id,
            'store_name' => $vendor?->store_name,
            'store_description' => $vendor?->store_description,
            'business_type' => $vendor?->business_type,
            'offers_products' => (bool) ($vendor?->offers_products ?? true),
            'offers_services' => (bool) ($vendor?->offers_services ?? false),
            'status' => $vendor?->status ?? $user->status,
            'onboarding_status' => $onboardingStatus,
            'onboarding_status_label_ar' => $this->requirements->statusLabel((string) $onboardingStatus),
            'onboarding_step' => (int) ($vendor?->onboarding_step ?? 1),
            'completion_percentage' => (int) ($vendor?->completion_percentage ?? ($vendor?->status === 'active' ? 100 : 0)),
            'status_reason' => $vendor?->status_reason ?? $user->status_reason,
            'additional_info_notes' => $vendor?->additional_info_notes,
            'logo_url' => $vendor?->logo_url,
            'banner_url' => $vendor?->banner_url,
            'approved_at' => $vendor?->approved_at?->toIso8601String(),
        ];
    }
}
