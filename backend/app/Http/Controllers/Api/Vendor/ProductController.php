<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Http\Requests\VendorProductRequest;
use App\Http\Resources\VendorProductResource;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\InventoryStock;
use App\Models\Vendor;
use App\Services\VendorCategoryService;
use App\Services\VendorEligibilityService;
use App\Services\VendorInventoryService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;

class ProductController extends Controller
{
    public function __construct(
        private readonly VendorEligibilityService $eligibility,
        private readonly VendorInventoryService $inventory,
        private readonly VendorCategoryService $categories
    ) {
    }

    public function index(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor, Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يوجد متجر مرتبط بالحساب.');

        $query = Product::with(['category', 'variants'])->where('vendor_id', $vendor->id);

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }
        if ($request->filled('category_id')) {
            $query->where('category_id', $request->integer('category_id'));
        }
        if ($request->filled('stock_state')) {
            $state = $request->string('stock_state')->toString();
            if ($state === 'out_of_stock') {
                $query->whereRaw('CAST(stock_quantity AS SIGNED) - CAST(reserved_quantity AS SIGNED) <= 0');
            } elseif ($state === 'low_stock') {
                $query->whereRaw('CAST(stock_quantity AS SIGNED) - CAST(reserved_quantity AS SIGNED) > 0')
                    ->whereRaw('CAST(stock_quantity AS SIGNED) - CAST(reserved_quantity AS SIGNED) <= COALESCE(low_stock_threshold, 5)');
            } elseif ($state === 'in_stock') {
                $query->whereRaw('CAST(stock_quantity AS SIGNED) - CAST(reserved_quantity AS SIGNED) > COALESCE(low_stock_threshold, 5)');
            }
        }
        if ($request->filled('search')) {
            $term = trim($request->string('search')->toString());
            $query->where(function ($sub) use ($term): void {
                $sub->where('name', 'like', "%{$term}%")
                    ->orWhere('sku', 'like', "%{$term}%")
                    ->orWhere('barcode', 'like', "%{$term}%")
                    ->orWhere('brand', 'like', "%{$term}%");
            });
        }

        $sort = $request->string('sort', 'newest')->toString();
        match ($sort) {
            'price_asc' => $query->orderBy('price'),
            'price_desc' => $query->orderByDesc('price'),
            'stock_asc' => $query->orderBy('stock_quantity'),
            default => $query->latest(),
        };

        $page = $query->paginate(min($request->integer('per_page', 15), 50));

        return response()->json([
            'success' => true,
            'data' => VendorProductResource::collection($page->items())->resolve(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
            'stats' => $this->stats($vendor->id),
        ]);
    }

    public function store(VendorProductRequest $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, Response::HTTP_FORBIDDEN, 'يجب اعتماد متجر التاجر قبل إضافة المنتجات.');

        $data = $request->validated();
        [$categoryIds, $primaryCategoryId] = $this->categories->resolve($vendor, $data, 'product', (int) $data['category_id']);
        $data['category_id'] = $primaryCategoryId;

        unset($data['vendor_id']);
        $variants = $data['variants'] ?? null;
        unset($data['variants']);

        $product = \App\Support\InventoryTransaction::run(function () use ($vendor, $request, $data, $variants, $categoryIds, $primaryCategoryId): Product {
            // Lock before inserting child rows, avoiding shared-to-exclusive
            // vendor FK lock upgrades in concurrent first-product creation.
            Vendor::query()->whereKey($vendor->id)->lockForUpdate()->firstOrFail();
            $openingTotal = (int) $data['stock_quantity'];
            if (is_array($variants) && $variants !== [] && (
                collect($variants)->contains(static fn (array $variant): bool => isset($variant['id']))
                || (int) collect($variants)->sum('stock_quantity') !== $openingTotal
            )) {
                throw ValidationException::withMessages(['variants' => 'يجب أن يساوي رصيد المنتج مجموع أرصدة الخيارات الجديدة، دون معرّفات قديمة.']);
            }
            // Start new records at zero, then register explicit opening stock
            // movements; this path is separate from legacy reconciliation.
            $data['stock_quantity'] = 0;
            $product = $vendor->products()->create($data + [
                'status' => 'pending',
                'currency' => $data['currency'] ?? 'SAR',
                'unit' => $data['unit'] ?? 'piece',
                'low_stock_threshold' => $data['low_stock_threshold'] ?? 5,
            ]);
            if (is_array($variants) && $variants !== []) {
                foreach ($variants as $row) {
                    $opening = (int) $row['stock_quantity'];
                    $row['stock_quantity'] = 0;
                    $variant = $product->variants()->create($row);
                    $this->inventory->adjustStock(
                        vendor: $vendor, productId: $product->id, movementType: 'adjustment',
                        quantity: $opening, reason: 'رصيد افتتاحي لخيار المنتج',
                        actorUserId: (int) $request->user()->id, variantId: $variant->id,
                    );
                }
            } else {
                $this->inventory->adjustStock(
                    vendor: $vendor, productId: $product->id, movementType: 'adjustment',
                    quantity: $openingTotal, reason: 'رصيد افتتاحي عند إنشاء المنتج',
                    actorUserId: (int) $request->user()->id,
                );
            }
            $product->syncCategories($categoryIds, $primaryCategoryId);
            return $product->fresh();
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال المنتج للمراجعة.',
            'data' => (new VendorProductResource($product->load(['category', 'variants', 'inventoryStocks.location'])))->resolve(),
        ], Response::HTTP_CREATED);
    }

    public function show(Request $request, Product $product): JsonResponse
    {
        $this->owned($request, $product);

        return response()->json([
            'success' => true,
            'data' => (new VendorProductResource($product->load(['category', 'variants', 'inventoryStocks.location'])))->resolve(),
        ]);
    }

    public function update(VendorProductRequest $request, Product $product): JsonResponse
    {
        $this->owned($request, $product);
        $vendor = $request->user()->vendor;
        $data = $request->validated();
        [$categoryIds, $primaryCategoryId] = $this->categories->resolve($vendor, $data, 'product', (int) $data['category_id']);
        $data['category_id'] = $primaryCategoryId;

        unset($data['vendor_id']);
        $variants = $data['variants'] ?? null;
        unset($data['variants']);

        \App\Support\InventoryTransaction::run(function () use ($vendor, $request, $product, $data, $variants, $categoryIds, $primaryCategoryId): void {
            // Keep the old balance until the inventory service has recorded the
            // difference; writing the requested stock first makes the delta zero.
            $lockedProduct = Product::query()->where('vendor_id', $vendor->id)->lockForUpdate()->findOrFail($product->id);
            $oldStock = (int) $lockedProduct->stock_quantity;
            $newStock = (int) $data['stock_quantity'];
            unset($data['stock_quantity']);
            $lockedProduct->update($data + [
                'status' => 'pending',
                'status_reason' => null,
                'approved_at' => null,
            ]);
            $lockedProduct->syncCategories($categoryIds, $primaryCategoryId);
            $existingVariants = $lockedProduct->variants()->orderBy('id')->lockForUpdate()->get();
            if (is_array($variants)) {
                $this->syncVariants($vendor, $lockedProduct, $existingVariants, $variants, $newStock, (int) $request->user()->id);
            } elseif ($existingVariants->isNotEmpty()) {
                if ($oldStock !== $newStock) {
                    throw ValidationException::withMessages(['stock_quantity' => 'عدّل أرصدة خيارات المنتج كلّاً على حدة.']);
                }
            } elseif ($oldStock !== $newStock) {
                $this->inventory->adjustStock(
                    vendor: $vendor,
                    productId: $lockedProduct->id,
                    movementType: 'adjustment',
                    quantity: $newStock,
                    reason: 'تحديث الرصيد من شاشة تعديل المنتج',
                    actorUserId: (int) $request->user()->id
                );
            }
        });

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ المنتج وإرساله للمراجعة.',
            'data' => (new VendorProductResource($product->fresh()->load(['category', 'variants', 'inventoryStocks.location'])))->resolve(),
        ]);
    }

    public function duplicate(Request $request, Product $product): JsonResponse
    {
        $this->owned($request, $product);
        $vendor = $request->user()->vendor;
        $product->load('variants');

        $copy = \App\Support\InventoryTransaction::run(function () use ($vendor, $product): Product {
            $replica = $product->replicate(['status', 'status_reason', 'approved_at', 'suspended_at', 'rating', 'reviews_count', 'reserved_quantity']);
            $replica->vendor_id = $vendor->id;
            $replica->name = $product->name . ' (نسخة)';
            $replica->sku = $product->sku ? ($product->sku . '-COPY-' . random_int(10, 99)) : null;
            $replica->status = 'pending';
            $replica->stock_quantity = 0;
            $replica->reserved_quantity = 0;
            $replica->rating = 0;
            $replica->reviews_count = 0;
            $replica->save();

            foreach ($product->variants as $variant) {
                $replica->variants()->create([
                    'name' => $variant->name,
                    'value' => $variant->value,
                    'sku' => $variant->sku ? ($variant->sku . '-COPY') : null,
                    'price' => $variant->price,
                    'stock_quantity' => 0,
                    'image_url' => $variant->image_url,
                    'is_active' => $variant->is_active,
                ]);
            }

            return $replica;
        });

        return response()->json([
            'success' => true,
            'message' => 'تم نسخ المنتج كمسودة جديدة للمراجعة.',
            'data' => (new VendorProductResource($copy->load(['category', 'variants'])))->resolve(),
        ], Response::HTTP_CREATED);
    }

    public function destroy(Request $request, Product $product): JsonResponse
    {
        $this->owned($request, $product);
        \App\Support\InventoryTransaction::run(function () use ($request, $product): void {
            $locked = Product::query()->where('vendor_id', $request->user()->vendor->id)->lockForUpdate()->findOrFail($product->id);
            abort_if($locked->status === 'approved', Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن حذف منتج معتمد؛ استخدم الإخفاء.');
            $hasOrderEvidence = \App\Models\OrderItem::query()->where('product_id', $locked->id)->exists();
            $hasAllocatedEvidence = \App\Models\OrderItemStockAllocation::query()
                ->whereHas('stock', fn ($query) => $query->where('product_id', $locked->id))->exists();
            $hasPhysicalStock = InventoryStock::query()->where('product_id', $locked->id)
                ->where(fn ($query) => $query->where('available_quantity', '!=', 0)
                    ->orWhere('reserved_quantity', '!=', 0)->orWhere('damaged_quantity', '!=', 0))->exists();
            abort_if($hasOrderEvidence || $hasAllocatedEvidence || $hasPhysicalStock
                || (int) $locked->stock_quantity !== 0 || (int) $locked->reserved_quantity !== 0,
                Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن حذف منتج له رصيد أو سجل طلبات؛ أخفه وراجع الأرشفة.');
            $locked->delete();
        });

        return response()->json(['success' => true, 'message' => 'تم حذف المنتج.']);
    }

    public function visibility(Request $request, Product $product): JsonResponse
    {
        $this->owned($request, $product);
        $data = $request->validate(['status' => ['required', 'in:approved,hidden']]);
        abort_unless($product->status === 'approved' || ($product->status === 'hidden' && $data['status'] === 'approved'), Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن تغيير حالة المنتج بهذه الطريقة.');
        $product->update([
            'status' => $data['status'],
            'visibility' => $data['status'] === 'hidden' ? 'hidden' : 'visible',
        ]);

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث ظهور المنتج.',
            'data' => (new VendorProductResource($product->fresh()->load(['category', 'variants'])))->resolve(),
        ]);
    }

    /** Preserve variant IDs and historical stock references; never delete/recreate. */
    private function syncVariants(Vendor $vendor, Product $product, \Illuminate\Support\Collection $existing, array $rows, int $requestedTotal, int $actorId): void
    {
        if ($existing->isEmpty() && $rows === []) {
            if ((int) $product->stock_quantity !== $requestedTotal) {
                $this->inventory->adjustStock($vendor, $product->id, 'adjustment', $requestedTotal,
                    'تحديث الرصيد من شاشة تعديل المنتج', actorUserId: $actorId);
            }
            return;
        }
        if ($existing->isEmpty() && ((int) $product->stock_quantity !== 0 || (int) $product->reserved_quantity !== 0
            || InventoryStock::query()->where('product_id', $product->id)->whereNull('product_variant_id')
                ->where(fn ($q) => $q->where('available_quantity', '!=', 0)->orWhere('reserved_quantity', '!=', 0)->orWhere('damaged_quantity', '!=', 0))->exists())) {
            throw ValidationException::withMessages(['variants' => 'يلزم تسوية رصيد المنتج الأساسي قبل إضافة خيارات مخزنية.']);
        }
        if ($existing->isNotEmpty() && ((int) $existing->sum('stock_quantity') !== (int) $product->stock_quantity
            || (int) $existing->sum('reserved_quantity') !== (int) $product->reserved_quantity)) {
            throw ValidationException::withMessages(['variants' => 'أرصدة المنتج وخياراته تحتاج مراجعة قبل التعديل.']);
        }
        if ((int) collect($rows)->sum('stock_quantity') !== $requestedTotal) {
            throw ValidationException::withMessages(['stock_quantity' => 'يجب أن يساوي رصيد المنتج مجموع أرصدة الخيارات.']);
        }

        $plans = [];
        $seen = [];
        $names = [];
        foreach ($rows as $row) {
            $key = mb_strtolower(trim((string) $row['name'])) . "\0" . mb_strtolower(trim((string) $row['value']));
            if (isset($names[$key])) throw ValidationException::withMessages(['variants' => 'خيارات المنتج مكررة أو ملتبسة.']);
            $names[$key] = true;
            $match = null;
            if (isset($row['id'])) {
                $match = $existing->firstWhere('id', (int) $row['id']);
                if ($match === null) throw ValidationException::withMessages(['variants' => 'خيار المنتج غير موجود أو لا يخص المنتج.']);
            } else {
                $sku = trim((string) ($row['sku'] ?? ''));
                $matches = $sku === '' ? collect() : $existing->filter(static fn (ProductVariant $v): bool => (string) $v->sku === $sku);
                if ($matches->isEmpty()) {
                    $matches = $existing->filter(static fn (ProductVariant $v): bool => $v->name === $row['name'] && $v->value === $row['value']);
                }
                if ($matches->count() > 1) throw ValidationException::withMessages(['variants' => 'الخيار ملتبس؛ أرسل معرّفه الأصلي.']);
                $match = $matches->first();
            }
            if ($match !== null) {
                if (isset($seen[$match->id])) throw ValidationException::withMessages(['variants' => 'لا يمكن تحديث الخيار نفسه مرتين.']);
                $seen[$match->id] = true;
            }
            $plans[] = [$match, $row];
        }
        foreach ($existing as $variant) {
            if (!isset($seen[$variant->id]) && ((int) $variant->stock_quantity !== 0 || (int) $variant->reserved_quantity !== 0)) {
                throw ValidationException::withMessages(['variants' => 'لا يمكن إزالة خيار ذي رصيد أو حجوزات؛ سوِّ الرصيد أولاً.']);
            }
        }
        foreach ($plans as [$variant, $row]) {
            $target = (int) $row['stock_quantity'];
            unset($row['id'], $row['stock_quantity']);
            if ($variant === null) {
                $variant = $product->variants()->create($row + ['stock_quantity' => 0]);
                $old = 0;
            } else {
                $old = (int) $variant->stock_quantity;
                $variant->update($row);
            }
            if ($old !== $target || !$variant->exists || !InventoryStock::query()->where('product_variant_id', $variant->id)->exists()) {
                if ($old !== 0) {
                    $stocks = InventoryStock::query()->where('product_id', $product->id)->where('product_variant_id', $variant->id)->lockForUpdate()->get();
                    if ((int) $stocks->sum('available_quantity') !== $old
                        || (int) $stocks->sum('reserved_quantity') !== (int) $variant->reserved_quantity
                        || $stocks->groupBy('location_id')->contains(static fn ($group): bool => $group->count() !== 1)) {
                        throw ValidationException::withMessages(['variants' => 'رصيد مواقع الخيار يحتاج مراجعة قبل تغييره.']);
                    }
                }
                $this->inventory->adjustStock($vendor, $product->id, 'adjustment', $target,
                    'تحديث رصيد خيار المنتج', actorUserId: $actorId, variantId: $variant->id);
            }
        }
        foreach ($existing as $variant) {
            if (!isset($seen[$variant->id])) $variant->update(['is_active' => false]);
        }
        if ((int) $product->fresh()->stock_quantity !== $requestedTotal) {
            throw ValidationException::withMessages(['stock_quantity' => 'تعذرت مطابقة رصيد المنتج مع الخيارات.']);
        }
    }

    private function owned(Request $request, Product $product): void
    {
        abort_unless($request->user()->vendor?->id === $product->vendor_id, Response::HTTP_NOT_FOUND, 'المنتج غير موجود.');
    }

    private function stats(int $vendorId): array
    {
        $products = Product::where('vendor_id', $vendorId)->get(['id', 'status', 'stock_quantity', 'reserved_quantity', 'low_stock_threshold']);

        return [
            'total' => $products->count(),
            'pending' => $products->where('status', 'pending')->count(),
            'approved' => $products->where('status', 'approved')->count(),
            'rejected' => $products->where('status', 'rejected')->count(),
            'hidden' => $products->where('status', 'hidden')->count(),
            'low_stock' => $products->filter(fn (Product $p): bool => $p->isLowStock())->count(),
            'out_of_stock' => $products->filter(fn (Product $p): bool => $p->isOutOfStock())->count(),
        ];
    }
}
