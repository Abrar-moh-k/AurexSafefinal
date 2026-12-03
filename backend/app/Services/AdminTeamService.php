<?php

declare(strict_types=1);

namespace App\Services;

use App\Models\Role;
use App\Models\User;
use App\Support\AdminAccountGuard;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/**
 * Administration of the admin team itself (accounts, roles, sessions).
 *
 * Every privileged mutation goes through AdminAccountGuard so the "last Super
 * Admin" and "no self-escalation" rules hold even for direct API calls.
 */
class AdminTeamService
{
    public function __construct(private readonly ActivityLogger $logger)
    {
    }

    /** @return array{data: array<int, array<string, mixed>>, meta: array<string, int>, stats: array<string, int>} */
    public function paginate(Request $request): array
    {
        $query = User::query()
            ->where('role', 'admin')
            ->with(['adminRoles:id,name,slug'])
            ->withCount('tokens');

        if ($request->filled('search')) {
            $search = trim($request->string('search')->toString());
            $query->where(function ($builder) use ($search): void {
                $builder->where('name', 'like', '%' . $search . '%')
                    ->orWhere('email', 'like', '%' . $search . '%')
                    ->orWhere('phone', 'like', '%' . $search . '%');
            });
        }

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        if ($request->filled('role')) {
            $role = $request->string('role')->toString();
            $query->whereHas('adminRoles', fn ($builder) => $builder->where('slug', $role));
        }

        $perPage = min(max($request->integer('per_page', 20), 1), 100);
        $page = $query->orderByDesc('id')->paginate($perPage)->withQueryString();

        return [
            'data' => collect($page->items())->map(fn (User $user): array => $this->map($user))->values()->all(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
            'stats' => [
                'total' => User::query()->where('role', 'admin')->count(),
                'active' => User::query()->where('role', 'admin')->where('status', 'active')->count(),
                'suspended' => User::query()->where('role', 'admin')->where('status', 'suspended')->count(),
                'super_admins' => $this->activeSuperAdminCount(),
                'roles' => Role::query()->count(),
            ],
        ];
    }

    /**
     * @param  array{name: string, email: string, phone?: string|null, password?: string|null, roles: array<int, string>}  $data
     * @return array{user: User, temporary_password: string|null}
     */
    public function create(Request $request, array $data): array
    {
        $roles = $this->resolveRoles($data['roles']);

        $actorIsSuperAdmin = $this->isSuperAdmin($request->user());
        if (in_array(AdminAccountGuard::SUPER_ADMIN, $data['roles'], true) && !$actorIsSuperAdmin) {
            abort(403, 'منح دور Super Admin متاح لـ Super Admin فقط.');
        }

        $generatedPassword = !isset($data['password']) || trim((string) $data['password']) === '';
        $temporaryPassword = $generatedPassword ? Str::password(16, symbols: true) : (string) $data['password'];

        $user = DB::transaction(function () use ($data, $roles, $temporaryPassword): User {
            $user = User::query()->create([
                'name' => $data['name'],
                'email' => $data['email'],
                'phone' => $data['phone'] ?? null,
                'password' => Hash::make($temporaryPassword),
                'role' => 'admin',
                'status' => 'active',
            ]);
            $user->adminRoles()->sync($roles->pluck('id')->all());

            return $user;
        });

        $this->logger->record($request, 'admin.team.created', $user, 'تم إنشاء حساب إداري جديد', [
            'roles' => $data['roles'],
            'email' => $user->email,
        ]);
        $this->notify($user, 'تم إنشاء حسابك الإداري', 'تم إنشاء حساب إداري لك على منصة AurexSafe. يجب تغيير كلمة المرور المؤقتة عند أول دخول.');

        return ['user' => $user->fresh('adminRoles') ?? $user, 'temporary_password' => $generatedPassword ? $temporaryPassword : null];
    }

    /** @param array{name?: string, email?: string, phone?: string|null} $data */
    public function updateProfile(Request $request, User $target, array $data): User
    {
        $this->assertAdminTarget($target);
        $target->update(array_filter($data, static fn ($value): bool => $value !== null));

        $this->logger->record($request, 'admin.team.profile_updated', $target, 'تم تحديث بيانات حساب إداري', [
            'fields' => array_keys($data),
        ]);

        return $target->fresh('adminRoles') ?? $target;
    }

    /** @param array<int, string> $roleSlugs */
    public function syncRoles(Request $request, User $target, array $roleSlugs): User
    {
        $this->assertAdminTarget($target);
        $roles = $this->resolveRoles($roleSlugs);
        $currentRoles = $target->adminRoles()->pluck('slug')->all();

        $guard = AdminAccountGuard::evaluateRoleChange(
            (int) $request->user()->id,
            (int) $target->id,
            array_values(array_unique($roleSlugs)),
            $currentRoles,
            Role::query()->pluck('slug')->all(),
            $this->isSuperAdmin($request->user()),
            $this->activeSuperAdminCount(),
        );
        abort_unless($guard['allowed'], $guard['code'] === AdminAccountGuard::CODE_LAST_SUPER_ADMIN ? 422 : 403, $guard['message']);

        DB::transaction(function () use ($target, $roles): void {
            $target->adminRoles()->sync($roles->pluck('id')->all());
        });

        $this->logger->record($request, 'admin.team.roles_updated', $target, 'تم تعديل أدوار حساب إداري', [
            'from' => $currentRoles,
            'to' => array_values(array_unique($roleSlugs)),
        ]);
        $this->notify($target, 'تم تحديث صلاحيات حسابك', 'تم تعديل أدوار حسابك الإداري: ' . implode(', ', $roleSlugs));

        return $target->fresh('adminRoles') ?? $target;
    }

    public function updateStatus(Request $request, User $target, string $status, ?string $reason): User
    {
        $this->assertAdminTarget($target);
        $targetRoles = $target->adminRoles()->pluck('slug')->all();

        $guard = AdminAccountGuard::evaluateStatusChange(
            (int) $request->user()->id,
            (int) $target->id,
            $targetRoles,
            $this->activeSuperAdminCount(),
            $status,
        );
        abort_unless($guard['allowed'], 403, $guard['message']);

        $target->update([
            'status' => $status,
            'status_reason' => $reason,
            'status_changed_at' => now(),
        ]);

        if ($status !== 'active') {
            $target->tokens()->delete();
        }

        $this->logger->record($request, 'admin.team.status_changed', $target, 'تم تغيير حالة حساب إداري', [
            'status' => $status,
            'reason' => $reason,
            'sessions_revoked' => $status !== 'active',
        ]);
        $this->notify($target, $status === 'active' ? 'تم تفعيل حسابك الإداري' : 'تم تعليق حسابك الإداري', $reason ?? '');

        return $target->fresh('adminRoles') ?? $target;
    }

    public function revokeSessions(Request $request, User $target, ?int $tokenId = null): int
    {
        $this->assertAdminTarget($target);
        $query = $target->tokens();
        if ($tokenId !== null) {
            $query->whereKey($tokenId);
        }
        $deleted = $query->delete();

        $this->logger->record($request, 'admin.team.sessions_revoked', $target, 'تم إلغاء جلسات حساب إداري', [
            'token_id' => $tokenId,
            'revoked' => $deleted,
        ]);

        return (int) $deleted;
    }

    /** @return array<int, array<string, mixed>> */
    public function sessions(User $target): array
    {
        return $target->tokens()->orderByDesc('id')->get()->map(static fn ($token): array => [
            'id' => $token->id,
            'name' => $token->name,
            'created_at' => $token->created_at?->toIso8601String(),
            'last_used_at' => $token->last_used_at?->toIso8601String(),
        ])->values()->all();
    }

    public function resetPassword(Request $request, User $target): string
    {
        $this->assertAdminTarget($target);
        abort_if((int) $request->user()->id === (int) $target->id, 403, 'استخدم شاشة تغيير كلمة المرور الخاصة بحسابك.');

        $temporaryPassword = Str::password(16, symbols: true);
        $target->update(['password' => Hash::make($temporaryPassword)]);
        $target->tokens()->delete();

        $this->logger->record($request, 'admin.team.password_reset', $target, 'تمت إعادة تعيين كلمة مرور حساب إداري', [
            'sessions_revoked' => true,
        ]);
        $this->notify($target, 'تمت إعادة تعيين كلمة مرورك', 'تمت إعادة تعيين كلمة المرور من قِبل مسؤول أعلى، وتم إنهاء جميع جلساتك.');

        return $temporaryPassword;
    }

    /** @return array<string, mixed> */
    public function map(User $user): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'phone' => $user->phone,
            'status' => $user->status,
            'status_reason' => $user->status_reason,
            'last_login_at' => $user->last_login_at?->toIso8601String(),
            'created_at' => $user->created_at?->toIso8601String(),
            'roles' => $user->adminRoles->map(static fn (Role $role): array => [
                'id' => $role->id,
                'name' => $role->name,
                'slug' => $role->slug,
            ])->values()->all(),
            'sessions_count' => (int) ($user->tokens_count ?? 0),
            'is_super_admin' => $user->adminRoles->contains(static fn (Role $role): bool => $role->slug === AdminAccountGuard::SUPER_ADMIN),
        ];
    }

    /** @param array<int, string> $roleSlugs */
    private function resolveRoles(array $roleSlugs): \Illuminate\Support\Collection
    {
        $roleSlugs = array_values(array_unique($roleSlugs));
        $roles = Role::query()->whereIn('slug', $roleSlugs)->get();

        abort_if($roles->count() !== count($roleSlugs), 422, 'أحد الأدوار المحددة غير موجود.');
        abort_if($roles->isEmpty(), 422, 'يجب إسناد دور واحد على الأقل للحساب الإداري.');

        return $roles;
    }

    private function assertAdminTarget(User $target): void
    {
        abort_unless($target->isAdmin(), 422, 'هذا الحساب ليس حساباً إدارياً.');
    }

    private function isSuperAdmin(?User $user): bool
    {
        return $user !== null && $user->isAdmin()
            && $user->adminRoles()->where('slug', AdminAccountGuard::SUPER_ADMIN)->exists();
    }

    private function activeSuperAdminCount(): int
    {
        return User::query()
            ->where('role', 'admin')
            ->where('status', 'active')
            ->whereHas('adminRoles', fn ($builder) => $builder->where('slug', AdminAccountGuard::SUPER_ADMIN))
            ->count();
    }

    private function notify(User $user, string $title, string $body): void
    {
        DB::table('admin_notifications')->insert([
            'admin_id' => $user->id,
            'title' => mb_substr($title, 0, 180),
            'body' => $body,
            'type' => 'security',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }
}
