<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminProductResource;
use App\Models\Product;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class AdminProductController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Product::query()->with(['vendor.user', 'category', 'variants']);
        $this->filter($request, $query);
        $perPage = min(max($request->integer('per_page', 15), 1), 100);
        $paginator = $query->latest()->paginate($perPage)->withQueryString();
        return response()->json(['success' => true, 'data' => AdminProductResource::collection($paginator)->resolve(), 'meta' => $this->meta($paginator), 'stats' => $this->stats()]);
    }

    public function show(Product $product): JsonResponse
    {
        return response()->json(['success' => true, 'data' => (new AdminProductResource($product->load(['vendor.user', 'category', 'variants'])))->resolve()]);
    }

    public function approve(Request $request, Product $product, ActivityLogger $activityLogger): JsonResponse
    {
        if ($product->vendor?->status !== 'active' || $product->vendor?->user?->status !== 'active') return response()->json(['success' => false, 'message' => 'لا يمكن اعتماد منتج لتاجر غير معتمد ونشط.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        DB::transaction(function () use ($request, $product, $activityLogger): void {
            $product->update(['status' => 'approved', 'status_reason' => null, 'approved_at' => now(), 'suspended_at' => null]);
            $activityLogger->record($request, 'admin.product.approved', $product, 'تم اعتماد المنتج.');
            $this->notifyVendor($product, 'تم اعتماد المنتج', 'تم اعتماد منتجك وأصبح ظاهرًا للعملاء.');
        });
        return $this->result($product, 'تم اعتماد المنتج.');
    }

    public function reject(Request $request, Product $product, ActivityLogger $activityLogger): JsonResponse
    {
        return $this->setStatus($request, $product, 'rejected', $activityLogger, true);
    }

    public function suspend(Request $request, Product $product, ActivityLogger $activityLogger): JsonResponse
    {
        return $this->setStatus($request, $product, 'suspended', $activityLogger, true);
    }

    public function reactivate(Request $request, Product $product, ActivityLogger $activityLogger): JsonResponse
    {
        if ($product->vendor?->status !== 'active' || $product->vendor?->user?->status !== 'active') return response()->json(['success' => false, 'message' => 'لا يمكن إعادة تفعيل منتج لتاجر غير معتمد ونشط.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        $product->update(['status' => 'approved', 'status_reason' => null, 'suspended_at' => null, 'approved_at' => $product->approved_at ?? now()]);
        $activityLogger->record($request, 'admin.product.reactivated', $product, 'تمت إعادة تفعيل المنتج.');
        return $this->result($product, 'تمت إعادة تفعيل المنتج.');
    }

    private function setStatus(Request $request, Product $product, string $status, ActivityLogger $activityLogger, bool $requiresReason): JsonResponse
    {
        $data = $request->validate(['reason' => $requiresReason ? ['required', 'string', 'min:3', 'max:1000'] : ['nullable', 'string', 'max:1000']]);
        $product->update(['status' => $status, 'status_reason' => $data['reason'] ?? null, 'suspended_at' => $status === 'suspended' ? now() : null]);
        $activityLogger->record($request, 'admin.product.' . $status, $product, 'تم تغيير حالة المنتج.', ['reason' => $data['reason'] ?? null]);
        $this->notifyVendor($product, $status === 'rejected' ? 'تم رفض المنتج' : 'تم إيقاف المنتج', $data['reason'] ?? 'تم تغيير حالة المنتج من الإدارة.');
        return $this->result($product, $status === 'rejected' ? 'تم رفض المنتج.' : 'تم إيقاف المنتج.');
    }

    private function notifyVendor(Product $product, string $title, string $body): void
    {
        if ($product->vendor_id === null) return;
        DB::table('vendor_notifications')->insert(['vendor_id' => $product->vendor_id, 'title' => $title, 'body' => $body, 'type' => 'product', 'read_at' => null, 'created_at' => now(), 'updated_at' => now()]);
    }

    private function result(Product $product, string $message): JsonResponse
    {
        return response()->json(['success' => true, 'message' => $message, 'data' => (new AdminProductResource($product->fresh()->load(['vendor.user', 'category'])))->resolve()]);
    }

    private function filter(Request $request, $query): void
    {
        $search = trim($request->string('search')->toString());
        if ($search !== '') $query->where(static fn ($builder) => $builder->where('name', 'like', '%' . $search . '%')->orWhere('sku', 'like', '%' . $search . '%')->orWhereHas('vendor', static fn ($vendor) => $vendor->where('store_name', 'like', '%' . $search . '%')));
        if ($request->filled('status')) $query->where('status', $request->string('status')->toString());
        if ($request->filled('category_id')) $query->where('category_id', $request->integer('category_id'));
        if ($request->filled('vendor_id')) $query->where('vendor_id', $request->integer('vendor_id'));
    }

    private function stats(): array
    {
        return ['total' => Product::query()->count(), 'pending' => Product::query()->where('status', 'pending')->count(), 'approved' => Product::query()->where('status', 'approved')->count(), 'rejected' => Product::query()->where('status', 'rejected')->count(), 'suspended' => Product::query()->where('status', 'suspended')->count()];
    }

    private function meta($paginator): array
    {
        return ['current_page' => $paginator->currentPage(), 'last_page' => $paginator->lastPage(), 'per_page' => $paginator->perPage(), 'total' => $paginator->total()];
    }
}
