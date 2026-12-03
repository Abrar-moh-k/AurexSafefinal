<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Http\Resources\DeliveryResource;
use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryNotification;
use App\Models\User;
use Illuminate\Support\Facades\DB;

/**
 * Central place for every driver-facing notification.
 *
 * Counters are readable only by the owning driver because every query is
 * scoped by `delivery_driver_id`. Admin/customer copies keep using the
 * existing `admin_notifications` / `customer_notifications` tables so the
 * Admin Web and Customer apps keep receiving the events they already expect.
 */
class DeliveryNotificationService
{
    public function notifyDriver(DeliveryDriver $driver, string $type, string $title, ?string $body = null, ?string $referenceType = null, ?int $referenceId = null): DeliveryNotification
    {
        return DeliveryNotification::create([
            'delivery_driver_id' => $driver->id,
            'type' => $type,
            'title' => $title,
            'body' => $body,
            'reference_type' => $referenceType,
            'reference_id' => $referenceId,
        ]);
    }

    public function notifyAdmins(string $type, string $title, string $body, ?string $referenceType = null, ?int $referenceId = null): void
    {
        DB::table('admin_notifications')->insert([
            'title' => $title,
            'body' => $body,
            'type' => $type,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    /**
     * Customer-facing delivery updates. The customer timeline must always be
     * informed about assignment and delivery completion, but the raw OTP is
     * never written here — it is delivered through the dedicated notification
     * created at assignment time only.
     */
    public function notifyCustomer(Delivery $delivery, string $title, string $body, string $type = 'delivery'): void
    {
        $order = $delivery->order;
        if ($order === null || $order->customer_id === null) {
            return;
        }

        DB::table('customer_notifications')->insert([
            'customer_id' => $order->customer_id,
            'order_id' => $order->id,
            'title' => $title,
            'body' => $body,
            'type' => $type,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    public function unreadCount(DeliveryDriver $driver): int
    {
        return DeliveryNotification::query()
            ->where('delivery_driver_id', $driver->id)
            ->whereNull('read_at')
            ->count();
    }

    /**
     * Broadcast a status change to the customer + admins.
     */
    public function statusChanged(Delivery $delivery, string $toStatus): void
    {
        $label = DeliveryResource::statusLabel($toStatus);
        $this->notifyCustomer($delivery, 'تحديث حالة التوصيل', "حالة توصيل الطلب {$delivery->order?->order_number}: {$label}");

        if (in_array($toStatus, ['failed', 'returned'], true)) {
            $this->notifyAdmins(
                'delivery',
                'توصيلة تحتاج متابعة',
                "التوصيلة رقم {$delivery->id} انتقلت إلى حالة {$label} وتحتاج مراجعة إدارية.",
                'delivery',
                $delivery->id,
            );
        }
    }

    public function driverUser(DeliveryDriver $driver): ?User
    {
        return $driver->user;
    }
}
