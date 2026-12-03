<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Http\Resources\VendorProductResource;
use App\Models\InventoryLocation;
use App\Models\InventoryMovement;
use App\Models\Product;
use App\Services\VendorInventoryService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

class InventoryController extends Controller
{
    public function __construct(
        private readonly VendorInventoryService $inventoryService
    ) {
    }

    public function index(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $this->inventoryService->ensureDefaultLocation($vendor);

        $query = Product::query()
            ->with(['category', 'variants', 'inventoryStocks.location'])
            ->where('vendor_id', $vendor->id);

        if ($request->filled('search')) {
            $term = trim($request->string('search')->toString());
            $query->where(function ($sub) use ($term): void {
                $sub->where('name', 'like', "%{$term}%")
                    ->orWhere('sku', 'like', "%{$term}%")
                    ->orWhere('barcode', 'like', "%{$term}%");
            });
        }

        if ($request->filled('stock_filter')) {
            $filter = $request->string('stock_filter')->toString();
            if ($filter === 'out_of_stock') {
                $query->whereRaw('CAST(stock_quantity AS SIGNED) - CAST(reserved_quantity AS SIGNED) <= 0');
            } elseif ($filter === 'low_stock') {
                $query->whereRaw('CAST(stock_quantity AS SIGNED) - CAST(reserved_quantity AS SIGNED) > 0')
                    ->whereRaw('CAST(stock_quantity AS SIGNED) - CAST(reserved_quantity AS SIGNED) <= COALESCE(low_stock_threshold, 5)');
            } elseif ($filter === 'reserved') {
                $query->where('reserved_quantity', '>', 0);
            }
        }

        $page = $query->latest('updated_at')->paginate(min($request->integer('per_page', 20), 50));

        $allProducts = Product::query()->where('vendor_id', $vendor->id)->get([
            'id',
            'price',
            'stock_quantity',
            'reserved_quantity',
            'low_stock_threshold',
        ]);

        $lowStockCount = $allProducts->filter(fn (Product $p): bool => $p->isLowStock())->count();
        $outOfStockCount = $allProducts->filter(fn (Product $p): bool => $p->isOutOfStock())->count();
        $totalUnits = (int) $allProducts->sum('stock_quantity');
        $reservedUnits = (int) $allProducts->sum('reserved_quantity');
        $inventoryValuation = round((float) $allProducts->sum(fn (Product $p): float => ((float) $p->price) * ((int) $p->stock_quantity)), 2);

        return response()->json([
            'success' => true,
            'data' => VendorProductResource::collection($page->items())->resolve(),
            'locations' => InventoryLocation::query()
                ->where('vendor_id', $vendor->id)
                ->orderByDesc('is_default')
                ->get(),
            'stats' => [
                'total_skus' => $allProducts->count(),
                'total_units' => $totalUnits,
                'reserved_units' => $reservedUnits,
                'available_units' => max(0, $totalUnits - $reservedUnits),
                'low_stock_count' => $lowStockCount,
                'out_of_stock_count' => $outOfStockCount,
                'inventory_valuation' => $inventoryValuation,
            ],
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function locations(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');
        $this->inventoryService->ensureDefaultLocation($vendor);

        return response()->json([
            'success' => true,
            'data' => InventoryLocation::query()
                ->where('vendor_id', $vendor->id)
                ->orderByDesc('is_default')
                ->get(),
        ]);
    }

    public function storeLocation(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        // The existing Vendor warehouse dialog predates the generic location
        // type field; its operation is specifically to create a warehouse.
        $request->mergeIfMissing(['type' => 'warehouse']);
        $data = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:140'],
            'code' => ['required', 'string', 'min:2', 'max:40', Rule::unique('inventory_locations', 'code')->where('vendor_id', $vendor->id)],
            'type' => ['required', 'in:warehouse,branch,showroom'],
            'city' => ['required', 'string', 'max:100'],
            'address' => ['nullable', 'string', 'max:300'],
            'contact_phone' => ['nullable', 'string', 'max:40'],
            'is_default' => ['nullable', 'boolean'],
        ]);

        $location = \App\Support\InventoryTransaction::run(function () use ($vendor, $data): InventoryLocation {
            \App\Models\Vendor::query()->whereKey($vendor->id)->lockForUpdate()->firstOrFail();
            if (!empty($data['is_default'])) {
                InventoryLocation::query()->where('vendor_id', $vendor->id)->update(['is_default' => false]);
            }
            return InventoryLocation::create([
                'vendor_id' => $vendor->id,
                'name' => trim($data['name']),
                'code' => strtoupper(trim($data['code'])),
                'type' => $data['type'],
                'city' => trim($data['city']),
                'address' => $data['address'] ?? null,
                'contact_phone' => $data['contact_phone'] ?? null,
                'is_default' => (bool) ($data['is_default'] ?? false),
                'is_active' => true,
            ]);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إضافة موقع المخزون بنجاح.',
            'data' => $location,
        ], Response::HTTP_CREATED);
    }

    public function updateLocation(Request $request, InventoryLocation $location): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null && (int) $location->vendor_id === (int) $vendor->id, 404, 'الموقع غير موجود.');

        $data = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:140'],
            'type' => ['required', 'in:warehouse,branch,showroom'],
            'city' => ['required', 'string', 'max:100'],
            'address' => ['nullable', 'string', 'max:300'],
            'contact_phone' => ['nullable', 'string', 'max:40'],
            'is_default' => ['nullable', 'boolean'],
            'is_active' => ['nullable', 'boolean'],
        ]);

        \App\Support\InventoryTransaction::run(function () use ($vendor, $location, $data): void {
            // Serialize all default changes with default creation for this vendor.
            \App\Models\Vendor::query()->whereKey($vendor->id)->lockForUpdate()->firstOrFail();
            $fresh = InventoryLocation::query()->where('vendor_id', $vendor->id)->lockForUpdate()->findOrFail($location->id);
            if (!empty($data['is_default'])) {
                InventoryLocation::query()->where('vendor_id', $vendor->id)->update(['is_default' => false]);
            }
            $fresh->update($data);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث بيانات المستودع / الفرع.',
            'data' => $location->fresh(),
        ]);
    }

    public function movements(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $query = InventoryMovement::query()
            ->with(['product:id,name,sku', 'variant:id,name,value', 'location:id,name,code', 'targetLocation:id,name,code'])
            ->where('vendor_id', $vendor->id)
            ->latest('id');

        if ($request->filled('product_id')) {
            $query->where('product_id', $request->integer('product_id'));
        }
        if ($request->filled('movement_type')) {
            $query->where('movement_type', $request->string('movement_type')->toString());
        }

        $page = $query->paginate(min($request->integer('per_page', 25), 50));

        return response()->json([
            'success' => true,
            'data' => collect($page->items())->map(static fn (InventoryMovement $m): array => [
                'id' => $m->id,
                'product_id' => $m->product_id,
                'product_name' => $m->product?->name,
                'sku' => $m->product?->sku,
                'variant_label' => $m->variant ? ($m->variant->name . ': ' . $m->variant->value) : null,
                'location_name' => $m->location?->name,
                'target_location_name' => $m->targetLocation?->name,
                'movement_type' => $m->movement_type,
                'quantity_change' => (int) $m->quantity_change,
                'quantity_delta' => (int) $m->quantity_change,
                'quantity_before' => (int) $m->quantity_before,
                'quantity_after' => (int) $m->quantity_after,
                'reason' => $m->reason,
                'notes' => $m->notes,
                'reference_type' => $m->reference_type,
                'reference_id' => $m->reference_id,
                'created_at' => $m->created_at?->toIso8601String(),
            ])->values()->all(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function adjust(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        // Vendor Flutter sends a signed delta and three historical movement
        // names. Retain both contracts, but reject contradictory/unsafe signs.
        if ($request->has('delta')) {
            if ($request->has('quantity')) {
                throw \Illuminate\Validation\ValidationException::withMessages(['delta' => 'أرسل كمية واحدة فقط، لا قيمة فرق وكمية معًا.']);
            }
            $legacy = $request->validate([
                'delta' => ['required', 'integer', 'between:-1000000,1000000', 'not_in:0'],
                'movement_type' => ['required', Rule::in(['restock', 'manual_adjustment', 'damage_writeoff'])],
            ]);
            $delta = (int) $legacy['delta'];
            if (($legacy['movement_type'] === 'restock' && $delta < 0)
                || ($legacy['movement_type'] === 'damage_writeoff' && $delta > 0)) {
                throw \Illuminate\Validation\ValidationException::withMessages(['delta' => 'إشارة الكمية لا تناسب نوع الحركة.']);
            }
            $request->merge(['quantity' => $legacy['movement_type'] === 'manual_adjustment' ? $delta : abs($delta)]);
        } elseif ($request->input('movement_type') === 'manual_adjustment') {
            throw \Illuminate\Validation\ValidationException::withMessages(['delta' => 'فرق الجرد مطلوب.']);
        }

        $data = $request->validate([
            'product_id' => ['required', 'integer'],
            'product_variant_id' => ['nullable', 'integer'],
            'location_id' => ['nullable', 'integer'],
            'target_location_id' => ['nullable', 'integer'],
            'movement_type' => ['required', Rule::in(['inbound', 'outbound', 'adjustment', 'damaged', 'expired_safety_item', 'transfer', 'restock', 'manual_adjustment', 'damage_writeoff'])],
            'quantity' => $request->input('movement_type') === 'manual_adjustment'
                ? ['required', 'integer', 'between:-1000000,1000000', 'not_in:0']
                : ['required', 'integer', 'min:0', 'max:1000000'],
            'reason' => ['required', 'string', 'min:3', 'max:255'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ]);

        $movement = $this->inventoryService->adjustStock(
            vendor: $vendor,
            productId: (int) $data['product_id'],
            movementType: $data['movement_type'],
            quantity: (int) $data['quantity'],
            reason: $data['reason'],
            actorUserId: (int) $request->user()->id,
            variantId: isset($data['product_variant_id']) ? (int) $data['product_variant_id'] : null,
            locationId: isset($data['location_id']) ? (int) $data['location_id'] : null,
            targetLocationId: isset($data['target_location_id']) ? (int) $data['target_location_id'] : null,
            notes: $data['notes'] ?? null,
        );

        return response()->json([
            'success' => true,
            'message' => 'تم تسجيل حركة المخزون وتحديث الأرصدة بنجاح.',
            'data' => [
                'movement_id' => $movement->id,
                'product_id' => $movement->product_id,
                'quantity_before' => (int) $movement->quantity_before,
                'quantity_after' => (int) $movement->quantity_after,
            ],
        ], Response::HTTP_CREATED);
    }

    public function exportCsv(Request $request): StreamedResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $products = Product::query()->where('vendor_id', $vendor->id)->orderBy('id')->get();

        return response()->streamDownload(function () use ($products): void {
            $out = fopen('php://output', 'w');
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, ['product_id', 'sku', 'barcode', 'name', 'stock_quantity', 'reserved_quantity', 'available_quantity', 'low_stock_threshold']);
            foreach ($products as $p) {
                fputcsv($out, [
                    $p->id,
                    $p->sku ?? '',
                    $p->barcode ?? '',
                    $p->name,
                    (int) $p->stock_quantity,
                    (int) ($p->reserved_quantity ?? 0),
                    $p->availableQuantity(),
                    (int) ($p->low_stock_threshold ?? 5),
                ]);
            }
            fclose($out);
        }, 'vendor-inventory-' . now()->format('Ymd') . '.csv', [
            'Content-Type' => 'text/csv; charset=UTF-8',
        ]);
    }

    public function importCsv(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        // Older API clients send JSON rows; Vendor Flutter uploads the CSV
        // exported by this same controller. Support either, never both.
        if ($request->hasFile('file')) {
            if ($request->has('rows')) {
                throw \Illuminate\Validation\ValidationException::withMessages(['file' => 'أرسل ملفًا أو صفوفًا، وليس الاثنين معًا.']);
            }
            $request->validate(['file' => ['required', 'file', 'mimes:csv,txt', 'max:2048']]);
            $request->merge(['rows' => $this->parseInventoryCsv($request->file('file')->getRealPath())]);
        }
        $data = $request->validate([
            'rows' => ['required', 'array', 'min:1', 'max:500'],
            'rows.*.product_id' => ['required', 'integer'],
            'rows.*.stock_quantity' => ['required', 'integer', 'min:0'],
            'rows.*.low_stock_threshold' => ['nullable', 'integer', 'min:0'],
        ]);

        $updatedCount = 0;
        \App\Support\InventoryTransaction::run(function () use ($vendor, $request, $data, &$updatedCount): void {
            $updatedCount = 0; // a retried transaction must not double-count rolled-back rows
            foreach ($data['rows'] as $row) {
                $product = Product::query()->where('vendor_id', $vendor->id)->find((int) $row['product_id']);
                if ($product === null) {
                    continue;
                }
                if (isset($row['low_stock_threshold'])) {
                    $product->update(['low_stock_threshold' => (int) $row['low_stock_threshold']]);
                }
                $this->inventoryService->adjustStock(
                    vendor: $vendor,
                    productId: $product->id,
                    movementType: 'adjustment',
                    quantity: (int) $row['stock_quantity'],
                    reason: 'تحديث جماعي للمخزون عبر استيراد CSV',
                    actorUserId: (int) $request->user()->id
                );
                $updatedCount++;
            }
        });

        return response()->json([
            'success' => true,
            'message' => "تم تحديث أرصدة {$updatedCount} منتج بنجاح.",
            'data' => ['updated_count' => $updatedCount],
        ]);
    }

    /** Parse only the stock fields of a bounded export-compatible CSV file. */
    private function parseInventoryCsv(string $path): array
    {
        $fail = static fn (string $message) => \Illuminate\Validation\ValidationException::withMessages(['file' => $message]);
        $handle = fopen($path, 'rb');
        if ($handle === false) {
            throw $fail('تعذر قراءة ملف الجرد.');
        }

        try {
            $header = fgetcsv($handle, 0, ',', '"', '');
            if ($header === false || $header === [null]) {
                throw $fail('ملف الجرد فارغ.');
            }
            $header[0] = preg_replace('/^\xEF\xBB\xBF/', '', (string) $header[0]);
            $header = array_map(static fn ($value): string => strtolower(trim((string) $value)), $header);
            if (count($header) !== count(array_unique($header))
                || !in_array('product_id', $header, true)
                || !in_array('stock_quantity', $header, true)) {
                throw $fail('يجب تضمين عمودَي product_id وstock_quantity دون أسماء أعمدة مكررة.');
            }

            $rows = [];
            while (($values = fgetcsv($handle, 0, ',', '"', '')) !== false) {
                if ($values === [null]) {
                    continue;
                }
                if (count($values) !== count($header)) {
                    throw $fail('عدد حقول أحد الصفوف لا يطابق الترويسة.');
                }
                if (count($rows) >= 500) {
                    throw $fail('لا يمكن استيراد أكثر من 500 صف في المرة الواحدة.');
                }
                $record = array_combine($header, $values);
                $row = [
                    'product_id' => trim((string) $record['product_id']),
                    'stock_quantity' => trim((string) $record['stock_quantity']),
                ];
                if (isset($record['low_stock_threshold']) && trim((string) $record['low_stock_threshold']) !== '') {
                    $row['low_stock_threshold'] = trim((string) $record['low_stock_threshold']);
                }
                $rows[] = $row;
            }
            return $rows;
        } finally {
            fclose($handle);
        }
    }
}
