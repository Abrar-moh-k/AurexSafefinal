<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Http\Requests\VendorOrderStatusRequest;
use App\Http\Resources\AdminOrderResource;
use App\Jobs\RunDeliveryMatching;
use App\Models\Delivery;
use App\Models\Order;
use App\Services\OrderInventoryService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class OrderController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $vendorId = (int) $request->user()->vendor?->id;
        abort_unless($vendorId > 0, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $q = Order::with(['customer', 'items.product', 'items.vendor', 'items.variant', 'delivery'])
            ->whereHas('items', fn ($i) => $i->where('vendor_id', $vendorId));

        if ($request->filled('status')) {
            $q->where('status', $request->string('status')->toString());
        }
        if ($request->filled('search')) {
            $q->where('order_number', 'like', '%' . trim($request->string('search')->toString()) . '%');
        }

        $p = $q->latest()->paginate(min($request->integer('per_page', 15), 50));

        $items = collect($p->items())->map(function (Order $order) use ($vendorId): array {
            return $this->vendorOrderView($order, $vendorId);
        })->values()->all();

        return response()->json([
            'success' => true,
            'data' => $items,
            'meta' => [
                'current_page' => $p->currentPage(),
                'last_page' => $p->lastPage(),
                'per_page' => $p->perPage(),
                'total' => $p->total(),
            ],
            'stats' => $this->stats($vendorId),
        ]);
    }

    public function show(Request $request, Order $order): JsonResponse
    {
        $this->owned($request, $order);
        $vendorId = (int) $request->user()->vendor->id;
        $loaded = $order->load(['customer', 'items.product', 'items.variant', 'items.vendor', 'items.stockAllocations.location', 'delivery']);
        $base = $this->vendorOrderView($loaded, $vendorId);
        $vendorItems = $loaded->items->where('vendor_id', $vendorId)->values();
        $base['vendor_items'] = $vendorItems->map(static fn ($i): array => [
            'id' => $i->id,
            'product_id' => $i->product_id,
            'product_name' => $i->product_name,
            'variant' => $i->variant === null ? null : ['id' => $i->variant->id, 'name' => $i->variant->name, 'value' => $i->variant->value],
            'sku' => $i->variant?->sku ?: $i->product?->sku,
            'unit_price' => (float) $i->unit_price,
            'quantity' => (int) $i->quantity,
            'line_total' => (float) $i->line_total,
            'image_url' => $i->image_url ?: $i->product?->image_url,
            'stock_allocations' => $i->stockAllocations->map(static fn ($allocation): array => [
                'location_id' => $allocation->location_id,
                'location_name' => $allocation->location?->name,
                'quantity' => $allocation->quantity,
                'restored' => $allocation->restored_at !== null,
            ])->values()->all(),
        ])->all();

        return response()->json([
            'success' => true,
            'data' => $base,
        ]);
    }

    public function packingSlip(Request $request, Order $order): JsonResponse
    {
        $this->owned($request, $order);
        $vendor = $request->user()->vendor;
        $order->load(['customer', 'items.product', 'items.variant', 'items.stockAllocations.location', 'delivery']);
        $vendorItems = $order->items->where('vendor_id', $vendor->id)->values();

        return response()->json([
            'success' => true,
            'data' => [
                'slip_number' => 'PK-' . $order->order_number . '-V' . $vendor->id,
                'order_number' => $order->order_number,
                'order_status' => $order->status,
                'placed_at' => $order->placed_at?->toIso8601String() ?? $order->created_at?->toIso8601String(),
                'vendor' => [
                    'store_name' => $vendor->store_name,
                    'warehouse_address' => $vendor->warehouse_address ?: $vendor->street_address,
                    'support_phone' => $vendor->support_phone ?: $vendor->user?->phone,
                ],
                'customer' => [
                    'name' => $order->customer?->name,
                    'phone' => $order->customer?->phone,
                    'delivery_address' => $order->delivery_address,
                ],
                'items' => $vendorItems->map(static fn ($i): array => [
                    'product_name' => $i->product_name,
                    'variant' => $i->variant === null ? null : ['id' => $i->variant->id, 'name' => $i->variant->name, 'value' => $i->variant->value],
                    'sku' => $i->variant?->sku ?: $i->product?->sku,
                    'barcode' => $i->variant?->barcode ?: $i->product?->barcode,
                    'quantity' => (int) $i->quantity,
                    'unit_price' => (float) $i->unit_price,
                    'line_total' => (float) $i->line_total,
                    'stock_allocations' => $i->stockAllocations->map(static fn ($allocation): array => [
                        'location_id' => $allocation->location_id,
                        'location_name' => $allocation->location?->name,
                        'quantity' => $allocation->quantity,
                        'restored' => $allocation->restored_at !== null,
                    ])->values()->all(),
                ])->all(),
                'vendor_subtotal' => round((float) $vendorItems->sum('line_total'), 2),
                'packing_notes' => $this->isSingleVendorOrder($order, (int) $vendor->id) ? $order->packing_notes : null,
                'otp_notice' => 'يتم تأكيد التسليم النهائي حصريًا عبر رمز التحقق (OTP) بين العميل ومندوب التوصيل.',
            ],
        ]);
    }

    public function updateStatus(VendorOrderStatusRequest $request, Order $order, OrderInventoryService $inventory): JsonResponse
    {
        $this->owned($request, $order);
        $vendor = $request->user()->vendor;
        $status = $request->string('status')->toString();
        $reason = trim((string) $request->input('reason', ''));
        $packingNotes = $request->input('packing_notes');

        if ($status === 'delivered') {
            return response()->json([
                'success' => false,
                'message' => 'لا يُسمح للتاجر بتحويل الطلب إلى (تم التسليم) مباشرة؛ يتم تأكيد التسليم عبر رمز OTP مع مندوب التوصيل.',
            ], 422);
        }

        if ($status === 'cancelled' && $reason === '') {
            return response()->json(['success' => false, 'message' => 'سبب الإلغاء مطلوب.'], 422);
        }

        $deliveryId = null;
        $updated = \App\Support\InventoryTransaction::run(function () use ($order, $vendor, $status, $reason, $packingNotes, $inventory, $request, &$deliveryId) {
            $m = Order::with(['customer', 'items.product', 'items.variant', 'items.vendor'])->lockForUpdate()->findOrFail($order->id);
            abort_unless($m->items->contains(static fn ($item): bool => (int) $item->vendor_id === (int) $vendor->id), 404, 'الطلب غير موجود.');
            // The current schema has one global status and one pickup. A
            // vendor must not mutate or cancel another vendor's items.
            abort_unless($this->isSingleVendorOrder($m, (int) $vendor->id), 422,
                'الطلب يضم أكثر من متجر؛ يحتاج تنسيق الإدارة ولا يمكن للتاجر تغيير حالته منفرداً.');

            if (!$this->canTransition($m->status, $status)) {
                abort(422, 'انتقال حالة الطلب غير مسموح.');
            }

            $time = match ($status) {
                'accepted' => ['accepted_at' => now()],
                'processing' => ['processing_at' => now()],
                'ready_for_pickup' => ['ready_for_pickup_at' => now()],
                'shipped' => ['shipped_at' => now()],
                'cancelled' => ['vendor_cancellation_reason' => $reason],
                default => [],
            };

            if ($packingNotes !== null) {
                $time['packing_notes'] = trim((string) $packingNotes);
            }

            $m->update(['status' => $status, ...$time]);

            if ($status === 'ready_for_pickup') {
                $delivery = Delivery::query()->firstOrCreate(
                    ['order_id' => $m->id],
                    [
                        'pickup_vendor_id' => $vendor->id,
                        'pickup_address' => [
                            'city' => $vendor->city,
                            'address' => $vendor->warehouse_address ?: $vendor->street_address,
                        ],
                        'delivery_address' => $m->delivery_address,
                        'status' => 'unassigned',
                        'delivery_fee' => 0,
                    ]
                );

                // Kick off the hybrid courier matching engine for this delivery
                // as soon as it becomes eligible for assignment.
                $deliveryId = $delivery->id;
            }

            if ($status === 'cancelled') {
                $inventory->restoreOrder($m, (int) $request->user()->id);
            }

            if ($m->customer_id) {
                DB::table('customer_notifications')->insert([
                    'customer_id' => $m->customer_id,
                    'order_id' => $m->id,
                    'title' => 'تحديث حالة الطلب',
                    'body' => 'تم تحديث طلبك ' . $m->order_number . ' إلى: ' . $status . ($reason ? ' — ' . $reason : ''),
                    'type' => 'order',
                    'created_at' => now(),
                    'updated_at' => now(),
                ]);
            }

            return $m->fresh()->load(['customer', 'items.product', 'items.vendor', 'delivery']);
        });

        if ($deliveryId !== null) {
            RunDeliveryMatching::dispatch($deliveryId);
        }

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث حالة الطلب.',
            'data' => $this->vendorOrderView($updated, (int) $vendor->id),
        ]);
    }

    /** Build a vendor-scoped view rather than returning the admin's full order. */
    private function vendorOrderView(Order $order, int $vendorId): array
    {
        $ownItems = $order->items->where('vendor_id', $vendorId)->values();
        $singleVendor = $this->isSingleVendorOrder($order, $vendorId);
        $view = clone $order;
        $view->setRelation('items', $ownItems);
        $base = (new AdminOrderResource($view))->resolve();
        if (!$singleVendor) {
            // Order-wide totals and another vendor's packing notes would reveal
            // business data. Never label an allocated subtotal as the total.
            unset($base['subtotal'], $base['shipping_fee'], $base['tax'], $base['discount'], $base['total']);
        }
        $base['vendor_items_count'] = $ownItems->count();
        $base['vendor_subtotal'] = round((float) $ownItems->sum('line_total'), 2);
        $base['vendor_can_update_status'] = $singleVendor;
        $base['packing_notes'] = $singleVendor ? $order->packing_notes : null;
        $base['ready_for_pickup_at'] = $order->ready_for_pickup_at?->toIso8601String();
        $base['delivery_status'] = $order->delivery?->status;
        return $base;
    }

    private function isSingleVendorOrder(Order $order, int $vendorId): bool
    {
        return $order->items->isNotEmpty()
            && $order->items->every(static fn ($item): bool => (int) $item->vendor_id === $vendorId);
    }

    private function owned(Request $r, Order $o): void
    {
        abort_unless(
            $r->user()->vendor && $o->items()->where('vendor_id', $r->user()->vendor->id)->exists(),
            Response::HTTP_NOT_FOUND,
            'الطلب غير موجود.'
        );
    }

    private function canTransition(string $from, string $to): bool
    {
        return in_array($to, match ($from) {
            'pending' => ['accepted', 'cancelled'],
            'accepted' => ['processing', 'ready_for_pickup', 'cancelled'],
            'processing' => ['ready_for_pickup', 'shipped', 'cancelled'],
            'ready_for_pickup' => ['shipped', 'cancelled'],
            'shipped' => [], // البائع لا يمكنه تحويل الطلب إلى delivered مباشرة (محصور عبر OTP المندوب)
            default => [],
        }, true);
    }

    private function stats(int $id): array
    {
        $q = Order::whereHas('items', fn ($i) => $i->where('vendor_id', $id));

        return [
            'total' => (clone $q)->count(),
            'pending' => (clone $q)->where('status', 'pending')->count(),
            'accepted' => (clone $q)->where('status', 'accepted')->count(),
            'processing' => (clone $q)->whereIn('status', ['processing', 'ready_for_pickup'])->count(),
            'ready_for_pickup' => (clone $q)->where('status', 'ready_for_pickup')->count(),
            'shipped' => (clone $q)->where('status', 'shipped')->count(),
            'delivered' => (clone $q)->where('status', 'delivered')->count(),
            'cancelled' => (clone $q)->where('status', 'cancelled')->count(),
        ];
    }
}
