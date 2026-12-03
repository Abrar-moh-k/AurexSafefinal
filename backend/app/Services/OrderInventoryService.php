<?php

declare(strict_types=1);

namespace App\Services;

use App\Models\InventoryLocation;
use App\Models\InventoryMovement;
use App\Models\InventoryStock;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Services\Delivery\DeliveryOrderGuard;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Applies a checkout debit and a cancellation reversal to the same recorded
 * warehouse rows. Call only inside the surrounding order transaction.
 */
class OrderInventoryService
{
    public function __construct(private readonly DeliveryOrderGuard $deliveryGuard) {}

    public function consume(OrderItem $item, ?int $actorId = null): void
    {
        $this->requireTransaction();
        [$product, $variant, $stocks, $locations] = $this->lockedState($item);
        $quantity = (int) $item->quantity;
        $global = $variant ?? $product;
        if ($quantity <= 0 || (int) $global->stock_quantity - (int) $global->reserved_quantity < $quantity) {
            $this->fail('الرصيد غير المحجوز غير كافٍ لإتمام الطلب.');
        }

        // Allocate from the active default location first, followed by other
        // active locations in stable ID order. Inactive stock is not sellable.
        $ordered = $stocks->sort(function (InventoryStock $a, InventoryStock $b) use ($locations): int {
            $la = $locations->get($a->location_id);
            $lb = $locations->get($b->location_id);
            return ((int) $lb->is_default <=> (int) $la->is_default) ?: ($la->id <=> $lb->id);
        });
        $free = (int) $ordered->sum(static function (InventoryStock $stock) use ($locations): int {
            $location = $locations->get($stock->location_id);
            return $location->is_active ? max(0, (int) $stock->available_quantity - (int) $stock->reserved_quantity) : 0;
        });
        if ($free < $quantity) {
            $this->fail('الكمية في مواقع المخزون النشطة غير كافية لإتمام الطلب.');
        }

        $remaining = $quantity;
        $globalBefore = (int) $global->stock_quantity;
        foreach ($ordered as $stock) {
            $location = $locations->get($stock->location_id);
            if (!$location->is_active) continue;
            $take = min($remaining, max(0, (int) $stock->available_quantity - (int) $stock->reserved_quantity));
            if ($take <= 0) continue;
            $stock->update(['available_quantity' => (int) $stock->available_quantity - $take]);
            $item->stockAllocations()->create([
                'inventory_stock_id' => $stock->id,
                'location_id' => $location->id,
                'quantity' => $take,
            ]);
            $this->movement($item, $product, $variant, $location->id, -$take, $globalBefore, $globalBefore - $take, $actorId);
            $globalBefore -= $take;
            $remaining -= $take;
            if ($remaining === 0) break;
        }
        if ($remaining !== 0) throw new \LogicException('Order allocation was incomplete.');
        if ($variant !== null) {
            $variant->decrement('stock_quantity', $quantity);
        }
        $product->decrement('stock_quantity', $quantity);
    }

    public function restoreOrder(Order $order, ?int $actorId = null): void
    {
        $this->requireTransaction();
        // Cancellation controllers already hold the order lock. Acquire the
        // delivery lock before product/stock locks, consistently with dispatch.
        $this->deliveryGuard->cancelBeforeRestock($order, $actorId);
        $items = $order->items()->orderBy('product_id')->orderBy('id')->get();
        $productIds = $items->pluck('product_id')->filter()->unique()->sort()->values()->all();
        // Lock products in the same deterministic order as checkout.
        Product::query()->whereIn('id', $productIds)->orderBy('id')->lockForUpdate()->get();
        foreach ($items as $item) {
            $allocations = $item->stockAllocations()->orderBy('id')->lockForUpdate()->get();
            if ($item->product_id === null || $allocations->isEmpty()
                || (int) $allocations->sum('quantity') !== (int) $item->quantity
                || $allocations->contains(static fn ($allocation): bool => $allocation->restored_at !== null || (int) $allocation->quantity <= 0)) {
                $this->fail('لا يمكن إعادة مخزون طلب قديم أو ناقص دون مراجعة مصادره المخزنية.');
            }
            [$product, $variant, $stocks, $locations] = $this->lockedState($item);
            $stocksById = $stocks->keyBy('id');
            $global = $variant ?? $product;
            $globalBefore = (int) $global->stock_quantity;
            foreach ($allocations as $allocation) {
                $stock = $stocksById->get($allocation->inventory_stock_id);
                if ($stock === null || (int) $stock->location_id !== (int) $allocation->location_id
                    || !$locations->has($allocation->location_id)) {
                    $this->fail('تعذر التحقق من موقع المخزون الأصلي للإلغاء.');
                }
                $quantity = (int) $allocation->quantity;
                $stock->update(['available_quantity' => (int) $stock->available_quantity + $quantity]);
                $allocation->update(['restored_at' => now()]);
                $this->movement($item, $product, $variant, (int) $allocation->location_id, $quantity, $globalBefore, $globalBefore + $quantity, $actorId);
                $globalBefore += $quantity;
            }
            $quantity = (int) $item->quantity;
            if ($variant !== null) {
                $variant->increment('stock_quantity', $quantity);
            }
            $product->increment('stock_quantity', $quantity);
        }
    }

    /** @return array{Product, ?ProductVariant, \Illuminate\Support\Collection, \Illuminate\Support\Collection} */
    private function lockedState(OrderItem $item): array
    {
        $product = Product::query()->where('vendor_id', $item->vendor_id)->lockForUpdate()->find($item->product_id);
        if ($product === null) $this->fail('المنتج أو التاجر الأصلي غير متاح للمطابقة المخزنية.');
        $variants = ProductVariant::query()->where('product_id', $product->id)->orderBy('id')->lockForUpdate()->get();
        $variant = $item->variant_id === null ? null : $variants->firstWhere('id', $item->variant_id);
        if (($item->variant_id !== null && $variant === null) || ($item->variant_id === null && $variants->isNotEmpty())) {
            $this->fail('يجب تحديد خيار منتج صالح قبل مطابقة المخزون.');
        }
        if ($variants->isNotEmpty()) {
            if ((int) $variants->sum('stock_quantity') !== (int) $product->stock_quantity
                || (int) $variants->sum('reserved_quantity') !== (int) $product->reserved_quantity
                || InventoryStock::query()->where('product_id', $product->id)->whereNull('product_variant_id')
                    ->where(fn ($q) => $q->where('available_quantity', '!=', 0)->orWhere('reserved_quantity', '!=', 0))->exists()) {
                $this->fail('أرصدة المنتج وخياراته تحتاج مراجعة قبل تنفيذ العملية.');
            }
        }
        $locations = InventoryLocation::query()->where('vendor_id', $product->vendor_id)->orderBy('id')->lockForUpdate()->get()->keyBy('id');
        $stocks = InventoryStock::query()->where('product_id', $product->id)
            ->where('product_variant_id', $variant?->id)->orderBy('id')->lockForUpdate()->get();
        $global = $variant ?? $product;
        if ($stocks->groupBy('location_id')->contains(static fn ($group): bool => $group->count() !== 1)
            || (int) $stocks->sum('available_quantity') !== (int) $global->stock_quantity
            || (int) $stocks->sum('reserved_quantity') !== (int) $global->reserved_quantity) {
            $this->fail('أرصدة مواقع المخزون تحتاج جرداً ومراجعة قبل تنفيذ العملية.');
        }
        foreach ($stocks as $stock) {
            if (!$locations->has($stock->location_id) || $stock->available_quantity < 0
                || $stock->reserved_quantity < 0 || $stock->reserved_quantity > $stock->available_quantity) {
                $this->fail('رصيد أو ملكية موقع المخزون غير صالحة.');
            }
        }
        return [$product, $variant, $stocks, $locations];
    }

    private function movement(OrderItem $item, Product $product, ?ProductVariant $variant, int $locationId, int $delta, int $before, int $after, ?int $actorId): void
    {
        InventoryMovement::create([
            'vendor_id' => $product->vendor_id,
            'product_id' => $product->id,
            'product_variant_id' => $variant?->id,
            'location_id' => $locationId,
            'movement_type' => $delta < 0 ? 'order_fulfilled' : 'return_restocked',
            'quantity_change' => $delta,
            'quantity_before' => $before,
            'quantity_after' => $after,
            'reason' => $delta < 0 ? 'خصم عند إنشاء الطلب' : 'استعادة مخزون عند إلغاء الطلب',
            'reference_type' => 'order_item',
            'reference_id' => $item->id,
            'performed_by' => $actorId,
        ]);
    }

    private function requireTransaction(): void
    {
        if (DB::transactionLevel() < 1) throw new \LogicException('Order inventory must run inside an order transaction.');
    }

    private function fail(string $message): never
    {
        throw ValidationException::withMessages(['inventory' => $message]);
    }
}
