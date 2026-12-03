<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\DeliveryDriver;
use App\Models\DeliveryShift;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;

class DeliveryShiftService
{
    public function __construct(private readonly DeliveryDocumentService $documents) {}

    public function create(array $data): DeliveryShift
    {
        $start = Carbon::parse($data['start_at']);
        $end = Carbon::parse($data['end_at']);

        if ($start->diffInMinutes($end) > 720) {
            throw ValidationException::withMessages(['end_at' => 'لا يمكن أن تتجاوز المناوبة 12 ساعة.']);
        }

        return DeliveryShift::create([
            'zone' => $data['zone'] ?? null,
            'start_at' => $start,
            'end_at' => $end,
            'status' => 'available',
        ]);
    }

    public function book(DeliveryShift $shift, DeliveryDriver $driver): DeliveryShift
    {
        return DB::transaction(function () use ($shift, $driver): DeliveryShift {
            // Different shifts have different row locks. Serialize bookings per
            // driver first, then lock the shift, so concurrent overlapping
            // bookings for the same person cannot both pass the conflict check.
            $lockedDriver = DeliveryDriver::query()->lockForUpdate()->findOrFail($driver->id);
            $fresh = DeliveryShift::query()->lockForUpdate()->findOrFail($shift->id);

            if ($fresh->status !== 'available' || $fresh->delivery_driver_id !== null) {
                throw ValidationException::withMessages(['shift' => 'هذه المناوبة لم تعد متاحة.']);
            }
            if ($fresh->start_at->isPast()) {
                throw ValidationException::withMessages(['shift' => 'لا يمكن حجز مناوبة بدأت بالفعل.']);
            }

            $conflict = DeliveryShift::query()
                ->where('delivery_driver_id', $lockedDriver->id)
                ->whereIn('status', ['booked', 'in_progress'])
                ->where(function ($q) use ($fresh): void {
                    $q->where('start_at', '<', $fresh->end_at)
                        ->where('end_at', '>', $fresh->start_at);
                })
                ->exists();

            if ($conflict) {
                throw ValidationException::withMessages(['shift' => 'لديك مناوبة أخرى متعارضة في هذا الوقت.']);
            }

            $fresh->update([
                'delivery_driver_id' => $lockedDriver->id,
                'status' => 'booked',
                'booked_at' => now(),
            ]);

            return $fresh->fresh();
        });
    }

    public function cancelBooking(DeliveryShift $shift, DeliveryDriver $driver): void
    {
        DB::transaction(function () use ($shift, $driver): void {
            DeliveryDriver::query()->lockForUpdate()->findOrFail($driver->id);
            $fresh = DeliveryShift::query()->lockForUpdate()->findOrFail($shift->id);
            abort_unless((int) $fresh->delivery_driver_id === (int) $driver->id, Response::HTTP_FORBIDDEN, 'هذه المناوبة ليست لك.');
            if ($fresh->status === 'in_progress') {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن إلغاء مناوبة قيد التنفيذ. أنهِ المهام أولًا.');
            }
            if ($fresh->status !== 'booked') {
                throw ValidationException::withMessages(['shift' => 'لا يمكن إلغاء المناوبة في حالتها الحالية.']);
            }

            $fresh->update([
                'delivery_driver_id' => null,
                'status' => 'available',
                'booked_at' => null,
                'started_at' => null,
                'ended_at' => null,
            ]);
        });
    }

    public function start(DeliveryShift $shift, DeliveryDriver $driver): DeliveryShift
    {
        return DB::transaction(function () use ($shift, $driver): DeliveryShift {
            $lockedDriver = DeliveryDriver::query()->lockForUpdate()->findOrFail($driver->id);
            $fresh = DeliveryShift::query()->lockForUpdate()->findOrFail($shift->id);
            abort_unless((int) $fresh->delivery_driver_id === (int) $lockedDriver->id, Response::HTTP_FORBIDDEN, 'هذه المناوبة ليست لك.');
            if ($fresh->status !== 'booked') {
                throw ValidationException::withMessages(['shift' => 'لا يمكن بدء هذه المناوبة في حالتها الحالية.']);
            }
            $eligibility = $this->documents->shiftEligibility($lockedDriver);
            if (!$eligibility['allowed']) {
                throw ValidationException::withMessages(['documents' => $eligibility['message']]);
            }

            $now = now();
            $fresh->update(['status' => 'in_progress', 'started_at' => $now]);
            $lockedDriver->update(['is_available' => true, 'shift_started_at' => $now]);

            return $fresh->fresh();
        });
    }

    public function end(DeliveryShift $shift, DeliveryDriver $driver): array
    {
        return DB::transaction(function () use ($shift, $driver): array {
            $lockedDriver = DeliveryDriver::query()->lockForUpdate()->findOrFail($driver->id);
            $fresh = DeliveryShift::query()->lockForUpdate()->findOrFail($shift->id);
            abort_unless((int) $fresh->delivery_driver_id === (int) $lockedDriver->id, Response::HTTP_FORBIDDEN, 'هذه المناوبة ليست لك.');
            if ($fresh->status !== 'in_progress') {
                throw ValidationException::withMessages(['shift' => 'المناوبة ليست قيد التنفيذ.']);
            }

            $active = $lockedDriver->deliveries()
                ->whereIn('status', ['assigned', 'accepted', 'picking_up', 'picked_up', 'out_for_delivery', 'arrived'])
                ->count();
            $fresh->update(['status' => 'completed', 'ended_at' => now()]);
            $lockedDriver->update(['is_available' => false, 'shift_started_at' => null]);

            return ['shift' => $fresh->fresh(), 'active_deliveries' => $active];
        });
    }
}
