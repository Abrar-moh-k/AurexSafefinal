<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Role;
use App\Models\User;
use App\Services\AdminTeamService;
use App\Support\AdminAccountGuard;
use App\Support\AdminPermissionRegistry;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/**
 * Admin team management: accounts, role assignment, sessions and password resets.
 *
 * Route group is protected by auth:sanctum + role:admin + admin.permission:manage-admin-users.
 */
class AdminTeamController extends Controller
{
    public function __construct(private readonly AdminTeamService $team)
    {
    }

    public function index(Request $request): JsonResponse
    {
        $request->validate([
            'search' => ['nullable', 'string', 'max:120'],
            'status' => ['nullable', 'in:active,suspended,inactive,pending'],
            'role' => ['nullable', 'string', 'max:60'],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:100'],
        ]);

        $result = $this->team->paginate($request);

        return response()->json([
            'success' => true,
            'data' => $result['data'],
            'meta' => $result['meta'],
            'stats' => $result['stats'],
        ]);
    }

    /**
     * Roles + permission catalogue for the account editor. Returned with the
     * account list so the Flutter screen never invents role names.
     */
    public function roles(): JsonResponse
    {
        $roles = Role::query()->withCount('permissions')->orderBy('id')->get()->map(static fn (Role $role): array => [
            'id' => $role->id,
            'name' => $role->name,
            'slug' => $role->slug,
            'description' => $role->description,
            'status' => $role->status,
            'locked' => AdminAccountGuard::SUPER_ADMIN === $role->slug,
            'permissions_count' => (int) $role->permissions_count,
            'is_dangerous' => in_array($role->slug, ['super-admin', 'system-administrator', 'finance-manager', 'finance-reviewer'], true),
        ])->values()->all();

        return response()->json([
            'success' => true,
            'data' => [
                'roles' => $roles,
                'registry' => [
                    'permissions' => AdminPermissionRegistry::all(),
                    'registry_problems' => AdminPermissionRegistry::validate(),
                ],
            ],
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'email' => ['required', 'email', 'max:190', Rule::unique('users', 'email')],
            'phone' => ['nullable', 'string', 'max:30'],
            'password' => ['nullable', 'string', 'min:12', 'max:190'],
            'roles' => ['required', 'array', 'min:1'],
            'roles.*' => ['string', 'max:60'],
        ]);

        $result = $this->team->create($request, $data);

        return response()->json([
            'success' => true,
            'message' => 'تم إنشاء الحساب الإداري.',
            'data' => $this->team->map($result['user']),
            'temporary_password' => $result['temporary_password'],
            'temporary_password_notice' => $result['temporary_password'] !== null
                ? 'اعرض كلمة المرور مرة واحدة فقط وسلّمها للمستخدم بقناة آمنة؛ لن تُعرض مجدداً.'
                : null,
        ], 201);
    }

    public function update(Request $request, User $user): JsonResponse
    {
        $data = $request->validate([
            'name' => ['sometimes', 'string', 'max:120'],
            'email' => ['sometimes', 'email', 'max:190', Rule::unique('users', 'email')->ignore($user->id)],
            'phone' => ['sometimes', 'nullable', 'string', 'max:30'],
        ]);

        $updated = $this->team->updateProfile($request, $user, $data);

        return response()->json(['success' => true, 'message' => 'تم تحديث بيانات الحساب.', 'data' => $this->team->map($updated)]);
    }

    public function updateRoles(Request $request, User $user): JsonResponse
    {
        $data = $request->validate([
            'roles' => ['required', 'array', 'min:1'],
            'roles.*' => ['string', 'max:60'],
        ]);

        $updated = $this->team->syncRoles($request, $user, array_values($data['roles']));

        return response()->json(['success' => true, 'message' => 'تم تحديث أدوار الحساب.', 'data' => $this->team->map($updated)]);
    }

    public function updateStatus(Request $request, User $user): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'in:active,suspended'],
            'reason' => ['required_if:status,suspended', 'nullable', 'string', 'max:1000'],
        ]);

        $updated = $this->team->updateStatus($request, $user, (string) $data['status'], $data['reason'] ?? null);

        return response()->json(['success' => true, 'message' => 'تم تحديث حالة الحساب.', 'data' => $this->team->map($updated)]);
    }

    public function sessions(User $user): JsonResponse
    {
        abort_unless($user->isAdmin(), 422, 'هذا الحساب ليس حساباً إدارياً.');

        return response()->json([
            'success' => true,
            'data' => $this->team->sessions($user),
            'meta' => ['user_id' => $user->id, 'active_sessions' => count($this->team->sessions($user))],
        ]);
    }

    public function revokeSessions(Request $request, User $user): JsonResponse
    {
        $data = $request->validate(['token_id' => ['nullable', 'integer', 'min:1']]);
        $revoked = $this->team->revokeSessions($request, $user, $data['token_id'] ?? null);

        return response()->json(['success' => true, 'message' => 'تم إلغاء الجلسات المحددة.', 'data' => ['revoked' => $revoked]]);
    }

    public function resetPassword(Request $request, User $user): JsonResponse
    {
        $password = $this->team->resetPassword($request, $user);

        return response()->json([
            'success' => true,
            'message' => 'تمت إعادة تعيين كلمة المرور وإنهاء جلسات الحساب.',
            'temporary_password' => $password,
            'temporary_password_notice' => 'اعرض كلمة المرور مرة واحدة فقط؛ لن تُعرض مجدداً.',
        ]);
    }

    /** Own sessions — available to every admin without manage-admin-users. */
    public function mySessions(Request $request): JsonResponse
    {
        $user = $request->user();

        return response()->json([
            'success' => true,
            'data' => $this->team->sessions($user),
            'meta' => ['active_sessions' => $user->tokens()->count()],
        ]);
    }

    public function revokeMySession(Request $request, int $token): JsonResponse
    {
        $user = $request->user();
        $deleted = $user->tokens()->whereKey($token)->delete();
        abort_if($deleted === 0, 404, 'الجلسة غير موجودة أو لا تخصك.');

        return response()->json(['success' => true, 'message' => 'تم إنهاء الجلسة.', 'data' => ['revoked' => $deleted]]);
    }
}
