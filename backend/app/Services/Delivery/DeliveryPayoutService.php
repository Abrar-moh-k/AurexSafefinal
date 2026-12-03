<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\DeliveryDriver;
use App\Models\DeliveryPayout;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class DeliveryPayoutService
{
    public const MIN_PAYOUT = 20.0;
    public const TRANSFER_FEE_RATE = 0.01;

    public function __construct(private readonly DeliveryPayoutLedger $ledger) {}

    public function requestPayout(DeliveryDriver $driver, float $amount, ?string $paymentMethod = null, ?string $idempotencyKey = null): DeliveryPayout
    {
        $key = trim((string) $idempotencyKey);
        if ($key === '' || mb_strlen($key) > 120) {
            throw ValidationException::withMessages(['idempotency_key' => 'مفتاح طلب ثابت مطلوب، وبحد أقصى 120 حرفاً.']);
        }
        $requested = DeliveryPayoutLedger::cents($amount);
        if (!is_finite($amount) || abs($amount * 100 - $requested) > 0.000001 || $requested > 999999999999) {
            throw ValidationException::withMessages(['amount' => 'يجب تحديد مبلغ صالح بحد أقصى منزلتين عشريتين.']);
        }

        return DB::transaction(function () use ($driver, $requested, $paymentMethod, $key): DeliveryPayout {
            // All payout mutations acquire this lock first, including admin
            // review, so reservations and payments cannot pass one another.
            $lockedDriver = DeliveryDriver::query()->lockForUpdate()->findOrFail($driver->id);
            if ($key !== null) {
                $existing = DeliveryPayout::query()->where('delivery_driver_id', $lockedDriver->id)
                    ->where('idempotency_key', $key)->first();
                if ($existing !== null) {
                    $sameAmount = $requested === DeliveryPayoutLedger::cents($existing->amount);
                    $sameMethod = $paymentMethod === null || $paymentMethod === $existing->payment_method;
                    abort_unless($sameAmount && $sameMethod, 409, 'مفتاح التحويل مستخدم لطلب مختلف.');
                    return $existing;
                }
            }
            $method = $paymentMethod ?? ($lockedDriver->identity_data['payout_method'] ?? null);
            if ($method === null || $method === '') {
                throw ValidationException::withMessages(['payment_method' => 'أضف طريقة استلام الأرباح من الملف الشخصي أولًا.']);
            }
            if (!in_array($method, ['bank_transfer', 'wallet', 'cash_pickup'], true)) {
                throw ValidationException::withMessages(['payment_method' => 'طريقة استلام الأرباح غير صالحة.']);
            }
            if ($requested < DeliveryPayoutLedger::cents(self::MIN_PAYOUT)) {
                throw ValidationException::withMessages(['amount' => 'الحد الأدنى لطلب السحب هو ' . self::MIN_PAYOUT . ' ريال.']);
            }

            $snapshot = $this->ledger->inspect($lockedDriver, true);
            if ($snapshot['reconciliation_required']) {
                throw ValidationException::withMessages(['amount' => 'توجد سجلات أرباح أو تحويلات قديمة تحتاج مراجعة مالية قبل السحب.']);
            }
            $available = array_sum($snapshot['available']);
            if ($requested > $available) {
                throw ValidationException::withMessages(['amount' => 'المبلغ المطلوب يتجاوز الرصيد المتاح (' . number_format(DeliveryPayoutLedger::money($available), 2) . ').']);
            }

            $fee = (int) round($requested * self::TRANSFER_FEE_RATE);
            $payout = DeliveryPayout::create([
                'delivery_driver_id' => $lockedDriver->id,
                'amount' => DeliveryPayoutLedger::money($requested),
                'fee' => DeliveryPayoutLedger::money($fee),
                'net_amount' => DeliveryPayoutLedger::money($requested - $fee),
                'payment_method' => $method,
                'reference' => 'DPO-' . now()->format('YmdHis') . '-' . bin2hex(random_bytes(8)),
                'idempotency_key' => $key,
                'status' => 'pending',
                'requested_at' => now(),
            ]);
            $remaining = $requested;
            foreach ($snapshot['available'] as $earningId => $free) {
                $take = min($remaining, $free);
                if ($take <= 0) continue;
                $payout->allocations()->create([
                    'delivery_earning_id' => $earningId,
                    'amount' => DeliveryPayoutLedger::money($take),
                ]);
                $remaining -= $take;
                if ($remaining === 0) break;
            }
            if ($remaining !== 0) {
                throw new \LogicException('Payout allocation did not match the reserved amount.');
            }
            return $payout;
        });
    }
}
