<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Banner;
use App\Models\Coupon;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminMarketingController extends Controller
{
    public function coupons(Request $request): JsonResponse
    {
        $query = Coupon::query()->latest()->when($request->filled('status'), fn ($q) => $q->where('status', $request->string('status')))->when($request->filled('search'), fn ($q) => $q->where('code', 'like', '%' . trim($request->string('search')) . '%'));
        $page = $query->paginate(min((int) $request->input('per_page', 20), 100))->withQueryString();
        return response()->json(['success' => true, 'data' => $page->items(), 'meta' => ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'per_page' => $page->perPage(), 'total' => $page->total()]]);
    }
    public function storeCoupon(Request $request, ActivityLogger $logger): JsonResponse
    {
        $data = $request->validate(['code' => ['required', 'string', 'max:60', 'unique:coupons,code'], 'discount_type' => ['required', 'in:percentage,fixed'], 'discount_value' => ['required', 'numeric', 'min:0'], 'minimum_order_amount' => ['nullable', 'numeric', 'min:0'], 'usage_limit' => ['nullable', 'integer', 'min:1'], 'starts_at' => ['nullable', 'date'], 'ends_at' => ['nullable', 'date', 'after_or_equal:starts_at'], 'status' => ['nullable', 'in:active,inactive,draft']]); $data['created_by'] = $request->user()?->id; $coupon = Coupon::create($data); $logger->record($request, 'coupon_created', $coupon, 'تم إنشاء كوبون'); return response()->json(['success' => true, 'data' => $coupon, 'message' => 'تم إنشاء الكوبون.'], 201);
    }
    public function updateCoupon(Request $request, Coupon $coupon, ActivityLogger $logger): JsonResponse
    {
        $data = $request->validate(['discount_type' => ['sometimes', 'in:percentage,fixed'], 'discount_value' => ['sometimes', 'numeric', 'min:0'], 'minimum_order_amount' => ['nullable', 'numeric', 'min:0'], 'usage_limit' => ['nullable', 'integer', 'min:1'], 'starts_at' => ['nullable', 'date'], 'ends_at' => ['nullable', 'date', 'after_or_equal:starts_at'], 'status' => ['sometimes', 'in:active,inactive,draft']]); $old = $coupon->only(array_keys($data)); $coupon->update($data); $logger->record($request, 'coupon_updated', $coupon, 'تم تعديل كوبون', ['old' => $old, 'new' => $coupon->only(array_keys($data))]); return response()->json(['success' => true, 'data' => $coupon->fresh(), 'message' => 'تم تحديث الكوبون.']);
    }
    public function banners(Request $request): JsonResponse
    {
        $query = Banner::query()->latest('sort_order')->when($request->filled('status'), fn ($q) => $q->where('status', $request->string('status')))->when($request->filled('search'), fn ($q) => $q->where('title', 'like', '%' . trim($request->string('search')) . '%')); $page = $query->paginate(min((int) $request->input('per_page', 20), 100))->withQueryString(); return response()->json(['success' => true, 'data' => $page->items(), 'meta' => ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'per_page' => $page->perPage(), 'total' => $page->total()] ]);
    }
    public function storeBanner(Request $request, ActivityLogger $logger): JsonResponse
    {
        $data = $request->validate(['title' => ['required', 'string', 'max:180'], 'description' => ['nullable', 'string'], 'image_url' => ['required', 'url', 'max:500'], 'target_type' => ['nullable', 'in:none,product,service,category,url'], 'target_value' => ['nullable', 'string', 'max:180'], 'sort_order' => ['nullable', 'integer', 'min:0'], 'starts_at' => ['nullable', 'date'], 'ends_at' => ['nullable', 'date', 'after_or_equal:starts_at'], 'status' => ['nullable', 'in:draft,active,inactive']]); $data['created_by'] = $request->user()?->id; $banner = Banner::create($data); $logger->record($request, 'banner_created', $banner, 'تم إنشاء بانر'); return response()->json(['success' => true, 'data' => $banner, 'message' => 'تم إنشاء البانر.'], 201);
    }
    public function updateBanner(Request $request, Banner $banner, ActivityLogger $logger): JsonResponse
    {
        $data = $request->validate(['title' => ['sometimes', 'string', 'max:180'], 'description' => ['nullable', 'string'], 'image_url' => ['sometimes', 'url', 'max:500'], 'target_type' => ['sometimes', 'in:none,product,service,category,url'], 'target_value' => ['nullable', 'string', 'max:180'], 'sort_order' => ['nullable', 'integer', 'min:0'], 'starts_at' => ['nullable', 'date'], 'ends_at' => ['nullable', 'date', 'after_or_equal:starts_at'], 'status' => ['sometimes', 'in:draft,active,inactive']]); $old = $banner->only(array_keys($data)); $banner->update($data); $logger->record($request, 'banner_updated', $banner, 'تم تعديل بانر', ['old' => $old, 'new' => $banner->only(array_keys($data))]); return response()->json(['success' => true, 'data' => $banner->fresh(), 'message' => 'تم تحديث البانر.']);
    }
}
