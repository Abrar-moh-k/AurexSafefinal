<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryEarning;
use App\Models\DeliveryPayout;
use App\Models\DeliveryReward;
use Illuminate\Support\Facades\DB;

class DeliveryEarningsService
{
    public const PLATFORM_FEE_PERCENT = 10.0;

    public function __construct(private readonly DeliveryPayoutLedger $ledger) {}

    public function recordForCompletedDelivery(Delivery $delivery): DeliveryEarning
    {
        $gross = round((float) ($delivery->delivery_fee ?? 0), 2);
        $commission = round($gross * (self::PLATFORM_FEE_PERCENT / 100.0), 2);
        $net = round(max($gross - $commission, 0), 2);

        return DeliveryEarning::firstOrCreate(
            ['delivery_id' => $delivery->id],
            [
                'delivery_driver_id' => $delivery->delivery_driver_id,
                'amount' => $gross,
                'commission_amount' => $commission,
                'bonus_amount' => 0,
                'deduction_amount' => 0,
                'net_amount' => $net,
                'status' => 'pending',
            ],
        );
    }

    public function summary(DeliveryDriver $driver): array
    {
        // Serialize this snapshot with the same per-driver lock used by payout
        // request/review; a UI must not see a half-applied allocation.
        return DB::transaction(function () use ($driver): array {
            $lockedDriver = DeliveryDriver::query()->lockForUpdate()->findOrFail($driver->id);
            $snapshot = $this->ledger->inspect($lockedDriver);
            $rows = $snapshot['earnings'];
            $sumNet = static fn ($items): int => (int) $items->sum(static fn (DeliveryEarning $earning): int => max(0, DeliveryPayoutLedger::cents($earning->net_amount)));
            $total = $sumNet($rows);
            $paid = $snapshot['paid_cents'];
            $today = $sumNet($rows->filter(static fn (DeliveryEarning $e): bool => $e->created_at?->isToday() ?? false));
            $week = $sumNet($rows->filter(static fn (DeliveryEarning $e): bool => $e->created_at?->gte(now()->startOfWeek()) ?? false));
            $month = $sumNet($rows->filter(static fn (DeliveryEarning $e): bool => $e->created_at?->gte(now()->startOfMonth()) ?? false));
            $year = $sumNet($rows->filter(static fn (DeliveryEarning $e): bool => $e->created_at?->gte(now()->startOfYear()) ?? false));
            $deductions = (int) $rows->sum(static fn (DeliveryEarning $e): int => DeliveryPayoutLedger::cents($e->deduction_amount));
            $bonus = (int) $rows->sum(static fn (DeliveryEarning $e): int => DeliveryPayoutLedger::cents($e->bonus_amount));
            $campaignBonus = (float) DeliveryReward::query()->where('delivery_driver_id', $lockedDriver->id)
                ->where('status', 'awarded')->sum('amount');
            $withdrawn = (float) DeliveryPayout::query()->where('delivery_driver_id', $lockedDriver->id)
                ->whereIn('status', ['paid', 'completed'])->sum('net_amount');
            $available = $snapshot['reconciliation_required'] ? 0 : array_sum($snapshot['available']);

            return [
                'total_earnings' => DeliveryPayoutLedger::money($total),
                'pending' => DeliveryPayoutLedger::money(max(0, $total - $paid)),
                'paid' => DeliveryPayoutLedger::money($paid),
                'today' => DeliveryPayoutLedger::money($today),
                'week' => DeliveryPayoutLedger::money($week),
                'month' => DeliveryPayoutLedger::money($month),
                'year' => DeliveryPayoutLedger::money($year),
                'bonuses' => DeliveryPayoutLedger::money($bonus) + round($campaignBonus, 2),
                'deductions' => DeliveryPayoutLedger::money($deductions),
                'withdrawn' => round($withdrawn, 2),
                'in_transfer' => DeliveryPayoutLedger::money($snapshot['in_transfer_cents']),
                // Fees on COD deliveries are not a cash collection ledger.
                'cash_collected' => null,
                'cod_earnings_held' => DeliveryPayoutLedger::money($snapshot['cod_held_cents']),
                'pending_payment_earnings' => DeliveryPayoutLedger::money($snapshot['payment_held_cents']),
                'available_balance' => DeliveryPayoutLedger::money($available),
                'reconciliation_required' => $snapshot['reconciliation_required'],
                'campaign_rewards_withdrawable' => false,
                'payout_min' => DeliveryPayoutService::MIN_PAYOUT,
                'platform_fee_percent' => self::PLATFORM_FEE_PERCENT,
                'currency' => 'SAR',
            ];
        });
    }

    public function wallet(DeliveryDriver $driver): array
    {
        $summary = $this->summary($driver);
        $method = $driver->identity_data['payout_method'] ?? null;

        return [
            'balance' => $summary['available_balance'],
            'pending_balance' => $summary['pending'],
            'earned_total' => $summary['total_earnings'],
            'paid_total' => $summary['paid'],
            'in_transfer' => $summary['in_transfer'],
            'cash_collected' => $summary['cash_collected'],
            'cod_earnings_held' => $summary['cod_earnings_held'],
            'pending_payment_earnings' => $summary['pending_payment_earnings'],
            'reconciliation_required' => $summary['reconciliation_required'],
            'campaign_rewards_withdrawable' => $summary['campaign_rewards_withdrawable'],
            'bonuses' => $summary['bonuses'],
            'deductions' => $summary['deductions'],
            'payout_min' => DeliveryPayoutService::MIN_PAYOUT,
            'payout_method' => $method,
            'payout_account_masked' => $driver->identity_data['payout_account_masked'] ?? null,
            'has_payout_method' => $method !== null && $method !== '',
            'currency' => 'SAR',
        ];
    }

    public function report(DeliveryDriver $driver, string $period = 'monthly'): array
    {
        $since = match ($period) {
            'daily' => now()->startOfDay(),
            'weekly' => now()->startOfWeek(),
            default => now()->startOfMonth(),
        };

        $rows = DeliveryEarning::query()
            ->with('delivery.order')
            ->where('delivery_driver_id', $driver->id)
            ->where('created_at', '>=', $since)
            ->latest()
            ->get();

        $gross = (float) $rows->sum('amount');
        $commission = (float) $rows->sum('commission_amount');
        $bonuses = (float) $rows->sum('bonus_amount');
        $deductions = (float) $rows->sum('deduction_amount');

        return [
            'period' => $period,
            'from' => $since->toIso8601String(),
            'to' => now()->toIso8601String(),
            'count' => $rows->count(),
            'deliveries_count' => $rows->count(),
            'gross_total' => round($gross, 2),
            'commission_total' => round($commission, 2),
            'bonuses_total' => round($bonuses, 2),
            'deductions_total' => round($deductions, 2),
            'net_total' => round(max($gross - $commission + $bonuses - $deductions, 0), 2),
            'currency' => 'SAR',
        ];
    }
}
