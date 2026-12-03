<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\Complaint;
use App\Models\Favorite;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;

class AccountController extends Controller
{
    public function profile(Request $request): JsonResponse
    {
        $user = $request->user();
        $settings = $user->settings()->firstOrCreate([], self::defaultSettings());
        return response()->json(['success' => true, 'data' => $this->profilePayload($user, $settings)]);
    }

    /**
     * Only the display name (and profile image, via its own endpoint) can be
     * changed directly. Email and phone identify the account and must go
     * through `POST customer/contact-verification` + `/confirm`, otherwise a
     * stolen session could silently take over the account.
     */
    public function updateProfile(Request $request): JsonResponse
    {
        $user = $request->user();
        $payload = $request->validate([
            'name' => ['sometimes', 'required', 'string', 'min:2', 'max:120'],
            'email' => ['sometimes', 'nullable', 'email', 'max:180'],
            'phone' => ['sometimes', 'nullable', 'string', 'max:40'],
        ]);

        $requestedEmail = isset($payload['email']) ? mb_strtolower(trim((string) $payload['email'])) : null;
        $requestedPhone = isset($payload['phone']) ? trim((string) $payload['phone']) : null;

        if ($requestedEmail !== null && $requestedEmail !== '' && $requestedEmail !== mb_strtolower((string) $user->email)) {
            return $this->verificationRequired('email');
        }

        if ($requestedPhone !== null && $requestedPhone !== '' && $requestedPhone !== (string) $user->phone) {
            return $this->verificationRequired('phone');
        }

        if (isset($payload['name'])) {
            $user->forceFill(['name' => $payload['name']])->save();
        }

        return response()->json(['success' => true, 'message' => 'تم تحديث بيانات الحساب.', 'data' => $this->profilePayload($user->fresh(), $user->settings()->firstOrCreate([], self::defaultSettings()))]);
    }

    private function verificationRequired(string $channel): JsonResponse
    {
        return response()->json([
            'success' => false,
            'code' => 'verification_required',
            'channel' => $channel,
            'message' => $channel === 'email'
                ? 'لتغيير البريد الإلكتروني يجب تأكيد ملكيته برمز تحقق.'
                : 'لتغيير رقم الهاتف يجب تأكيد ملكيته برمز تحقق.',
            'errors' => [
                $channel => [
                    $channel === 'email'
                        ? 'لتغيير البريد الإلكتروني يجب تأكيد ملكيته برمز تحقق.'
                        : 'لتغيير رقم الهاتف يجب تأكيد ملكيته برمز تحقق.',
                ],
            ],
        ], Response::HTTP_UNPROCESSABLE_ENTITY);
    }

    public function uploadProfileImage(Request $request): JsonResponse
    {
        $request->validate(['file' => ['required', 'image', 'max:5120', 'mimes:jpg,jpeg,png,webp']]);
        $user = $request->user();
        $path = $request->file('file')->store('aurexsafe-profiles', 'public');
        $user->forceFill(['profile_image' => Storage::disk('public')->url($path)])->save();
        return response()->json(['success' => true, 'message' => 'Profile image updated successfully.', 'data' => ['profile_image' => $user->profile_image, 'user' => new UserResource($user->fresh())]]);
    }

    public function settings(Request $request): JsonResponse
    {
        $settings = $request->user()->settings()->firstOrCreate([], self::defaultSettings());
        return response()->json(['success' => true, 'data' => $this->settingsPayload($settings)]);
    }

    public function updateSettings(Request $request): JsonResponse
    {
        $payload = $request->validate([
            'language' => ['sometimes', Rule::in(['ar', 'en'])],
            'theme' => ['sometimes', Rule::in(['light', 'dark', 'system'])],
            'font_size' => ['sometimes', Rule::in(['small', 'default', 'large', 'xlarge'])],
            'notification_orders' => ['sometimes', 'boolean'],
            'notification_services' => ['sometimes', 'boolean'],
            'notification_offers' => ['sometimes', 'boolean'],
            'notification_chat' => ['sometimes', 'boolean'],
            'notification_marketing' => ['sometimes', 'boolean'],
            'notifications_enabled' => ['sometimes', 'boolean'],
        ]);
        $settings = $request->user()->settings()->firstOrCreate([], self::defaultSettings());
        $settings->fill($payload)->save();
        return response()->json(['success' => true, 'message' => 'Settings updated successfully.', 'data' => $this->settingsPayload($settings->fresh())]);
    }

    public function changePassword(Request $request): JsonResponse
    {
        $payload = $request->validate(['current_password' => ['required', 'string'], 'new_password' => ['required', 'string', 'min:8', 'confirmed']]);
        $user = $request->user();
        if (!Hash::check($payload['current_password'], $user->password)) return response()->json(['success' => false, 'message' => 'Current password is incorrect.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        $user->forceFill(['password' => $payload['new_password']])->save();

        // Keep the session that performed the change (the user is not thrown
        // out mid-flow) while every other device is signed out.
        $currentId = $user->currentAccessToken()?->getKey();
        $revoked = $user->tokens()
            ->when($currentId !== null, static fn ($query) => $query->where('id', '!=', $currentId))
            ->delete();

        DB::table('customer_devices')
            ->where('customer_id', $user->id)
            ->whereNull('revoked_at')
            ->update(['revoked_at' => now(), 'updated_at' => now()]);

        return response()->json([
            'success' => true,
            'message' => 'تم تغيير كلمة المرور وإنهاء الجلسات الأخرى.',
            'data' => ['revoked_sessions' => $revoked],
        ]);
    }

    public function logoutAll(Request $request): JsonResponse
    {
        $user = $request->user();

        DB::transaction(function () use ($user): void {
            $user->tokens()->delete();
            // Stop push delivery to every device of this account: the tokens no
            // longer belong to an authenticated session.
            DB::table('customer_devices')
                ->where('customer_id', $user->id)
                ->whereNull('revoked_at')
                ->update(['revoked_at' => now(), 'updated_at' => now()]);
        });

        return response()->json(['success' => true, 'message' => 'تم تسجيل الخروج من جميع الأجهزة.']);
    }

    /**
     * Session/device management.
     *
     * Only metadata derived from `personal_access_tokens` is exposed — never
     * the raw bearer token. The current session is flagged so the UI can keep
     * it while revoking the rest.
     */
    public function sessions(Request $request): JsonResponse
    {
        $user = $request->user();
        $currentId = $user->currentAccessToken()?->getKey();

        $sessions = $user->tokens()
            ->orderByDesc('last_used_at')
            ->orderByDesc('id')
            ->get()
            ->map(static fn ($token): array => [
                'id' => $token->id,
                'device_name' => $token->name,
                'platform' => $token->platform,
                'device_identifier' => $token->device_identifier,
                'is_current' => $currentId !== null && (int) $token->id === (int) $currentId,
                'created_at' => $token->created_at?->toIso8601String(),
                'last_used_at' => $token->last_used_at?->toIso8601String(),
            ])
            ->values()
            ->all();

        return response()->json(['success' => true, 'data' => $sessions, 'meta' => ['count' => count($sessions), 'current_session_id' => $currentId]]);
    }

    public function destroySession(Request $request, int $session): JsonResponse
    {
        $user = $request->user();
        $currentId = (int) ($user->currentAccessToken()?->getKey() ?? 0);

        if ($currentId === $session) {
            return response()->json([
                'success' => false,
                'message' => 'لاستخدام الخروج من هذا الجهاز، استخدم زر تسجيل الخروج.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $deleted = $user->tokens()->whereKey($session)->delete();

        return response()->json([
            'success' => true,
            'message' => $deleted > 0 ? 'تم إنهاء الجلسة.' : 'الجلسة غير موجودة أو منتهية بالفعل.',
            'data' => ['revoked' => $deleted],
        ]);
    }

    public function logoutOtherSessions(Request $request): JsonResponse
    {
        $user = $request->user();
        $currentId = $user->currentAccessToken()?->getKey();

        $revoked = $user->tokens()
            ->when($currentId !== null, static fn ($query) => $query->where('id', '!=', $currentId))
            ->delete();

        return response()->json([
            'success' => true,
            'message' => 'تم تسجيل الخروج من جميع الأجهزة الأخرى وبقيت جلستك الحالية نشطة.',
            'data' => ['revoked' => $revoked],
        ]);
    }

    public function deleteAccount(Request $request): JsonResponse
    {
        $payload = $request->validate(['password' => ['required', 'string']]);
        $user = $request->user();
        if (!Hash::check($payload['password'], $user->password)) return response()->json(['success' => false, 'message' => 'Password is incorrect.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        DB::transaction(function () use ($user): void {
            $user->tokens()->delete();
            $user->delete();
        });
        return response()->json(['success' => true, 'message' => 'Account deleted successfully.', 'next_route' => 'login']);
    }

    private function profilePayload(User $user, $settings): array
    {
        return [
            'user' => new UserResource($user),
            'stats' => [
                'product_orders' => DB::table('orders')->where('customer_id', $user->id)->count(),
                'service_requests' => DB::table('service_requests')->where('customer_id', $user->id)->count(),
                'complaints' => Complaint::query()->where('customer_id', $user->id)->count(),
                'favorites' => Favorite::query()->where('customer_id', $user->id)->count(),
                'unread_notifications' => DB::table('customer_notifications')->where('customer_id', $user->id)->whereNull('read_at')->count(),
            ],
            'settings' => $this->settingsPayload($settings),
        ];
    }

    private function settingsPayload($settings): array
    {
        return [
            'id' => $settings->id,
            'language' => $settings->language,
            'theme' => $settings->theme,
            'notification_orders' => (bool) $settings->notification_orders,
            'notification_services' => (bool) $settings->notification_services,
            'notification_offers' => (bool) $settings->notification_offers,
            'notification_chat' => (bool) $settings->notification_chat,
            'notification_marketing' => (bool) $settings->notification_marketing,
            'notifications_enabled' => (bool) $settings->notifications_enabled,
            'font_size' => $settings->font_size ?? 'default',
        ];
    }

    private static function defaultSettings(): array
    {
        return ['language' => 'ar', 'theme' => 'light', 'font_size' => 'default', 'notification_orders' => true, 'notification_services' => true, 'notification_offers' => true, 'notification_chat' => false, 'notification_marketing' => false, 'notifications_enabled' => true];
    }
}
