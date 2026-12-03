<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\DeliveryDriver;
use App\Models\DeliveryReward;

class DeliveryRewardService
{
    public function __construct(private readonly DeliveryNotificationService $notifications) {}

    /**
     * Advance active milestone/bonus reward campaigns for the driver whenever a
     * delivery is legitimately confirmed via OTP. Never driven by client input.
     */
    public function recordCompletedDelivery(DeliveryDriver $driver): void
    {
        $now = now();
        $activeRewards = DeliveryReward::query()
            ->where('delivery_driver_id', $driver->id)
            ->where('status', 'pending')
            ->where(function ($q) use ($now): void {
                $q->whereNull('starts_at')->orWhere('starts_at', '<=', $now);
            })
            ->where(function ($q) use ($now): void {
                $q->whereNull('ends_at')->orWhere('ends_at', '>=', $now);
            })
            ->lockForUpdate()
            ->get();

        foreach ($activeRewards as $reward) {
            if ((float) $reward->target <= 0) {
                continue;
            }
            $next = (float) $reward->progress + 1.0;
            $achieved = $next >= (float) $reward->target;

            $reward->update([
                'progress' => min($next, (float) $reward->target),
                'status' => $achieved ? 'awarded' : 'pending',
                'awarded_at' => $achieved ? $now : null,
            ]);

            if ($achieved) {
                $this->notifications->notifyDriver(
                    $driver,
                    'reward',
                    'تهانينا! حققت هدف المكافأة',
                    "أكملت هدف ({$reward->title}) واستحققت مكافأة بقيمة " . number_format((float) $reward->amount, 2) . ' ر.س.',
                    'delivery_reward',
                    $reward->id,
                );
            }
        }
    }

    public function overview(DeliveryDriver $driver): array
    {
        $active = DeliveryReward::query()
            ->where('delivery_driver_id', $driver->id)
            ->where('status', 'pending')
            ->latest()
            ->get();

        $history = DeliveryReward::query()
            ->where('delivery_driver_id', $driver->id)
            ->whereIn('status', ['awarded', 'expired'])
            ->latest()
            ->limit(50)
            ->get();

        return [
            'active' => $active,
            'history' => $history,
            'total_earned' => round((float) DeliveryReward::query()
                ->where('delivery_driver_id', $driver->id)
                ->where('status', 'awarded')
                ->sum('amount'), 2),
            'pending_potential' => round((float) $active->sum('amount'), 2),
        ];
    }
}
