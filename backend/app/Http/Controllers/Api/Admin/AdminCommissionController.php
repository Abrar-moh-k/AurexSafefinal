<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminCommissionEntryResource;
use App\Http\Resources\AdminCommissionRuleResource;
use App\Models\CommissionEntry;
use App\Models\CommissionRule;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminCommissionController extends Controller
{
    public function rules(Request $request): JsonResponse
    {
        $filters = $request->validate(['search' => ['nullable', 'string', 'max:120'], 'status' => ['nullable', 'in:active,inactive'], 'per_page' => ['nullable', 'integer', 'min:1', 'max:100']]);
        $query = CommissionRule::query()->with(['category:id,name', 'vendor:id,store_name'])->when(!empty($filters['search']), fn ($builder) => $builder->where('name', 'like', '%' . trim($filters['search']) . '%'))->when(!empty($filters['status']), fn ($builder) => $builder->where('status', $filters['status']))->latest(); $page = $query->paginate((int) ($filters['per_page'] ?? 20))->withQueryString();
        return response()->json(['success' => true, 'data' => AdminCommissionRuleResource::collection($page->items()), 'meta' => ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'per_page' => $page->perPage(), 'total' => $page->total()]]);
    }

    public function storeRule(Request $request, ActivityLogger $logger): JsonResponse
    {
        $data = $this->validatedRule($request);
        $data['created_by'] = $request->user()?->id;
        $rule = CommissionRule::create($data);
        $logger->record($request, 'commission_rule_created', $rule, 'تم إنشاء قاعدة عمولة', ['product_rate' => $rule->product_rate, 'service_rate' => $rule->service_rate]);
        return response()->json(['success' => true, 'data' => new AdminCommissionRuleResource($rule->load(['category:id,name', 'vendor:id,store_name'])), 'message' => 'تم إنشاء قاعدة العمولة.'], 201);
    }

    public function updateRule(Request $request, CommissionRule $commissionRule, ActivityLogger $logger): JsonResponse
    {
        $old = $commissionRule->only(['name', 'product_rate', 'service_rate', 'status', 'effective_from', 'effective_to']);
        $commissionRule->update($this->validatedRule($request, true));
        $logger->record($request, 'commission_rule_updated', $commissionRule, 'تم تعديل قاعدة عمولة', ['old' => $old, 'new' => $commissionRule->only(array_keys($old))]);
        return response()->json(['success' => true, 'data' => new AdminCommissionRuleResource($commissionRule->fresh()->load(['category:id,name', 'vendor:id,store_name'])), 'message' => 'تم تحديث قاعدة العمولة.']);
    }

    public function entries(Request $request): JsonResponse
    {
        $filters = $request->validate(['status' => ['nullable', 'in:pending,confirmed,paid,reversed'], 'vendor_id' => ['nullable', 'integer'], 'per_page' => ['nullable', 'integer', 'min:1', 'max:100']]);
        $query = CommissionEntry::query()->with('vendor:id,store_name')->when(!empty($filters['status']), fn ($builder) => $builder->where('status', $filters['status']))->when(!empty($filters['vendor_id']), fn ($builder) => $builder->where('vendor_id', $filters['vendor_id']))->latest(); $page = $query->paginate((int) ($filters['per_page'] ?? 20))->withQueryString();
        $statsQuery = CommissionEntry::query()->when(!empty($filters['status']), fn ($builder) => $builder->where('status', $filters['status']))->when(!empty($filters['vendor_id']), fn ($builder) => $builder->where('vendor_id', $filters['vendor_id']));
        return response()->json(['success' => true, 'data' => AdminCommissionEntryResource::collection($page->items()), 'meta' => ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'per_page' => $page->perPage(), 'total' => $page->total()], 'stats' => ['gross_amount' => (float) (clone $statsQuery)->sum('gross_amount'), 'platform_amount' => (float) (clone $statsQuery)->sum('platform_amount'), 'vendor_amount' => (float) (clone $statsQuery)->sum('vendor_amount'), 'pending' => (clone $statsQuery)->where('status', 'pending')->count()]]);
    }

    private function validatedRule(Request $request, bool $partial = false): array
    {
        return $request->validate(['name' => [$partial ? 'sometimes' : 'required', 'string', 'max:160'], 'scope_type' => [$partial ? 'sometimes' : 'required', 'in:global,category,vendor'], 'category_id' => ['nullable', 'integer', 'exists:categories,id'], 'vendor_id' => ['nullable', 'integer', 'exists:vendors,id'], 'product_rate' => [$partial ? 'sometimes' : 'required', 'numeric', 'min:0', 'max:100'], 'service_rate' => [$partial ? 'sometimes' : 'required', 'numeric', 'min:0', 'max:100'], 'status' => ['nullable', 'in:active,inactive'], 'effective_from' => ['nullable', 'date'], 'effective_to' => ['nullable', 'date', 'after_or_equal:effective_from']]);
    }
}
