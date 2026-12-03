<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Requests\Delivery\DeliveryLoginRequest;
use App\Http\Requests\Delivery\DeliveryRegisterRequest;
use App\Http\Resources\UserResource;
use App\Models\DeliveryDriver;
use App\Models\DeliveryPasswordResetCode;
use App\Models\User;
use App\Notifications\DeliveryPasswordResetCodeNotification;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

class DeliveryAuthController extends Controller
{
    public function register(DeliveryRegisterRequest $request): JsonResponse
    {
        $data = $request->validated();

        $user = DB::transaction(function () use ($data): User {
            $user = User::create([
                'name' => $data['name'],
                'email' => $data['email'],
                'phone' => $data['phone'],
                'password' => $data['password'],
                'role' => 'delivery',
                'status' => 'pending',
            ]);

            $applicationNumber = 'DRV-' . now()->format('Ymd') . '-' . strtoupper(Str::random(5));

            DeliveryDriver::create([
                'user_id' => $user->id,
                'application_number' => $applicationNumber,
                'city' => $data['city'] ?? null,
                'area' => $data['area'] ?? null,
                'vehicle_type' => $data['vehicle_type'] ?? null,
                'vehicle_number' => $data['vehicle_number'] ?? null,
                'identity_data' => [
                    'country' => $data['country'] ?? null,
                    'governorate' => $data['governorate'] ?? null,
                    'address_details' => $data['address_details'] ?? null,
                    'vehicle_make' => $data['vehicle_make'] ?? null,
                    'vehicle_model' => $data['vehicle_model'] ?? null,
                    'vehicle_year' => $data['vehicle_year'] ?? null,
                    'vehicle_color' => $data['vehicle_color'] ?? null,
                    'fuel_type' => $data['fuel_type'] ?? null,
                    'driver_license_number' => $data['driver_license_number'] ?? null,
                    'driver_license_expires_at' => $data['driver_license_expires_at'] ?? null,
                    'insurance_expires_at' => $data['insurance_expires_at'] ?? null,
                    'accepted_terms_at' => now()->toIso8601String(),
                    'accepted_privacy_at' => now()->toIso8601String(),
                    'accepted_field_policy_at' => now()->toIso8601String(),
                ],
                'status' => 'pending',
                'is_available' => false,
            ]);

            return $user->load('deliveryDriver');
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إنشاء طلب التسجيل، وينتظر اعتماد الإدارة.',
            'requires_approval' => true,
            // Keep the nested payload and expose the fields consumed by the
            // upgraded Delivery client and lifecycle contract.
            'account_status' => $user->deliveryDriver?->status ?? 'pending',
            'application_number' => $user->deliveryDriver?->application_number,
            'submitted_at' => $user->deliveryDriver?->created_at?->toIso8601String(),
            'missing_documents' => ['national_id', 'driver_license', 'vehicle_registration', 'vehicle_insurance'],
            'application' => [
                'application_number' => $user->deliveryDriver?->application_number,
                'status' => $user->deliveryDriver?->status ?? 'pending',
                'submitted_at' => $user->deliveryDriver?->created_at?->toIso8601String(),
            ],
            'user' => new UserResource($user),
            'driver' => $user->deliveryDriver,
        ], Response::HTTP_CREATED);
    }

    public function login(DeliveryLoginRequest $request): JsonResponse
    {
        $data = $request->validated();
        $identifier = (string) $data['identifier'];

        $user = User::query()
            ->where('role', 'delivery')
            ->where(function ($query) use ($identifier): void {
                $query->where('email', strtolower($identifier))
                    ->orWhere('phone', $identifier);
            })
            ->with(['deliveryDriver.documents'])
            ->first();

        if ($user === null || !Hash::check($data['password'], $user->password)) {
            return response()->json([
                'success' => false,
                'message' => 'بيانات دخول المندوب غير صحيحة.',
            ], Response::HTTP_UNAUTHORIZED);
        }

        if (!$user->isActive() || $user->deliveryDriver === null || $user->deliveryDriver->status !== 'active') {
            $driver = $user->deliveryDriver;
            $driverStatus = $driver?->status ?? $user->status;
            $uploadedTypes = $driver !== null
                ? $driver->documents->pluck('document_type')->all()
                : [];
            $requiredTypes = ['national_id', 'driver_license', 'vehicle_registration', 'vehicle_insurance'];
            $missingDocs = array_values(array_diff($requiredTypes, $uploadedTypes));

            return response()->json([
                'success' => false,
                'message' => match ($driverStatus) {
                    'pending' => 'طلبك قيد مراجعة الإدارة.',
                    'documents_required' => 'يرجى استكمال الوثائق المطلوبة لاعتماد حسابك.',
                    'rejected' => 'تم رفض طلب انضمامك. يرجى مراجعة سبب الرفض أو التواصل مع الدعم.',
                    'suspended' => 'حسابك موقوف حاليًا. تواصل مع الدعم لمعرفة السبب.',
                    default => 'حساب المندوب غير نشط.',
                },
                'account_status' => $driverStatus,
                'application_number' => $driver?->application_number ?? ('DRV-' . ($driver?->id ?? $user->id)),
                'submitted_at' => $driver?->created_at?->toIso8601String(),
                'status_reason' => $user->status_reason,
                'missing_documents' => $missingDocs,
                'can_appeal' => in_array($driverStatus, ['rejected', 'suspended', 'documents_required'], true),
            ], Response::HTTP_FORBIDDEN);
        }

        $user->tokens()->delete();
        $user->forceFill(['last_login_at' => now()])->save();
        $token = $user->createToken('aurexsafe-delivery')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'تم تسجيل الدخول بنجاح.',
            'token' => $token,
            'access_token' => $token,
            'token_type' => 'Bearer',
            'user' => new UserResource($user),
            'driver' => $user->deliveryDriver,
        ]);
    }

    public function forgotPassword(Request $request): JsonResponse
    {
        $request->validate(['email' => ['required', 'email']]);
        $email = strtolower(trim($request->string('email')->toString()));

        $user = User::query()
            ->where('email', $email)
            ->where('role', 'delivery')
            ->whereHas('deliveryDriver')
            ->first();

        $response = ['success' => true, 'message' => 'إذا كان الحساب موجودًا فسيتم إرسال رمز التحقق إلى بريدك الإلكتروني.'];

        if ($user === null) {
            return response()->json($response);
        }

        DeliveryPasswordResetCode::query()
            ->where('user_id', $user->id)
            ->whereNull('used_at')
            ->update(['used_at' => now()]);

        $code = (string) random_int(100000, 999999);
        DeliveryPasswordResetCode::create([
            'user_id' => $user->id,
            'email' => $email,
            'code_hash' => Hash::make($code),
            'expires_at' => now()->addMinutes(15),
        ]);

        try {
            Notification::route('mail', $email)->notify(new DeliveryPasswordResetCodeNotification($code));
        } catch (\Throwable $exception) {
            report($exception);
        }

        if (app()->environment('testing')) {
            $response['debug_code'] = $code;
        }

        return response()->json($response);
    }

    public function verifyResetCode(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'code' => ['required', 'digits:6'],
        ]);

        $reset = $this->validReset(strtolower($data['email']), $data['code']);
        if ($reset === null) {
            return response()->json([
                'success' => false,
                'message' => 'رمز التحقق غير صحيح أو منتهي الصلاحية.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $reset->forceFill(['verified_at' => now()])->save();

        return response()->json([
            'success' => true,
            'message' => 'تم التحقق من الرمز. يمكنك تعيين كلمة مرور جديدة.',
        ]);
    }

    public function resetPassword(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'code' => ['required', 'digits:6'],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
        ]);

        $email = strtolower($data['email']);
        $reset = $this->validReset($email, $data['code']);

        if ($reset === null || $reset->verified_at === null) {
            return response()->json([
                'success' => false,
                'message' => 'يجب التحقق من الرمز قبل تعيين كلمة المرور.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        DB::transaction(function () use ($reset, $data): void {
            $user = $reset->user;
            $user->forceFill([
                'password' => $data['password'],
                'remember_token' => Str::random(60),
            ])->save();
            $reset->forceFill(['used_at' => now()])->save();
            $user->tokens()->delete();
        });

        return response()->json([
            'success' => true,
            'message' => 'تم تغيير كلمة المرور بنجاح. سجّل الدخول من جديد.',
        ]);
    }

    private function validReset(string $email, string $code): ?DeliveryPasswordResetCode
    {
        $reset = DeliveryPasswordResetCode::query()
            ->where('email', $email)
            ->whereNull('used_at')
            ->latest('id')
            ->first();

        if ($reset === null || $reset->expires_at->isPast() || $reset->attempts >= 5) {
            return null;
        }

        if (!Hash::check($code, $reset->code_hash)) {
            $reset->increment('attempts');
            return null;
        }

        return $reset;
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user()->load('deliveryDriver');

        return response()->json([
            'success' => true,
            'user' => new UserResource($user),
            'driver' => $user->deliveryDriver,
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
}
