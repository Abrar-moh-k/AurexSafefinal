<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\CustomerRegisterRequest;
use App\Http\Requests\ForgotPasswordRequest;
use App\Http\Requests\LoginRequest;
use App\Http\Requests\RegisterRequest;
use App\Http\Requests\ResetPasswordRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

class AuthController extends Controller
{
    public function register(RegisterRequest $request): JsonResponse
    {
        // The public endpoint can only create customer accounts. Vendor onboarding
        // is handled by the dedicated vendor endpoint and approval workflow.
        $role = 'customer';
        $status = 'active';

        $user = User::create([
            'name' => $request->string('name')->toString(),
            'email' => $request->string('email')->lower()->toString(),
            'phone' => $request->input('phone'),
            'password' => $request->string('password')->toString(),
            'role' => $role,
            'status' => $status,
        ]);

        if ($status !== 'active') {
            return response()->json([
                'success' => true,
                'message' => 'Vendor account is awaiting admin approval.',
                'requires_approval' => true,
                'user' => new UserResource($user),
            ], Response::HTTP_CREATED);
        }

        $token = $user->createToken('aurexsafe-mobile')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Account created successfully.',
            'requires_approval' => false,
            'token' => $token,
            'access_token' => $token,
            'user' => new UserResource($user),
        ], Response::HTTP_CREATED);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $user = User::query()
            ->where('email', $request->string('email')->lower()->toString())
            ->first();

        if ($user === null || !Hash::check($request->string('password')->toString(), $user->password)) {
            return response()->json([
                'success' => false,
                'message' => 'The provided credentials are incorrect.',
                'errors' => ['email' => ['The provided credentials are incorrect.']],
            ], Response::HTTP_UNAUTHORIZED);
        }

        if (!$user->isActive()) {
            return response()->json([
                'success' => false,
                'message' => 'This account is not active yet.',
                'account_status' => $user->status,
            ], Response::HTTP_FORBIDDEN);
        }

        $user->tokens()->delete();
        $token = $user->createToken('aurexsafe-mobile')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Login successful.',
            'token' => $token,
            'access_token' => $token,
            'user' => new UserResource($user),
        ]);
    }

    public function customerRegister(CustomerRegisterRequest $request): JsonResponse
    {
        $user = User::create([
            'name' => $request->string('name')->toString(),
            'email' => $request->string('email')->lower()->toString(),
            'phone' => $request->string('phone')->toString(),
            'password' => $request->string('password')->toString(),
            'role' => 'customer',
            'status' => 'active',
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Registration successful.',
            'requires_login' => true,
            'user' => new UserResource($user),
        ], Response::HTTP_CREATED);
    }

    public function customerForgotPassword(ForgotPasswordRequest $request): JsonResponse
    {
        $email = $request->string('email')->lower()->toString();
        $customer = User::query()
            ->where('email', $email)
            ->where('role', 'customer')
            ->where('status', 'active')
            ->first();

        if ($customer !== null) {
            Password::broker()->sendResetLink(['email' => $email]);
        }

        // Do not disclose whether the email exists. This prevents account enumeration.
        return response()->json([
            'success' => true,
            'message' => 'If an active AurexSafe account exists, reset instructions have been sent to your email.',
        ]);
    }

    public function customerResetPassword(ResetPasswordRequest $request): JsonResponse
    {
        $email = $request->string('email')->lower()->toString();
        $customerExists = User::query()
            ->where('email', $email)
            ->where('role', 'customer')
            ->where('status', 'active')
            ->exists();

        if (!$customerExists) {
            return response()->json([
                'success' => false,
                'message' => 'The reset link is invalid or has expired.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $credentials = [
            'email' => $email,
            'password' => $request->string('new_password')->toString(),
            'password_confirmation' => $request->string('confirm_password')->toString(),
            'token' => $request->string('token')->toString(),
        ];

        $status = Password::broker()->reset(
            $credentials,
            function (User $user, string $password): void {
                $user->forceFill([
                    'password' => $password,
                    'remember_token' => Str::random(60),
                ])->save();

                $user->tokens()->delete();
            },
        );

        if ($status !== Password::PASSWORD_RESET) {
            return response()->json([
                'success' => false,
                'message' => 'The reset link is invalid or has expired.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        return response()->json([
            'success' => true,
            'message' => 'Password updated successfully.',
            'next_route' => 'login',
        ]);
    }

    public function customerLogin(LoginRequest $request): JsonResponse
    {
        $user = User::query()
            ->where('email', $request->string('email')->lower()->toString())
            ->where('role', 'customer')
            ->first();

        if ($user === null || !Hash::check($request->string('password')->toString(), $user->password)) {
            return response()->json([
                'success' => false,
                'message' => 'Invalid email or password.',
                'errors' => ['email' => ['Invalid email or password.']],
            ], Response::HTTP_UNAUTHORIZED);
        }

        if (!$user->isActive()) {
            return response()->json([
                'success' => false,
                'message' => 'Your account has been deactivated.',
                'account_status' => $user->status,
            ], Response::HTTP_FORBIDDEN);
        }

        // Keep other devices signed in: "logout all devices" is an explicit,
        // password-confirmed user action, not a side effect of a normal login.
        $newToken = $user->createToken(
            $request->string('device_name')->trim()->toString() ?: 'aurexsafe-customer-mobile',
            ['*'],
        );
        $token = $newToken->plainTextToken;
        $accessToken = $newToken->accessToken;
        if ($accessToken !== null) {
            // Device/session metadata is optional: on databases where the
            // `2026_11_22_000037_user_appearance_preferences` migration has not
            // been applied yet the columns do not exist, and writing them used
            // to fail the whole login with SQLSTATE[42S22] (1054 Unknown column).
            // Login must never depend on those columns being present.
            $tokenMetadata = ['last_used_at' => now()];

            if (Schema::hasColumn('personal_access_tokens', 'device_identifier')) {
                $tokenMetadata['device_identifier'] = $request->hasHeader('X-Device-Id')
                    ? mb_substr((string) $request->header('X-Device-Id'), 0, 191)
                    : null;
            }

            if (Schema::hasColumn('personal_access_tokens', 'platform')) {
                $tokenMetadata['platform'] = $request->hasHeader('X-Platform')
                    ? mb_substr((string) $request->header('X-Platform'), 0, 30)
                    : null;
            }

            $accessToken->forceFill($tokenMetadata)->save();
        }
        $resource = new UserResource($user);

        return response()->json([
            'success' => true,
            'message' => 'Login successful.',
            'token' => $token,
            'access_token' => $token,
            'user' => $resource,
            'customer' => $resource,
        ]);
    }

    public function check(Request $request): JsonResponse
    {
        return response()->json([
            'success' => true,
            'authenticated' => true,
            'user' => new UserResource($request->user()),
        ]);
    }

    public function me(Request $request): JsonResponse
    {
        return response()->json([
            'success' => true,
            'user' => new UserResource($request->user()),
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()?->currentAccessToken()?->delete();

        return response()->json([
            'success' => true,
            'message' => 'Logged out successfully.',
        ]);
    }
}
