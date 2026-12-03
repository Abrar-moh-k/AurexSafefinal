<?php

declare(strict_types=1);

namespace App\Services;

use App\Models\InventoryLocation;
use App\Models\InventoryMovement;
use App\Models\InventoryStock;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\Vendor;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpKernel\Exception\HttpException;

class VendorInventoryService
{
    public const ALLOWED_MOVEMENT_TYPES = [
        'inbound',
        'outbound',
        'adjustment',
        'damaged',
        'expired_safety_item',
        'transfer',
        'order_reserved',
        'order_released',
        'order_fulfilled',
        'return_restocked',
        // Historical Flutter delta contract; names remain in the audit ledger.
        'restock',
        'manual_adjustment',
        'damage_writeoff',
    ];

    public function ensureDefaultLocation(Vendor $vendor): InventoryLocation
    {
        // Serialize first-location creation and default changes per vendor,
        // even when two different products are opened at the same time.
        return \App\Support\InventoryTransaction::run(function () use ($vendor): InventoryLocation {
            Vendor::query()->whereKey($vendor->id)->lockForUpdate()->firstOrFail();
            $existing = InventoryLocation::query()
                ->where('vendor_id', $vendor->id)
                ->orderByDesc('is_default')
                ->orderBy('id')
                ->first();
            if ($existing !== null) return $existing;

            return InventoryLocation::create([
                'vendor_id' => $vendor->id,
                'name' => 'المستودع الرئيسي',
                'code' => 'MAIN-' . $vendor->id,
                'type' => 'warehouse',
                'city' => $vendor->city ?: ($vendor->user?->address_city ?: 'صنعاء'),
                'address' => $vendor->warehouse_address ?: $vendor->street_address,
                'contact_phone' => $vendor->support_phone ?: $vendor->user?->phone,
                'is_default' => true,
                'is_active' => true,
            ]);
        });
    }

    public function adjustStock(
        Vendor $vendor,
        int $productId,
        string $movementType,
        int $quantity,
        string $reason,
        ?int $actorUserId = null,
        ?int $variantId = null,
        ?int $locationId = null,
        ?int $targetLocationId = null,
        ?string $notes = null,
        ?string $referenceType = null,
        ?int $referenceId = null
    ): InventoryMovement {
        if (!in_array($movementType, self::ALLOWED_MOVEMENT_TYPES, true)) {
            throw new HttpException(422, 'نوع حركة المخزون غير صالح.');
        }

        return \App\Support\InventoryTransaction::run(function () use (
            $vendor,
            $productId,
            $movementType,
            $quantity,
            $reason,
            $actorUserId,
            $variantId,
            $locationId,
            $targetLocationId,
            $notes,
            $referenceType,
            $referenceId
        ): InventoryMovement {
            /** @var Product $product */
            $product = Product::query()
                ->where('vendor_id', $vendor->id)
                ->lockForUpdate()
                ->findOrFail($productId);

            /** @var ProductVariant|null $variant */
            $variant = null;
            if ($variantId !== null) {
                $variant = ProductVariant::query()
                    ->where('product_id', $product->id)
                    ->lockForUpdate()
                    ->findOrFail($variantId);
            }

            if ($movementType === 'return_restocked' && $locationId === null) {
                throw new HttpException(422, 'حدد الموقع الفعلي الذي استلم المرتجع.');
            }
            $location = $locationId !== null
                ? InventoryLocation::query()->where('vendor_id', $vendor->id)->lockForUpdate()->findOrFail($locationId)
                : $this->ensureDefaultLocation($vendor);
            if ($movementType === 'return_restocked' && !$location->is_active) {
                throw new HttpException(422, 'موقع استلام المرتجع غير نشط.');
            }

            $stock = InventoryStock::query()
                ->where('location_id', $location->id)
                ->where('product_id', $product->id)
                ->where('product_variant_id', $variant?->id)
                ->lockForUpdate()
                ->first();

            if ($stock === null) {
                // A new location starts at zero. Never invent a location for an
                // old, unallocated global balance: the reconciliation below
                // rejects discrepancies and rolls this insertion back.
                $stock = InventoryStock::create([
                    'location_id' => $location->id,
                    'product_id' => $product->id,
                    'product_variant_id' => $variant?->id,
                    'available_quantity' => 0,
                    'reserved_quantity' => 0,
                    'damaged_quantity' => 0,
                ]);
            }

            $before = $variant !== null ? (int) $variant->stock_quantity : (int) $product->stock_quantity;
            $globalReserved = $variant !== null ? (int) $variant->reserved_quantity : (int) $product->reserved_quantity;
            $allStocks = InventoryStock::query()->where('product_id', $product->id)
                ->where('product_variant_id', $variant?->id)->orderBy('id')->lockForUpdate()->get();
            $allStocks->load('location');
            if ($allStocks->contains(static fn (InventoryStock $row): bool => $row->location === null || (int) $row->location->vendor_id !== (int) $product->vendor_id)
                || $allStocks->groupBy('location_id')->contains(static fn ($group): bool => $group->count() !== 1)
                || (int) $allStocks->sum('available_quantity') !== $before
                || (int) $allStocks->sum('reserved_quantity') !== $globalReserved
                || $allStocks->contains(static fn (InventoryStock $row): bool => $row->available_quantity < 0 || $row->reserved_quantity < 0 || $row->reserved_quantity > $row->available_quantity)) {
                throw new HttpException(422, 'أرصدة مواقع المخزون تحتاج مراجعة قبل إجراء الحركة.');
            }
            $variantTotals = ProductVariant::query()->where('product_id', $product->id)->get();
            if ($variant !== null && ((int) $variantTotals->sum('stock_quantity') !== (int) $product->stock_quantity
                || (int) $variantTotals->sum('reserved_quantity') !== (int) $product->reserved_quantity)) {
                throw new HttpException(422, 'أرصدة المنتج وخياراته تحتاج مراجعة.');
            }
            if ($variant === null && $variantTotals->isNotEmpty()) {
                throw new HttpException(422, 'عدّل رصيد خيار المنتج المحدد بدلاً من الرصيد الكلي.');
            }
            $delta = 0;

            if ($movementType === 'transfer') {
                if ($targetLocationId === null || $targetLocationId === $location->id) {
                    throw new HttpException(422, 'يجب تحديد مستودع وجهة مختلف لنقل المخزون.');
                }
                $targetLocation = InventoryLocation::query()
                    ->where('vendor_id', $vendor->id)
                    ->findOrFail($targetLocationId);

                if ($quantity <= 0 || (int) $stock->available_quantity - (int) $stock->reserved_quantity < $quantity) {
                    throw new HttpException(422, 'الكمية المتاحة في المستودع المصدر غير كافية للنقل.');
                }

                $targetStock = InventoryStock::query()->firstOrCreate(
                    [
                        'location_id' => $targetLocation->id,
                        'product_id' => $product->id,
                        'product_variant_id' => $variant?->id,
                    ],
                    ['available_quantity' => 0, 'reserved_quantity' => 0, 'damaged_quantity' => 0]
                );

                $stock->decrement('available_quantity', $quantity);
                $targetStock->increment('available_quantity', $quantity);
                $after = $before;
                $delta = 0;
            } elseif (in_array($movementType, ['inbound', 'return_restocked', 'restock'], true)) {
                if ($quantity <= 0) {
                    throw new HttpException(422, 'يجب أن تكون الكمية المضافة أكبر من صفر.');
                }
                $delta = $quantity;
                $after = $before + $delta;
                $stock->increment('available_quantity', $delta);
            } elseif (in_array($movementType, ['outbound', 'damaged', 'expired_safety_item', 'order_fulfilled', 'damage_writeoff'], true)) {
                if ($quantity <= 0) {
                    throw new HttpException(422, 'يجب أن تكون الكمية المخصومة أكبر من صفر.');
                }
                if ($before - $globalReserved < $quantity || (int) $stock->available_quantity - (int) $stock->reserved_quantity < $quantity) {
                    throw new HttpException(422, 'الرصيد المخزني في الموقع المحدد غير كافٍ لإتمام الخصم.');
                }
                $delta = -$quantity;
                $after = $before - $quantity;
                $stock->update(['available_quantity' => max(0, $stock->available_quantity - $quantity)]);
                if (in_array($movementType, ['damaged', 'expired_safety_item', 'damage_writeoff'], true)) {
                    $stock->increment('damaged_quantity', $quantity);
                }
            } elseif ($movementType === 'adjustment' || $movementType === 'manual_adjustment') {
                if ($movementType === 'adjustment' && $quantity < 0) {
                    throw new HttpException(422, 'لا يمكن ضبط الرصيد المخزني بقيمة سالبة.');
                }
                $delta = $movementType === 'manual_adjustment' ? $quantity : $quantity - $before;
                $after = $before + $delta;
                if ($after < $globalReserved || (int) $stock->available_quantity + $delta < (int) $stock->reserved_quantity) {
                    throw new HttpException(422, 'فرق الجرد يتجاوز رصيد الموقع المحدد.');
                }
                $stock->update(['available_quantity' => (int) $stock->available_quantity + $delta]);
            } elseif ($movementType === 'order_reserved') {
                if ($quantity <= 0 || $before - $globalReserved < $quantity
                    || (int) $stock->available_quantity - (int) $stock->reserved_quantity < $quantity) {
                    throw new HttpException(422, 'الرصيد غير المحجوز في الموقع غير كافٍ للحجز.');
                }
                $product->increment('reserved_quantity', $quantity);
                if ($variant !== null) $variant->increment('reserved_quantity', $quantity);
                $stock->increment('reserved_quantity', $quantity);
                $after = $before;
                $delta = 0;
            } elseif ($movementType === 'order_released') {
                if ($quantity <= 0 || $globalReserved < $quantity || (int) $stock->reserved_quantity < $quantity) {
                    throw new HttpException(422, 'الكمية المراد تحريرها تتجاوز الحجز المسجل.');
                }
                $product->decrement('reserved_quantity', $quantity);
                if ($variant !== null) $variant->decrement('reserved_quantity', $quantity);
                $stock->decrement('reserved_quantity', $quantity);
                $after = $before;
                $delta = 0;
            } else {
                $after = $before;
            }

            if ($delta !== 0) {
                if ($variant !== null) {
                    $variant->update(['stock_quantity' => $after]);
                    $totalVariantStock = (int) ProductVariant::query()
                        ->where('product_id', $product->id)
                        ->sum('stock_quantity');
                    $product->update(['stock_quantity' => $totalVariantStock]);
                } else {
                    $product->update(['stock_quantity' => $after]);
                }
            }

            return InventoryMovement::create([
                'vendor_id' => $vendor->id,
                'product_id' => $product->id,
                'product_variant_id' => $variant?->id,
                'location_id' => $location->id,
                'target_location_id' => $targetLocationId,
                'movement_type' => $movementType,
                'quantity_change' => match ($movementType) {
                    'transfer', 'order_reserved' => $quantity,
                    'order_released' => -$quantity,
                    default => $delta,
                },
                'quantity_before' => $before,
                'quantity_after' => $after,
                'reason' => trim($reason),
                'notes' => $notes !== null ? trim($notes) : null,
                'reference_type' => $referenceType,
                'reference_id' => $referenceId,
                'performed_by' => $actorUserId,
            ]);
        });
    }
}
