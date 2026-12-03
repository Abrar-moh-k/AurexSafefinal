<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\Delivery;
use App\Models\DeliveryStatusLog;
use App\Models\Order;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;

class DeliveryStatusService
{
    public function __construct(
        private readonly DeliveryNotificationService $notifications,
        private readonly DeliveryOrderGuard $orderGuard,
    ) {}

    public function transition(Delivery $delivery, string $target, int $actorUserId, ?string $note = null, ?string $failureReason = null): Delivery
    {
        if ($target === 'delivered') {
            abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن تحديث حالة التسليم إلى مكتمل مباشرة، يجب تأكيد رمز OTP.');
        }

        if ($target === 'cancelled') {
            abort(Response::HTTP_FORBIDDEN, 'إلغاء التوصيلة يتم من الإدارة فقط. استخدم خيار تعذر التسليم.');
        }

        if ($delivery->status === $target) {
            abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'التوصيلة في هذه الحالة بالفعل.');
        }

        if (!$delivery->canTransitionTo($target)) {
            throw ValidationException::withMessages(['status' => 'انتقال حالة التوصيل غير مسموح.']);
        }

        if ($target === 'failed' && empty($failureReason) && empty($note)) {
            throw ValidationException::withMessages(['failure_reason' => 'يجب توضيح سبب تعذر التسليم.']);
        }

        return \App\Support\InventoryTransaction::run(function () use ($delivery, $target, $actorUserId, $note, $failureReason): Delivery {
            $order = Order::query()->lockForUpdate()->find($delivery->order_id);
            /** @var Delivery $locked */
            $locked = Delivery::query()->lockForUpdate()->findOrFail($delivery->id);
            abort_unless($order !== null && (int) $locked->order_id === (int) $order->id, Response::HTTP_CONFLICT, 'مرجع الطلب تغير ويتطلب مراجعة.');
            abort_unless((int) ($locked->driver?->user_id ?? 0) === $actorUserId, Response::HTTP_FORBIDDEN, 'هذه التوصيلة غير مسندة إليك.');
            abort_unless($this->orderGuard->mayProceed($order), Response::HTTP_UNPROCESSABLE_ENTITY,
                'حالة الطلب أو مصادر مخزونه أو متاجره تتطلب مراجعة قبل متابعة التوصيل.');
            $from = $locked->status;

            if (!$locked->canTransitionTo($target)) {
                throw ValidationException::withMessages(['status' => 'انتقال حالة التوصيل غير مسموح في الحالة الحالية.']);
            }

            $times = match ($target) {
                'accepted' => ['accepted_at' => now()],
                'picked_up' => ['picked_up_at' => now()],
                'out_for_delivery' => ['out_for_delivery_at' => now()],
                'arrived' => ['arrived_at' => now()],
                default => [],
            };

            $locked->update(array_merge(['status' => $target], $times));

            if ($target === 'out_for_delivery') {
                Order::query()
                    ->whereKey($locked->order_id)
                    ->whereNotIn('status', ['delivered', 'cancelled'])
                    ->update(['status' => 'shipped', 'shipped_at' => now()]);
            }

            if (in_array($target, ['failed', 'returned'], true)) {
                Order::query()
                    ->whereKey($locked->order_id)
                    ->whereNotIn('status', ['delivered', 'cancelled'])
                    ->update(['status' => $target === 'failed' ? 'failed' : 'returned']);
            }

            DeliveryStatusLog::create([
                'delivery_id' => $locked->id,
                'actor_user_id' => $actorUserId,
                'from_status' => $from,
                'to_status' => $target,
                'note' => $failureReason ?? $note,
            ]);

            $fresh = $locked->fresh()->load(['order.customer', 'order.items', 'driver.user', 'vendor.user', 'proof', 'statusLogs']);
            $this->notifications->statusChanged($fresh, $target);

            return $fresh;
        });
    }
}
