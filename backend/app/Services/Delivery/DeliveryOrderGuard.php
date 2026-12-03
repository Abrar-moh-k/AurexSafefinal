<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\Delivery;
use App\Models\Order;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/** Guards interactions between an order, its delivery and stock reversals.
 * Callers lock the order first, then any delivery row, in one transaction.
 */
class DeliveryOrderGuard
{
    public function __construct(private readonly DeliveryNotificationService $notifications) {}

    public function mayProceed(Order $order): bool
    {
        if (in_array($order->status, ['cancelled', 'delivered', 'failed', 'returned'], true)) return false;
        // A reopened or inconsistent legacy order must not deliver goods whose
        // checkout allocations have already been restored to inventory.
        if ($order->items()->whereHas('stockAllocations', fn ($query) => $query->whereNotNull('restored_at'))->exists()) return false;
        // There is currently one pickup per order, not one per vendor. Do not
        // silently choose the first vendor for a mixed-vendor order.
        $vendorIds = $order->items()->distinct()->pluck('vendor_id');
        return !$vendorIds->contains(null) && $vendorIds->count() <= 1;
    }

    public function cancelBeforeRestock(Order $order, ?int $actorId): void
    {
        if (DB::transactionLevel() < 1) throw new \LogicException('Order cancellation requires a transaction.');
        $delivery = Delivery::query()->where('order_id', $order->id)->lockForUpdate()->first();
        if ($delivery === null) return;

        // Once pickup has begun, physical possession is uncertain. Do not add
        // those units back automatically; operations must reconcile them.
        if (!in_array($delivery->status, ['unassigned', 'assigned', 'accepted'], true)) {
            throw ValidationException::withMessages(['delivery' => 'بدأ الاستلام أو انتهت التوصيلة؛ يلزم مراجعة فعلية قبل إعادة المخزون.']);
        }
        $from = $delivery->status;
        $delivery->update([
            'status' => 'cancelled',
            'delivery_otp_hash' => null,
            'delivery_otp_expires_at' => null,
            'delivery_otp_attempts' => 0,
            'delivery_otp_locked_until' => null,
        ]);
        $delivery->statusLogs()->create([
            'actor_user_id' => $actorId,
            'from_status' => $from,
            'to_status' => 'cancelled',
            'note' => 'أُلغيت المهمة مع إلغاء الطلب قبل الاستلام.',
        ]);
        if ($delivery->driver !== null) {
            $this->notifications->notifyDriver(
                $delivery->driver,
                'delivery',
                'أُلغيت مهمة التوصيل',
                'أُلغي الطلب قبل الاستلام؛ لا تتابع مهمة التوصيل.',
                'delivery',
                $delivery->id,
            );
        }
    }
}
