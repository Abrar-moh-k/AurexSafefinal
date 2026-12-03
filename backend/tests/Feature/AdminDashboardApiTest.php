<?php

declare(strict_types=1);

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminDashboardApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_super_admin_receives_dynamic_dashboard_payload(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $token = $admin->createToken('dashboard-test')->plainTextToken;

        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/admin/dashboard?period=all')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.period', 'all')
            ->assertJsonStructure([
                'data' => [
                    'stats' => ['users', 'customers', 'vendors', 'categories', 'products', 'services', 'orders', 'service_requests', 'complaints_open'],
                    'pending_actions' => ['vendors_pending', 'products_pending', 'services_pending', 'complaints_open', 'orders_new', 'payments_pending'],
                    'kpis' => ['operations' => ['new_users', 'new_orders', 'completed_orders', 'cancelled_orders', 'new_service_requests', 'open_complaints'], 'finance' => ['paid_sales', 'paid_transactions', 'failed_transactions']],
                    'risk_alerts',
                    'trends' => ['orders', 'sales', 'complaints'],
                    'orders_overview' => [['status', 'status_label', 'total']],
                    'service_requests_overview' => [['status', 'status_label', 'total']],
                    'recent_activities',
                    'recent_orders',
                    'recent_complaints',
                ],
            ])
            ->assertJsonPath('data.stats.products', 5)
            ->assertJsonPath('data.stats.services', 3);
    }

    public function test_dashboard_accepts_custom_date_range(): void
    {
        $this->seed();
        $admin = User::query()->where('email', 'admin@aurexsafe.test')->firstOrFail();
        $token = $admin->createToken('dashboard-custom-period-test')->plainTextToken;
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/admin/dashboard?date_from=2026-08-01&date_to=2026-08-31')
            ->assertOk()
            ->assertJsonPath('data.date_from', '2026-08-01')
            ->assertJsonPath('data.date_to', '2026-08-31')
            ->assertJsonPath('data.kpis.finance.paid_sales', 0);
    }

    public function test_customer_cannot_read_admin_dashboard(): void
    {
        $customer = User::factory()->create(['role' => 'customer', 'status' => 'active']);
        $this->actingAs($customer, 'sanctum')->getJson('/api/admin/dashboard')->assertForbidden();
    }
}
