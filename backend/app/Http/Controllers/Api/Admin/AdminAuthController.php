<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Symfony\Component\HttpFoundation\Response;

class AdminAuthController extends Controller
{
    public function login(Request $request, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate(['email' => ['required', 'email'], 'password' => ['required', 'string']]);
        $user = User::query()->where('email', strtolower($data['email']))->where('role', 'admin')->first();

        if ($user === null || !Hash::check($data['password'], $user->password)) {
            return response()->json(['success' => false, 'message' => 'بيانات دخول الأدمن غير صحيحة.', 'errors' => ['email' => ['بيانات الدخول غير صحيحة.']]], Response::HTTP_UNAUTHORIZED);
        }

        if (!$user->isActive()) {
            return response()->json(['success' => false, 'message' => 'حساب الأدمن غير نشط.', 'account_status' => $user->status], Response::HTTP_FORBIDDEN);
        }

        $user->tokens()->delete();
        $user->forceFill(['last_login_at' => now()])->save();
        $token = $user->createToken('aurexsafe-admin')->plainTextToken;
        $activityLogger->record($request->setUserResolver(static fn (): User => $user), 'admin.login', $user, 'تم تسجيل دخول الأدمن.');

        return response()->json(['success' => true, 'message' => 'تم تسجيل الدخول بنجاح.', 'token' => $token, 'access_token' => $token, 'token_type' => 'Bearer', 'user' => new UserResource($user->fresh()), 'roles' => $user->adminRoleNames(), 'permissions' => $user->adminRoles()->with('permissions')->get()->flatMap(fn ($role) => $role->permissions->pluck('slug'))->unique()->values()->all()]);
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user();
        return response()->json(['success' => true, 'user' => new UserResource($user), 'roles' => $user->adminRoleNames(), 'permissions' => $user->adminRoles()->with('permissions')->get()->flatMap(fn ($role) => $role->permissions->pluck('slug'))->unique()->values()->all()]);
    }

    public function logout(Request $request, ActivityLogger $activityLogger): JsonResponse
    {
        $activityLogger->record($request, 'admin.logout', $request->user(), 'تم تسجيل خروج الأدمن.');
        $request->user()?->currentAccessToken()?->delete();
        return response()->json(['success' => true, 'message' => 'تم تسجيل الخروج بنجاح.']);
    }

    public function updateProfile(Request $request, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate(['name' => ['sometimes', 'string', 'max:120'], 'email' => ['sometimes', 'email', 'unique:users,email,' . $request->user()->id], 'phone' => ['nullable', 'string', 'max:30'], 'profile_image' => ['nullable', 'string', 'max:500']]);
        $user = $request->user();
        $user->update($data);
        $activityLogger->record($request, 'admin.profile.updated', $user, 'تم تحديث ملف الأدمن.');
        return response()->json(['success' => true, 'message' => 'تم تحديث الملف الشخصي.', 'user' => new UserResource($user->fresh())]);
    }

    public function changePassword(Request $request, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate(['current_password' => ['required', 'string'], 'new_password' => ['required', 'string', 'min:8', 'confirmed']]);
        $user = $request->user();
        if (!Hash::check($data['current_password'], $user->password)) return response()->json(['success' => false, 'message' => 'كلمة المرور الحالية غير صحيحة.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        $user->update(['password' => $data['new_password']]);
        $user->tokens()->delete();
        $activityLogger->record($request, 'admin.password.changed', $user, 'تم تغيير كلمة مرور الأدمن.');
        return response()->json(['success' => true, 'message' => 'تم تغيير كلمة المرور.']);
    }
}
