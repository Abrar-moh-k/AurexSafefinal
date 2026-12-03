<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\DeliveryDriver;
use App\Models\DeliveryReward;

class DeliveryPerformanceService
{
    public function metrics(DeliveryDriver $driver): array
    {
        $deliveredQuery = $driver->deliveries()->where('status', 'delivered');
        $delivered = (clone $deliveredQuery)->count();
        $failed = $driver->deliveries()->whereIn('status', ['failed', 'returned'])->count();
        $cancelled = $driver->deliveries()->where('status', 'cancelled')->count();
        $accepted = $driver->deliveries()->whereNotNull('accepted_at')->count();
        $totalAssigned = $driver->deliveries()->count();
        $terminalTotal = $delivered + $failed + $cancelled;

        $completedRows = (clone $deliveredQuery)
            ->whereNotNull('delivered_at')
            ->whereNotNull('assigned_at')
            ->get(['assigned_at', 'delivered_at']);

        $onTime = $completedRows
            ->filter(static fn ($d): bool => $d->assigned_at !== null
                && $d->delivered_at !== null
                && $d->delivered_at->diffInMinutes($d->assigned_at) <= 90)
            ->count();

        $avgMinutes = $completedRows->isEmpty()
            ? null
            : round(
                $completedRows->avg(static fn ($d): int => (int) $d->assigned_at->diffInMinutes($d->delivered_at)),
                1,
            );

        $ratings = $driver->ratings();
        $avgRating = $ratings->avg('rating');

        return [
            'total_deliveries' => $totalAssigned,
            'delivered' => $delivered,
            'completed_deliveries' => $delivered,
            'failed' => $failed,
            'cancelled' => $cancelled,
            'acceptance_rate' => $totalAssigned === 0 ? null : round(($accepted / $totalAssigned) * 100, 1),
            'success_rate' => $terminalTotal === 0 ? null : round(($delivered / $terminalTotal) * 100, 1),
            'cancellation_rate' => $terminalTotal === 0 ? null : round(($cancelled / $terminalTotal) * 100, 1),
            'on_time_rate' => $delivered === 0 ? null : round(($onTime / $delivered) * 100, 1),
            'avg_delivery_minutes' => $avgMinutes,
            'rating_average' => $avgRating === null ? null : round((float) $avgRating, 2),
            'ratings_count' => $ratings->count(),
            'rewards_won' => DeliveryReward::query()
                ->where('delivery_driver_id', $driver->id)
                ->where('status', 'awarded')
                ->count(),
            'streak_days' => $this->streakDays($driver),
            'period_completed' => [
                'today' => (clone $deliveredQuery)->whereDate('delivered_at', now()->toDateString())->count(),
                'week' => (clone $deliveredQuery)->where('delivered_at', '>=', now()->startOfWeek())->count(),
                'month' => (clone $deliveredQuery)->where('delivered_at', '>=', now()->startOfMonth())->count(),
            ],
        ];
    }

    private function streakDays(DeliveryDriver $driver): int
    {
        $days = $driver->deliveries()
            ->where('status', 'delivered')
            ->whereNotNull('delivered_at')
            ->latest('delivered_at')
            ->limit(60)
            ->pluck('delivered_at')
            ->map(static fn ($date): string => $date->toDateString())
            ->unique()
            ->values();

        $streak = 0;
        $cursor = now()->startOfDay();
        foreach ($days as $day) {
            if ($day === $cursor->toDateString()) {
                $streak++;
                $cursor = $cursor->copy()->subDay();
                continue;
            }
            break;
        }

        return $streak;
    }
}
