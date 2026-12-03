<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\Order;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Symfony\Component\HttpFoundation\Response;

class DeliveryAssignmentService
{
    public function __construct(
        private readonly DeliveryNotificationService $notifications,
        private readonly DeliveryOrderGuard $orderGuard,
    ) {}

    public function assign(Order $order, array $data, int $adminUserId): Delivery
    {
        $driver = DeliveryDriver::query()
            ->whereKey($data['delivery_driver_id'])
            ->where('status', 'active')
            ->firstOrFail();

        $otp = (string) random_int(1000, 9999);

        return \App\Support\InventoryTransaction::run(function () use ($data, $order, $driver, $otp, $adminUserId): Delivery {
            // The same order -> delivery lock order is used by cancellation,
            // progress updates and OTP confirmation.
            $order = Order::query()->lockForUpdate()->findOrFail($order->id);
            abort_unless($this->orderGuard->mayProceed($order), Response::HTTP_UNPROCESSABLE_ENTITY,
                'الطلب ملغى أو مكتمل أو يتطلب مراجعة مصادره ومتاجره قبل الإسناد.');
            $delivery = Delivery::query()->where('order_id', $order->id)->lockForUpdate()->first()
                ?? new Delivery(['order_id' => $order->id]);
            $fromStatus = $delivery->exists ? (string) $delivery->status : 'unassigned';

            if ($delivery->exists && !in_array($delivery->status, ['unassigned', 'assigned', 'awaiting_reassignment'], true)) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن إعادة إسناد هذه التوصيلة في حالتها الحالية.');
            }

            $pickupAddress = $data['pickup_address'] ?? [];
            $orderAddress = is_array($order->delivery_address) ? $order->delivery_address : [];
            $pickupLat = $data['pickup_latitude'] ?? ($pickupAddress['latitude'] ?? $pickupAddress['lat'] ?? null);
            $pickupLng = $data['pickup_longitude'] ?? ($pickupAddress['longitude'] ?? $pickupAddress['lng'] ?? null);
            $deliveryLat = $data['delivery_latitude'] ?? ($orderAddress['latitude'] ?? $orderAddress['lat'] ?? null);
            $deliveryLng = $data['delivery_longitude'] ?? ($orderAddress['longitude'] ?? $orderAddress['lng'] ?? null);

            $delivery->fill([
                'delivery_driver_id' => $driver->id,
                'pickup_vendor_id' => $order->items()->value('vendor_id'),
                'pickup_address' => $pickupAddress,
                'pickup_latitude' => is_numeric($pickupLat) ? (float) $pickupLat : $delivery->pickup_latitude,
                'pickup_longitude' => is_numeric($pickupLng) ? (float) $pickupLng : $delivery->pickup_longitude,
                'delivery_address' => $order->delivery_address,
                'delivery_latitude' => is_numeric($deliveryLat) ? (float) $deliveryLat : $delivery->delivery_latitude,
                'delivery_longitude' => is_numeric($deliveryLng) ? (float) $deliveryLng : $delivery->delivery_longitude,
                'delivery_fee' => $data['delivery_fee'] ?? 0,
                'status' => 'assigned',
                'assigned_at' => now(),
                'delivery_otp_hash' => Hash::make($otp),
                'delivery_otp_expires_at' => now()->addHours(Delivery::OTP_TTL_HOURS),
                'delivery_otp_attempts' => 0,
                'delivery_otp_locked_until' => null,
            ]);
            $delivery->save();

            if ($order->customer_id !== null) {
                DB::table('customer_notifications')->insert([
                    'customer_id' => $order->customer_id,
                    'order_id' => $order->id,
                    'title' => 'رمز تأكيد التسليم',
                    'body' => 'رمز تأكيد تسليم طلبك ' . $order->order_number . ': ' . $otp,
                    'type' => 'delivery',
                    'created_at' => now(),
                    'updated_at' => now(),
                ]);
            }

            $this->notifications->notifyDriver(
                $driver,
                'delivery',
                'تم إسناد مهمة توصيل جديدة',
                'تم إسناد الطلب ' . $order->order_number . ' إليك. افتح تفاصيل المهمة للقبول والبدء.',
                'delivery',
                $delivery->id,
            );

            $delivery->statusLogs()->create([
                'actor_user_id' => $adminUserId,
                'from_status' => $fromStatus,
                'to_status' => 'assigned',
                'note' => 'تم الإسناد من الإدارة.',
            ]);

            return $delivery->fresh()->load(['order.customer', 'order.items', 'driver.user', 'vendor.user', 'proof', 'statusLogs']);
        });
    }
}
