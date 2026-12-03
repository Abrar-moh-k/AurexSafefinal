<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\Permission;
use App\Models\Role;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Admin team management: least privilege, self-escalation protection,
 * session revocation and password reset.
 */
class AdminTeamApiTest extends TestCase
{
    use RefreshDatabase;

    private function admin(string $email, string $roleSlug): User
    {
        $admin = User::factory()->create([
            'email' => $email,
            'password' => bcrypt('password'),
            'role' => 'admin',
            'status' => 'active',
        ]);
        $admin->adminRoles()->attach(Role::query()->where('slug', $roleSlug)->firstOrFail());

        return $admin;
    }

    private function token(User $user): array
    {
        return ['Authorization' => 'Bearer ' . $user->createToken('team-test')->plainTextToken];
    }

    public function test_super_admin_can_create_an_admin_account_with_a_role(): void
    {
        $this->seed();
        $actor = $this->admin('owner@aurexsafe.test', 'super-admin');

        $response = $this->withHeaders($this->token($actor))->postJson('/api/admin/team', [
            'name' => 'سارة العمري',
            'email' => 'sara.ops@aurexsafe.test',
            'phone' => '770123456',
            'roles' => ['operations-manager'],
        ])->assertCreated()->assertJsonPath('data.email', 'sara.ops@aurexsafe.test');

        $this->assertNotEmpty($response->json('temporary_password'));
        $this->assertDatabaseHas('users', ['email' => 'sara.ops@aurexsafe.test', 'role' => 'admin', 'status' => 'active']);
        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.team.created']);

        $this->withHeaders($this->token($actor))->getJson('/api/admin/team')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonStructure(['data', 'meta' => ['current_page', 'total'], 'stats' => ['total', 'active', 'super_admins']]);
    }

    public function test_admin_cannot_modify_their_own_roles(): void
    {
        $this->seed();
        $actor = $this->admin('self@aurexsafe.test', 'super-admin');

        $this->withHeaders($this->token($actor))
            ->putJson('/api/admin/team/' . $actor->id . '/roles', ['roles' => ['read-only']])
            ->assertForbidden();

        $this->assertDatabaseHas('role_user', ['user_id' => $actor->id]);
    }

    public function test_roles_can_be_changed_for_another_admin_and_are_audited(): void
    {
        $this->seed();
        $actor = $this->admin('owner2@aurexsafe.test', 'super-admin');
        $target = $this->admin('target@aurexsafe.test', 'support');

        $this->withHeaders($this->token($actor))
            ->putJson('/api/admin/team/' . $target->id . '/roles', ['roles' => ['finance-reviewer']])
            ->assertOk();

        $target->refresh();
        $this->assertTrue($target->adminRoles()->where('slug', 'finance-reviewer')->exists());
        $this->assertFalse($target->adminRoles()->where('slug', 'support')->exists());
        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.team.roles_updated']);
    }

    public function test_suspending_an_admin_revokes_their_sessions(): void
    {
        $this->seed();
        $actor = $this->admin('owner3@aurexsafe.test', 'super-admin');
        $target = $this->admin('suspended@aurexsafe.test', 'support');
        $target->createToken('laptop');
        $target->createToken('phone');

        $this->withHeaders($this->token($actor))
            ->putJson('/api/admin/team/' . $target->id . '/status', ['status' => 'suspended', 'reason' => 'مخالفة سياسة الوصول'])
            ->assertOk();

        $this->assertDatabaseHas('users', ['id' => $target->id, 'status' => 'suspended']);
        $this->assertSame(0, $target->tokens()->count());
        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.team.status_changed']);
    }

    public function test_admin_cannot_suspend_themselves(): void
    {
        $this->seed();
        $actor = $this->admin('owner4@aurexsafe.test', 'super-admin');

        $this->withHeaders($this->token($actor))
            ->putJson('/api/admin/team/' . $actor->id . '/status', ['status' => 'suspended', 'reason' => 'خطأ'])
            ->assertForbidden();
    }

    public function test_password_reset_returns_a_one_time_password_and_revokes_sessions(): void
    {
        $this->seed();
        $actor = $this->admin('owner5@aurexsafe.test', 'super-admin');
        $target = $this->admin('reset@aurexsafe.test', 'support');
        $target->createToken('old-session');

        $response = $this->withHeaders($this->token($actor))
            ->postJson('/api/admin/team/' . $target->id . '/reset-password')
            ->assertOk();

        $this->assertNotEmpty($response->json('temporary_password'));
        $this->assertSame(0, $target->tokens()->count());
        $this->assertDatabaseHas('activity_logs', ['action' => 'admin.team.password_reset']);
    }

    public function test_admin_without_team_permission_cannot_manage_the_team(): void
    {
        $this->seed();
        // A role that exists but has no manage-admin-users permission.
        $role = Role::create(['name' => 'Dashboard Only', 'slug' => 'dashboard-only', 'description' => 'view only', 'status' => 'active']);
        $role->permissions()->sync([Permission::firstOrCreate(['slug' => 'view-dashboard'], [
            'name' => 'عرض لوحة التحكم',
            'slug' => 'view-dashboard',
            'module' => 'dashboard',
        ])->id]);

        $limited = User::factory()->create([
            'email' => 'limited@aurexsafe.test',
            'password' => bcrypt('password'),
            'role' => 'admin',
            'status' => 'active',
        ]);
        $limited->adminRoles()->attach($role);

        $this->withHeaders($this->token($limited))->getJson('/api/admin/team')->assertForbidden();
        $this->withHeaders($this->token($limited))->postJson('/api/admin/team', [
            'name' => 'مستخدم غير مصرح',
            'email' => 'nope@aurexsafe.test',
            'roles' => ['read-only'],
        ])->assertForbidden();
    }

    public function test_admin_can_list_and_revoke_their_own_sessions(): void
    {
        $this->seed();
        $actor = $this->admin('sessions@aurexsafe.test', 'support');
        $token = $actor->createToken('test-device');

        $this->withHeaders($this->token($actor))->getJson('/api/admin/me/sessions')
            ->assertOk()
            ->assertJsonStructure(['data' => [['id', 'name', 'created_at']], 'meta' => ['active_sessions']]);

        $this->withHeaders($this->token($actor))
            ->deleteJson('/api/admin/me/sessions/' . $token->accessToken->id)
            ->assertOk();
    }
}
