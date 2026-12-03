<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Permission;
use App\Models\Role;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class AdminRoleController extends Controller
{
    public function index(): JsonResponse
    {
        $roles = Role::query()->with('permissions')->withCount('users')->orderBy('id')->get()->map(fn (Role $role): array => $this->roleMap($role))->values()->all();
        $permissions = Permission::query()->orderBy('module')->orderBy('id')->get()->map(fn (Permission $permission): array => ['id' => $permission->id, 'name' => $permission->name, 'slug' => $permission->slug, 'module' => $permission->module, 'description' => $permission->description])->values()->all();
        return response()->json(['success' => true, 'data' => ['roles' => $roles, 'permissions' => $permissions]]);
    }

    public function updatePermissions(Request $request, Role $role, ActivityLogger $activityLogger): JsonResponse
    {
        $isSuperAdmin = $request->user()?->adminRoles()->where('slug', 'super-admin')->exists();
        abort_unless($isSuperAdmin, Response::HTTP_FORBIDDEN, 'تعديل صلاحيات الأدوار متاح لـ Super Admin فقط.');
        if ($role->slug === 'super-admin') return response()->json(['success' => false, 'message' => 'لا يمكن تعديل صلاحيات Super Admin من هذه الشاشة.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        $data = $request->validate(['permission_ids' => ['required', 'array'], 'permission_ids.*' => ['integer', 'exists:permissions,id']]);
        DB::transaction(function () use ($role, $data): void {
            $role->permissions()->sync(array_values(array_unique(array_map('intval', $data['permission_ids']))));
        });
        $activityLogger->record($request, 'admin.role.permissions_updated', $role, 'تم تحديث صلاحيات الدور.', ['role' => $role->slug, 'permission_ids' => $data['permission_ids']]);
        return response()->json(['success' => true, 'message' => 'تم تحديث صلاحيات الدور.', 'data' => $this->roleMap($role->fresh('permissions'))]);
    }

    /**
     * Permission matrix: modules x roles, ready for the admin grid.
     *
     * Returns only ids and slugs so the Flutter screen can render checkboxes
     * without inventing anything, plus the safety flags the UI needs to disable
     * cells it must never let a click change (super-admin row).
     */
    public function matrix(): JsonResponse
    {
        $roles = Role::query()->with('permissions')->orderBy('id')->get();
        $permissions = Permission::query()->orderBy('module')->orderBy('id')->get();

        $modules = $permissions->groupBy(fn (Permission $permission): string => (string) $permission->module)
            ->map(fn ($group, string $module): array => [
                'module' => $module,
                'permissions' => $group->map(fn (Permission $permission): array => [
                    'id' => $permission->id,
                    'slug' => $permission->slug,
                    'name' => $permission->name,
                ])->values()->all(),
            ])
            ->values()
            ->all();

        return response()->json([
            'success' => true,
            'data' => [
                'modules' => $modules,
                'roles' => $roles->map(fn (Role $role): array => [
                    'id' => $role->id,
                    'name' => $role->name,
                    'slug' => $role->slug,
                    'locked' => $role->slug === 'super-admin',
                    'permission_ids' => $role->permissions->pluck('id')->map(static fn ($id): int => (int) $id)->values()->all(),
                ])->values()->all(),
                'sensitive_modules' => ['finance', 'settings', 'roles', 'audit'],
            ],
        ]);
    }

    /**
     * Grant or revoke a single permission for a role.
     *
     * Exists because the matrix grid toggles one cell at a time; sending the
     * whole permission list on every click would overwrite concurrent edits made
     * by another Super Admin.
     */
    public function togglePermission(Request $request, Role $role, Permission $permission, ActivityLogger $activityLogger): JsonResponse
    {
        $isSuperAdmin = $request->user()?->adminRoles()->where('slug', 'super-admin')->exists();
        abort_unless($isSuperAdmin, Response::HTTP_FORBIDDEN, 'تعديل صلاحيات الأدوار متاح لـ Super Admin فقط.');
        if ($role->slug === 'super-admin') {
            return response()->json(['success' => false, 'message' => 'لا يمكن تعديل صلاحيات Super Admin من هذه الشاشة.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $data = $request->validate(['granted' => ['required', 'boolean']]);
        $granted = (bool) $data['granted'];

        DB::transaction(function () use ($role, $permission, $granted): void {
            if ($granted) {
                $role->permissions()->syncWithoutDetaching([$permission->id]);
            } else {
                $role->permissions()->detach($permission->id);
            }
        });

        $activityLogger->record(
            $request,
            $granted ? 'admin.role.permission_granted' : 'admin.role.permission_revoked',
            $role,
            $granted ? 'تم منح صلاحية لدور.' : 'تم سحب صلاحية من دور.',
            ['role' => $role->slug, 'permission' => $permission->slug],
        );

        return response()->json([
            'success' => true,
            'message' => $granted ? 'تم منح الصلاحية.' : 'تم سحب الصلاحية.',
            'data' => $this->roleMap($role->fresh('permissions')),
        ]);
    }

    private function roleMap(Role $role): array
    {
        return ['id' => $role->id, 'name' => $role->name, 'slug' => $role->slug, 'description' => $role->description, 'status' => $role->status, 'users_count' => (int) ($role->users_count ?? $role->users()->count()), 'locked' => $role->slug === 'super-admin', 'permissions' => $role->permissions->map(fn (Permission $permission): array => ['id' => $permission->id, 'name' => $permission->name, 'slug' => $permission->slug, 'module' => $permission->module])->values()->all()];
    }
}
