<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\DeliveryDriver;
use App\Models\DeliveryEarning;
use App\Models\DeliveryPayout;
use Illuminate\Support\Facades\DB;

/**
 * Read-only accounting snapshot. Mutators must lock the driver first and call
 * inspect(..., true) within the same transaction. Amounts are integer cents.
 */
class DeliveryPayoutLedger
{
    public static function cents(float|int|string|null $amount): int
    {
        return (int) round((float) ($amount ?? 0) * 100);
    }

    public static function money(int $cents): float
    {
        return round($cents / 100, 2);
    }

    /**
     * @return array{earnings: \Illuminate\Support\Collection, available: array<int,int>,
     * reconciliation_required: bool, paid_cents:int, in_transfer_cents:int,
     * cod_held_cents:int, payment_held_cents:int}
     */
    public function inspect(DeliveryDriver $driver, bool $lockEarnings = false): array
    {
        $query = DeliveryEarning::query()->where('delivery_driver_id', $driver->id)
            ->whereIn('status', ['pending', 'paid'])->orderBy('id')->with('delivery.order');
        if ($lockEarnings) {
            $query->lockForUpdate();
        }
        $earnings = $query->get();
        $byId = $earnings->keyBy('id');
        $active = [];
        $paid = [];
        $requiresReview = DB::table('delivery_payout_allocations as allocation')
            ->join('delivery_payouts as payout', 'payout.id', '=', 'allocation.delivery_payout_id')
            ->join('delivery_earnings as earning', 'earning.id', '=', 'allocation.delivery_earning_id')
            ->where('earning.delivery_driver_id', $driver->id)
            ->where('payout.delivery_driver_id', '!=', $driver->id)->exists();
        $paidCents = 0;
        $inTransferCents = 0;

        $payouts = DeliveryPayout::query()->where('delivery_driver_id', $driver->id)
            ->whereNotIn('status', ['rejected', 'failed'])->with('allocations')->orderBy('id')->get();
        foreach ($payouts as $payout) {
            $isPaid = in_array($payout->status, ['paid', 'completed'], true);
            if (!$isPaid && !in_array($payout->status, ['pending', 'processing'], true)) {
                $requiresReview = true;
            }
            $total = 0;
            foreach ($payout->allocations as $allocation) {
                $cents = self::cents($allocation->amount);
                $earning = $byId->get($allocation->delivery_earning_id);
                if ($cents <= 0 || $earning === null || (int) $earning->delivery_driver_id !== (int) $driver->id) {
                    $requiresReview = true;
                    continue;
                }
                $id = (int) $earning->id;
                $active[$id] = ($active[$id] ?? 0) + $cents;
                if ($isPaid) {
                    $paid[$id] = ($paid[$id] ?? 0) + $cents;
                    $paidCents += $cents;
                } else {
                    $inTransferCents += $cents;
                }
                $total += $cents;
            }
            // Legacy payouts and partial/mismatched ledgers cannot safely be
            // inferred from whole-row earning statuses. Freeze for review.
            if ($payout->allocations->isEmpty() || $total !== self::cents($payout->amount)) {
                $requiresReview = true;
            }
        }

        $available = [];
        $codHeld = 0;
        $paymentHeld = 0;
        foreach ($earnings as $earning) {
            $id = (int) $earning->id;
            $net = self::cents($earning->net_amount);
            $calculated = max(0, self::cents($earning->amount) - self::cents($earning->commission_amount)
                + self::cents($earning->bonus_amount) - self::cents($earning->deduction_amount));
            if ($earning->net_amount === null || $net < 0 || $net !== $calculated
                || ($active[$id] ?? 0) > $net
                || ($earning->status === 'paid' && ($paid[$id] ?? 0) !== $net)) {
                $requiresReview = true;
            }
            $unallocated = max(0, $net - ($active[$id] ?? 0));
            $order = $earning->delivery?->order;
            $cod = $order?->payment_method === 'cash_on_delivery';
            $settled = $order !== null && $order->payment_status === 'paid';
            if ($cod) {
                $codHeld += $unallocated;
            } elseif (!$settled) {
                $paymentHeld += $unallocated;
            } elseif ($earning->status === 'pending') {
                $available[$id] = $unallocated;
            }
            if (($active[$id] ?? 0) > 0 && ($cod || !$settled)) {
                // The payment method/status may have changed after allocation.
                $requiresReview = true;
            }
        }

        return [
            'earnings' => $earnings,
            'available' => $available,
            'reconciliation_required' => $requiresReview,
            'paid_cents' => $paidCents,
            'in_transfer_cents' => $inTransferCents,
            'cod_held_cents' => $codHeld,
            'payment_held_cents' => $paymentHeld,
        ];
    }
}
