<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Models\CommissionEntry;
use App\Models\VendorWallet;
use App\Models\WithdrawalRequest;
use App\Services\FinanceWorkflowService;
use App\Services\VendorEligibilityService;
use App\Support\FinancialApprovalPolicy;
use App\Services\VendorOnboardingRequirementsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;

class AccountController extends Controller
{
    public function __construct(
        private readonly VendorEligibilityService $eligibility,
        private readonly VendorOnboardingRequirementsService $requirements,
        private readonly FinanceWorkflowService $finance
    ) {
    }

    public function profile(Request $r): JsonResponse
    {
        $u = $r->user()->load(['vendor.primaryBankAccount', 'vendor.documents']);
        abort_unless($u->vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        return response()->json([
            'success' => true,
            'data' => [
                'user' => [
                    'id' => $u->id,
                    'name' => $u->name,
                    'email' => $u->email,
                    'phone' => $u->phone,
                ],
                'vendor' => $this->vendor($u->vendor),
                'eligibility' => $this->eligibility->summary($u->vendor),
            ],
        ]);
    }

    public function updateProfile(Request $r): JsonResponse
    {
        $vendor = $r->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $d = $r->validate([
            'name' => ['required', 'string', 'min:2', 'max:160'],
            'phone' => ['required', 'string', 'min:7', 'max:40', Rule::unique('users', 'phone')->ignore($r->user()->id)],
            'store_name' => ['required', 'string', 'min:2', 'max:160'],
            'store_description' => ['required', 'string', 'min:10', 'max:5000'],
            'business_type' => ['required', 'string', 'max:80'],
            'logo_url' => ['nullable', 'string', 'max:500'],
            'banner_url' => ['nullable', 'string', 'max:500'],
        ]);

        DB::transaction(function () use ($r, $vendor, $d): void {
            $r->user()->update([
                'name' => trim($d['name']),
                'phone' => trim($d['phone']),
            ]);
            $vendor->update([
                'store_name' => trim($d['store_name']),
                'store_description' => trim($d['store_description']),
                'business_type' => trim($d['business_type']),
                'logo_url' => $d['logo_url'] ?? $vendor->logo_url,
                'banner_url' => $d['banner_url'] ?? $vendor->banner_url,
            ]);
        });

        return $this->profile($r);
    }

    public function storeSettings(Request $r): JsonResponse
    {
        $vendor = $r->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');
        $vendor->load(['primaryBankAccount', 'documents', 'representative']);

        return response()->json([
            'success' => true,
            'data' => [
                'store' => $this->vendor($vendor),
                'policies' => [
                    'order_preparation_hours' => (int) ($vendor->order_preparation_hours ?? 24),
                    'shipping_partner_preference' => $vendor->shipping_partner_preference,
                    'warehouse_address' => $vendor->warehouse_address,
                    'return_policy_ar' => $vendor->return_policy_ar,
                    'warranty_policy_ar' => $vendor->warranty_policy_ar,
                    'cancellation_policy_ar' => $vendor->cancellation_policy_ar,
                    'installation_terms_ar' => $vendor->installation_terms_ar,
                    'service_sla_hours' => $vendor->service_sla_hours,
                ],
                'bank_account' => $vendor->primaryBankAccount ? [
                    'bank_name' => $vendor->primaryBankAccount->bank_name,
                    'beneficiary_name' => $vendor->primaryBankAccount->beneficiary_name,
                    'iban_masked' => $vendor->primaryBankAccount->iban_masked,
                    'currency' => $vendor->primaryBankAccount->currency,
                    'verification_status' => $vendor->primaryBankAccount->verification_status,
                    'rejection_reason' => $vendor->primaryBankAccount->rejection_reason,
                ] : null,
                'documents' => $vendor->documents->map(fn ($doc): array => $this->requirements->formatDocument($doc))->values()->all(),
                'eligibility' => $this->eligibility->summary($vendor),
            ],
        ]);
    }

    public function updateStoreSettings(Request $r): JsonResponse
    {
        $vendor = $r->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $d = $r->validate([
            'store_name' => ['required', 'string', 'min:2', 'max:160'],
            'store_description' => ['required', 'string', 'min:10', 'max:5000'],
            'logo_url' => ['nullable', 'string', 'max:500'],
            'banner_url' => ['nullable', 'string', 'max:500'],
            'support_email' => ['nullable', 'email:rfc', 'max:160'],
            'support_phone' => ['nullable', 'string', 'max:40'],
            'whatsapp_phone' => ['nullable', 'string', 'max:40'],
            'website_url' => ['nullable', 'url', 'max:300'],
            'city' => ['nullable', 'string', 'max:120'],
            'street_address' => ['nullable', 'string', 'max:255'],
            'covered_cities' => ['nullable', 'array'],
            'covered_cities.*' => ['string', 'max:100'],
            'working_hours' => ['nullable', 'array'],
            'order_preparation_hours' => ['nullable', 'integer', 'min:1', 'max:720'],
            'warehouse_address' => ['nullable', 'string', 'max:500'],
            'return_policy_ar' => ['nullable', 'string', 'max:4000'],
            'warranty_policy_ar' => ['nullable', 'string', 'max:4000'],
            'cancellation_policy_ar' => ['nullable', 'string', 'max:4000'],
            'installation_terms_ar' => ['nullable', 'string', 'max:4000'],
            'service_sla_hours' => ['nullable', 'integer', 'min:1', 'max:720'],
        ]);

        $vendor->update($d);

        return $this->storeSettings($r);
    }

    public function changePassword(Request $r): JsonResponse
    {
        $d = $r->validate([
            'current_password' => ['required', 'string'],
            'password' => ['required', 'confirmed', 'min:8'],
        ]);
        abort_unless(Hash::check($d['current_password'], $r->user()->password), 422, 'كلمة المرور الحالية غير صحيحة.');
        $user = $r->user();
        $user->forceFill(['password' => $d['password']])->save();
        $user->tokens()->delete();

        return response()->json([
            'success' => true,
            'message' => 'تم تغيير كلمة المرور وإلغاء الجلسات السابقة.',
        ]);
    }

    public function wallet(Request $r): JsonResponse
    {
        $v = $r->user()->vendor;
        abort_unless($v !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');
        $v->load('primaryBankAccount');

        $w = VendorWallet::firstOrCreate(['vendor_id' => $v->id], ['currency' => 'SAR', 'status' => 'active']);
        $transactions = $w->transactions()->latest()->limit(40)->get()->map(fn ($t) => [
            'id' => $t->id,
            'type' => $t->type,
            'amount' => (float) $t->amount,
            'status' => $t->status ?? 'completed',
            'description' => $t->description,
            'created_at' => $t->created_at?->toIso8601String(),
        ]);
        $withdrawals = WithdrawalRequest::where('vendor_id', $v->id)->latest()->limit(25)->get()->map(fn ($x) => [
            'id' => $x->id,
            'amount' => (float) $x->amount,
            'status' => $x->status,
            'reason' => $x->reason,
            'review_note' => $x->review_note,
            'provider_reference' => $x->provider_reference,
            'created_at' => $x->created_at?->toIso8601String(),
            'reviewed_at' => $x->reviewed_at?->toIso8601String(),
        ]);
        $commissions = CommissionEntry::where('vendor_id', $v->id)->latest()->limit(20)->get()->map(fn ($c) => [
            'id' => $c->id,
            'order_id' => $c->order_id,
            'gross_amount' => (float) $c->gross_amount,
            'commission_rate' => (float) $c->commission_rate,
            'platform_amount' => (float) $c->platform_amount,
            'vendor_amount' => (float) $c->vendor_amount,
            'status' => $c->status,
            'created_at' => $c->created_at?->toIso8601String(),
        ]);

        [$canWithdraw, $withdrawRestriction] = $this->eligibility->canRequestWithdrawal($v);
        // Display only; the request path re-evaluates these reservations under
        // the wallet lock. The gross wallet balance is not all spendable.
        $reserved = (float) WithdrawalRequest::query()->where('wallet_id', $w->id)
            ->whereIn('status', ['requested', 'pending_approval', 'approved_pending_provider'])->sum('amount');

        return response()->json([
            'success' => true,
            'data' => [
                'balance' => (float) $w->balance,
                'reserved_withdrawals' => round($reserved, 2),
                'available_balance' => max(0, round((float) $w->balance - $reserved, 2)),
                'pending_balance' => (float) $w->pending_balance,
                'lifetime_earnings' => (float) $w->lifetime_earnings,
                'total_withdrawn' => (float) $w->total_withdrawn,
                'currency' => $w->currency,
                'wallet_status' => $w->status ?? 'active',
                'can_request_withdrawal' => $canWithdraw,
                'withdrawal_restriction_reason' => $withdrawRestriction,
                'bank_account' => $v->primaryBankAccount ? [
                    'bank_name' => $v->primaryBankAccount->bank_name,
                    'beneficiary_name' => $v->primaryBankAccount->beneficiary_name,
                    'iban_masked' => $v->primaryBankAccount->iban_masked,
                    'verification_status' => $v->primaryBankAccount->verification_status,
                ] : null,
                'transactions' => $transactions,
                'withdrawals' => $withdrawals,
                'commissions' => $commissions,
            ],
        ]);
    }

    public function requestWithdrawal(Request $r): JsonResponse
    {
        $v = $r->user()->vendor;
        abort_unless($v !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $d = $r->validate([
            'amount' => ['required', 'numeric', 'min:1', 'max:9999999999.99', 'decimal:0,2'],
            'reason' => ['nullable', 'string', 'max:500'],
            'idempotency_key' => ['required', 'string', 'max:100'],
            // A client-side session-switch guard, not authorization.
            'expected_user_id' => ['nullable', 'integer', 'min:1'],
        ]);
        abort_if(isset($d['expected_user_id']) && (int) $d['expected_user_id'] !== (int) $r->user()->id,
            409, 'تغير حساب الجلسة؛ راجع الطلب المحفوظ قبل إعادة المحاولة.');

        // A replay remains available even if eligibility later changes. The
        // shared workflow checks wallet, requester and amount before returning it.
        $existing = WithdrawalRequest::query()->where('idempotency_key', $d['idempotency_key'])->first();
        if ($existing === null) {
            [$canWithdraw, $withdrawRestriction] = $this->eligibility->canRequestWithdrawal($v);
            abort_unless($canWithdraw, 422, (string) $withdrawRestriction);
        }

        $wallet = VendorWallet::firstOrCreate(['vendor_id' => $v->id], ['currency' => 'SAR', 'status' => 'active']);
        $result = $this->finance->requestWithdrawal($r, $wallet, [
            'amount' => $d['amount'],
            'reason' => $d['reason'] ?? '',
            'idempotency_key' => $d['idempotency_key'],
        ], FinancialApprovalPolicy::STATUS_REQUESTED);

        return response()->json([
            'success' => true,
            'message' => $result['message'],
            'data' => [
                'id' => $result['data']['id'], 'status' => $result['data']['status'],
                'amount' => $result['data']['amount'], 'requested_by' => $result['data']['requested_by'],
            ],
        ], $result['status']);
    }

    public function report(Request $r): JsonResponse
    {
        $v = $r->user()->vendor;
        abort_unless($v !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        return response()->json([
            'success' => true,
            'data' => [
                'products' => $v->products()->count(),
                'services' => $v->services()->count(),
                'approved_products' => $v->products()->where('status', 'approved')->count(),
                'approved_services' => $v->services()->where('status', 'approved')->count(),
                'commission_total' => (float) CommissionEntry::where('vendor_id', $v->id)->sum('platform_amount'),
                'net_earnings' => (float) CommissionEntry::where('vendor_id', $v->id)->sum('vendor_amount'),
                'available_balance' => max(0, (float) (VendorWallet::where('vendor_id', $v->id)->value('balance') ?? 0)
                    - (float) WithdrawalRequest::where('vendor_id', $v->id)->whereIn('status', ['requested', 'pending_approval', 'approved_pending_provider'])->sum('amount')),
                'sales_total' => (float) DB::table('orders')
                    ->join('order_items', 'orders.id', '=', 'order_items.order_id')
                    ->where('order_items.vendor_id', $v->id)
                    ->whereNotIn('orders.status', ['cancelled'])
                    ->sum('order_items.line_total'),
            ],
        ]);
    }

    private function vendor($v): array
    {
        return [
            'id' => $v?->id,
            'store_name' => $v?->store_name,
            'store_description' => $v?->store_description,
            'legal_business_name' => $v?->legal_business_name,
            'business_type' => $v?->business_type,
            'commercial_registration_number' => $v?->commercial_registration_number,
            'tax_number' => $v?->tax_number,
            'city' => $v?->city,
            'street_address' => $v?->street_address,
            'covered_cities' => $v?->covered_cities ?? [],
            'working_hours' => $v?->working_hours ?? [],
            'support_email' => $v?->support_email,
            'support_phone' => $v?->support_phone,
            'whatsapp_phone' => $v?->whatsapp_phone,
            'website_url' => $v?->website_url,
            'logo_url' => $v?->logo_url,
            'banner_url' => $v?->banner_url,
            'offers_products' => (bool) ($v?->offers_products ?? true),
            'offers_services' => (bool) ($v?->offers_services ?? false),
            'status' => $v?->status,
            'onboarding_status' => $v?->onboarding_status ?? ($v?->status === 'active' ? 'active' : 'draft'),
            'completion_percentage' => (int) ($v?->completion_percentage ?? 100),
            'status_reason' => $v?->status_reason,
            'approved_at' => $v?->approved_at?->toIso8601String(),
        ];
    }
}
