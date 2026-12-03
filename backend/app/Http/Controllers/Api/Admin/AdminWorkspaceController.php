<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Complaint;
use App\Models\DeliveryDocument;
use App\Models\Dispute;
use App\Models\Payment;
use App\Models\Product;
use App\Models\RefundRequest;
use App\Models\Service;
use App\Models\User;
use App\Models\Vendor;
use App\Models\WithdrawalRequest;
use App\Support\AdminPermissionRegistry;
use App\Support\FinancialApprovalPolicy;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * Workspace-level counters for the admin shell (sidebar badges + top bar).
 *
 * Each counter is only computed when the caller holds the permission that
 * guards the target screen — a badge must never hint at data the operator
 * cannot open. All values come from live tables, never hardcoded.
 */
class AdminWorkspaceController extends Controller
{
    public function badges(Request $request): JsonResponse
    {
        $user = $request->user();
        $can = static fn (string $permission): bool => $user !== null && $user->hasAdminPermission($permission);

        $badges = [];

        if ($can('manage-vendors')) {
            $badges['vendors'] = Vendor::query()->where(fn ($query) => $query->where('status', 'pending')->orWhereIn('onboarding_status', ['submitted', 'under_review']))->count();
        }
        if ($can('manage-products')) {
            $badges['products'] = Product::query()->where('status', 'pending')->count();
        }
        if ($can('manage-services')) {
            $badges['services'] = Service::query()->where('status', 'pending')->count();
        }
        if ($can('view-payments')) {
            $badges['payments'] = Payment::query()->whereIn('status', ['initiated', 'pending'])->where('provider', 'bank_transfer')->count();
        }
        if ($can('manage-orders')) {
            $badges['orders'] = DB::table('orders')->whereIn('status', ['pending', 'confirmed', 'processing'])->count();
        }
        if ($can('manage-service-requests')) {
            $badges['service_requests'] = DB::table('service_requests')->whereIn('request_status', ['pending', 'submitted', 'under_review'])->count();
        }
        if ($can('manage-complaints')) {
            $badges['complaints'] = Complaint::query()->whereNotIn('status', ['resolved', 'closed', 'rejected'])->count();
        }
        if ($can('manage-disputes')) {
            $badges['disputes'] = Dispute::query()->whereNotIn('status', ['resolved', 'closed', 'rejected'])->count();
        }
        if ($can('approve-refunds') || $can('manage-refunds')) {
            $badges['refunds'] = RefundRequest::query()->where('status', FinancialApprovalPolicy::STATUS_PENDING)->count();
        }
        if ($can('approve-withdrawals') || $can('manage-withdrawals')) {
            $badges['withdrawals'] = WithdrawalRequest::query()->whereIn('status', FinancialApprovalPolicy::pendingStatuses())->count();
        }
        if ($can('manage-delivery-ops')) {
            $badges['delivery_documents'] = DeliveryDocument::query()->where('review_status', 'pending')->count();
        }
        if ($can('manage-notifications')) {
            $badges['notifications'] = DB::table('admin_notifications')
                ->where(fn ($query) => $query->whereNull('admin_id')->orWhere('admin_id', $user->id))
                ->whereNull('read_at')
                ->count();
        }
        if ($can('manage-admin-users')) {
            $badges['team'] = User::query()->where('role', 'admin')->where('status', 'pending')->count();
            $badges['sessions'] = DB::table('personal_access_tokens')
                ->whereIn('tokenable_id', User::query()->where('role', 'admin')->select('id'))
                ->where('tokenable_type', User::class)
                ->count();
        }

        return response()->json([
            'success' => true,
            'data' => [
                'badges' => $badges,
                'total_actionable' => array_sum($badges),
                'generated_at' => now()->toIso8601String(),
            ],
        ]);
    }

    /**
     * Navigation contract: what the shell is allowed to render for this admin.
     * Kept in sync with AdminPermissionRegistry so Flutter never hardcodes a
     * permission that the backend does not know about.
     */
    public function navigation(): JsonResponse
    {
        $user = request()->user();
        $permissions = [];
        foreach (AdminPermissionRegistry::slugs() as $slug) {
            if ($user !== null && $user->hasAdminPermission($slug)) {
                $permissions[] = $slug;
            }
        }

        return response()->json([
            'success' => true,
            'data' => [
                'permissions' => $permissions,
                'is_super_admin' => $user !== null && $user->hasAdminPermission('manage-roles') && $user->adminRoles()->where('slug', 'super-admin')->exists(),
                'registry_problems' => AdminPermissionRegistry::validate(),
            ],
        ]);
    }
}
