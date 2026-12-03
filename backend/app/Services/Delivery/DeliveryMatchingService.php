<?php

declare(strict_types=1);

namespace App\Services\Delivery;

use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryLocationLog;
use App\Models\DeliveryMatchingLog;
use App\Models\DeliveryOffer;
use App\Models\Order;
use App\Models\SystemSetting;
use App\Support\InventoryTransaction;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

/**
 * AurexSafe Hybrid Courier Matching Engine.
 *
 * Flow (backend-owned, never the driver app):
 *   1. a delivery enters matching (unassigned / awaiting_reassignment);
 *   2. eligible drivers are collected and non-qualifying ones excluded;
 *   3. each remaining driver is scored on a 100-point model;
 *   4. candidates are ranked descending;
 *   5. an offer is sent to the best candidate only, with a time-limited window;
 *   6. accept -> assignment is locked atomically; reject/expiry -> next candidate;
 *   7. no candidate -> awaiting_reassignment + admin alert.
 *
 * Assignment, double-accept and concurrent-offer races are prevented with
 * transactions, row locks, status checks and idempotent re-entry.
 */
class DeliveryMatchingService
{
    public function __construct(
        private readonly DeliveryNotificationService $notifications,
        private readonly DeliveryOrderGuard $orderGuard,
        private readonly DeliveryAssignmentService $assignment,
    ) {}

    /** Default algorithm configuration (overridable from SystemSetting). */
    private const DEFAULTS = [
        'matching_weight_eta' => 35,
        'matching_weight_rating' => 25,
        'matching_weight_completion' => 15,
        'matching_weight_acceptance' => 10,
        'matching_weight_workload' => 10,
        'matching_weight_gps' => 5,
        'matching_offer_minutes' => 5,
        'matching_max_attempts' => 5,
        'matching_gps_validity_minutes' => 10,
        'matching_min_score' => 0,
        'matching_coverage_km' => 50,
        'matching_max_active_deliveries' => 3,
    ];

    public function config(): array
    {
        $stored = SystemSetting::query()->whereIn('key', array_keys(self::DEFAULTS))->pluck('value', 'key');
        $config = [];
        foreach (self::DEFAULTS as $key => $default) {
            $value = $stored->get($key);
            $config[$key] = is_numeric($value) && $value !== '' ? (float) $value : $default;
        }
        return $config;
    }

    /** Weights must sum to exactly 100 (enforced on save by the admin controller). */
    public function assertWeightsSum(array $weights): void
    {
        $sum = 0.0;
        foreach ($weights as $weight) {
            $sum += (float) $weight;
        }
        if (abs($sum - 100.0) > 0.001) {
            abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'مجموع الأوزان يجب أن يساوي 100%.');
        }
    }

    /**
     * Run (or resume) matching for a delivery. Idempotent: if a pending offer
     * already exists it is returned untouched.
     *
     * @return array{offer: ?DeliveryOffer, candidates: array, no_candidate: bool}
     */
    public function runMatching(Delivery $delivery): array
    {
        $config = $this->config();

        return InventoryTransaction::run(function () use ($delivery, $config): array {
            $locked = Delivery::query()->lockForUpdate()->findOrFail($delivery->id);
            if (!in_array($locked->status, [Delivery::STATUS_UNASSIGNED, Delivery::STATUS_AWAITING_REASSIGNMENT], true)) {
                return ['offer' => null, 'candidates' => [], 'no_candidate' => false];
            }

            $pending = DeliveryOffer::query()
                ->where('delivery_id', $locked->id)
                ->where('status', DeliveryOffer::STATUS_PENDING)
                ->first();
            if ($pending !== null) {
                return ['offer' => $pending, 'candidates' => [], 'no_candidate' => false];
            }

            $candidates = $this->rankedCandidates($locked, $config);

            if ($candidates->isEmpty()) {
                $locked->update(['status' => Delivery::STATUS_AWAITING_REASSIGNMENT]);
                $this->log($locked->id, null, DeliveryMatchingLog::EVENT_NO_CANDIDATE, details: ['message' => 'لا يوجد مندوب مؤهل.']);
                $this->notifications->notifyAdmins(
                    'delivery_matching',
                    'طلب ينتظر إعادة الإسناد',
                    'لم يتم العثور على مندوب مؤهل للطلب ' . $locked->order->order_number . '. يرجى التدخل اليدوي أو إعادة تشغيل المطابقة.',
                    'delivery',
                    $locked->id,
                );
                return ['offer' => null, 'candidates' => [], 'no_candidate' => true];
            }

            $best = $candidates->first();
            $offer = $this->createOffer($locked, $best, $best['scores'], $config);

            return ['offer' => $offer, 'candidates' => $candidates->map(fn ($d) => $this->candidatePayload($d))->values()->all(), 'no_candidate' => false];
        });
    }

    /**
     * Collect eligible drivers, score and rank them descending. Drivers that
     * already have any offer for this delivery are skipped (prevents duplicates).
     *
     * @return Collection<int, array{driver: DeliveryDriver, scores: array, rank: int}>
     */
    private function rankedCandidates(Delivery $delivery, array $config): Collection
    {
        $order = $delivery->order;
        $pickupLat = (float) ($delivery->pickup_latitude ?? 0);
        $pickupLng = (float) ($delivery->pickup_longitude ?? 0);
        $hasPickup = $delivery->pickup_latitude !== null && $delivery->pickup_longitude !== null;

        $alreadyOffered = DeliveryOffer::query()
            ->where('delivery_id', $delivery->id)
            ->pluck('delivery_driver_id')
            ->all();

        $evaluated = [];
        foreach ($this->eligibleDrivers($delivery, $config) as $driver) {
            if (in_array((int) $driver->id, array_map('intval', $alreadyOffered), true)) {
                continue;
            }
            $scores = $this->scoreDriver($driver, $delivery, $order, $pickupLat, $pickupLng, $hasPickup, $config);
            $evaluated[] = ['driver' => $driver, 'scores' => $scores];
        }

        $minScore = (float) $config['matching_min_score'];
        $evaluated = array_filter($evaluated, fn (array $e): bool => $e['scores']['total'] >= $minScore);

        usort($evaluated, static fn (array $a, array $b): int => $b['scores']['total'] <=> $a['scores']['total']);

        $ranked = new Collection();
        foreach ($evaluated as $index => $entry) {
            $entry['rank'] = $index + 1;
            $ranked->push($entry);
            $this->log(
                $delivery->id,
                $entry['driver']->id,
                DeliveryMatchingLog::EVENT_EVALUATED,
                $entry['rank'],
                $entry['scores']['eta'],
                $entry['scores']['rating'],
                $entry['scores']['completion'],
                $entry['scores']['acceptance'],
                $entry['scores']['workload'],
                $entry['scores']['gps'],
                $entry['scores']['total'],
                details: $this->candidatePayload($entry['driver'], $entry['scores']),
            );
        }

        return $ranked;
    }

    /**
     * Eligibility gate. Records an exclusion reason for every rejected driver.
     *
     * @return Collection<int, DeliveryDriver>
     */
    private function eligibleDrivers(Delivery $delivery, array $config): Collection
    {
        $order = $delivery->order;
        $coverageKm = (float) $config['matching_coverage_km'];

        $drivers = DeliveryDriver::query()
            ->with('user')
            ->where('status', 'active')
            ->where('is_available', true)
            ->get();

        $eligible = new Collection();
        foreach ($drivers as $driver) {
            [$ok, $reason] = $this->checkEligibility($driver, $delivery, $order, $coverageKm);
            if (!$ok) {
                $this->log($delivery->id, $driver->id, DeliveryMatchingLog::EVENT_EXCLUDED, details: ['reason' => $reason], excluded: true);
                continue;
            }
            $eligible->push($driver);
        }

        return $eligible;
    }

    /**
     * @return array{0: bool, 1: ?string}
     */
    private function checkEligibility(DeliveryDriver $driver, Delivery $delivery, ?Order $order, float $coverageKm): array
    {
        if ($driver->user === null || $driver->user->status !== 'active') {
            return [false, 'الحساب غير معتمد أو غير نشط.'];
        }
        if (!$driver->is_available) {
            return [false, 'المندوب غير متاح حاليًا.'];
        }
        if (in_array($driver->status, ['suspended', 'rejected', 'documents_required', 'pending'], true)) {
            return [false, 'المندوب موقوف أو غير معتمد أو وثائقه ناقصة.'];
        }
        if ($driver->documents()->whereIn('review_status', ['pending', 'rejected'])->exists()) {
            return [false, 'المستندات ناقصة أو قيد المراجعة.'];
        }
        if ($driver->documents()->where('review_status', 'approved')->where('expires_at', '<', now()->toDateString())->exists()) {
            return [false, 'هناك مستندات منتهية الصلاحية.'];
        }

        // Coverage: driver city/area vs the delivery destination.
        $destination = is_array($delivery->delivery_address) ? $delivery->delivery_address : [];
        $driverCity = $driver->city;
        $destCity = $destination['city'] ?? null;
        if ($driverCity && $destCity && $driverCity !== $destCity) {
            return [false, 'خارج نطاق التغطية للمدينة.'];
        }

        // Active workload.
        $active = $driver->deliveries()->whereIn('status', Delivery::ACTIVE_STATUSES)->count();
        if ($active >= 3) {
            return [false, 'لدى المندوب التزامات تشغيلية تمنع قبول طلب إضافي.'];
        }

        // Vehicle suitability for the order (bulk flag on order items).
        if ($order !== null && $this->requiresLargeVehicle($order) && !in_array($driver->vehicle_type ?? '', ['شاحنة', 'truck', 'van', 'سيارة نقل'], true)) {
            return [false, 'نوع المركبة غير مناسب للطلب.'];
        }

        return [true, null];
    }

    private function requiresLargeVehicle(Order $order): bool
    {
        $total = 0;
        foreach ($order->items as $item) {
            $total += (int) ($item->quantity ?? 0);
        }
        return $total >= 50;
    }

    /**
     * Score a single driver on the 100-point model.
     *
     * @return array{eta: float, rating: float, completion: float, acceptance: float, workload: float, gps: float, total: float}
     */
    private function scoreDriver(DeliveryDriver $driver, Delivery $delivery, ?Order $order, float $pickupLat, float $pickupLng, bool $hasPickup, array $config): array
    {
        $eta = $this->scoreEta($driver, $pickupLat, $pickupLng, $hasPickup, $config);
        $rating = $this->scoreRating($driver, $config);
        $completion = $this->scoreCompletion($driver);
        $acceptance = $this->scoreAcceptance($driver);
        $workload = $this->scoreWorkload($driver, $config);
        $gps = $this->scoreGps($driver, $config);

        $total = ($eta * $config['matching_weight_eta']
            + $rating * $config['matching_weight_rating']
            + $completion * $config['matching_weight_completion']
            + $acceptance * $config['matching_weight_acceptance']
            + $workload * $config['matching_weight_workload']
            + $gps * $config['matching_weight_gps']) / 100.0;

        return [
            'eta' => $eta,
            'rating' => $rating,
            'completion' => $completion,
            'acceptance' => $acceptance,
            'workload' => $workload,
            'gps' => $gps,
            'total' => $total,
        ];
    }

    /** ETA — 0..1 from estimated distance to pickup. No credit for bad GPS. */
    private function scoreEta(DeliveryDriver $driver, float $pickupLat, float $pickupLng, bool $hasPickup, array $config): float
    {
        if (!$hasPickup) {
            return 0.5; // no route data: neutral, not a reward for anything
        }
        $location = $this->latestLocation($driver->id);
        if ($location === null) {
            return 0.0;
        }
        $distanceKm = $this->haversine(
            (float) $location['latitude'],
            (float) $location['longitude'],
            $pickupLat,
            $pickupLng,
        );
        if ($distanceKm <= 0) {
            return 1.0;
        }
        $maxKm = max(1.0, (float) $config['matching_coverage_km']);
        return max(0.0, min(1.0, 1.0 - ($distanceKm / $maxKm)));
    }

    /** Rating — Bayesian average blending the driver average with the system mean. */
    private function scoreRating(DeliveryDriver $driver, array $config): float
    {
        $ratings = $driver->ratings()->get();
        $count = $ratings->count();
        $avg = $count > 0 ? (float) $ratings->avg('rating') : 4.0;

        $global = 4.5;
        $priorWeight = 10.0;
        $score = (($avg * $count) + ($global * $priorWeight)) / ($count + $priorWeight);

        return max(0.0, min(1.0, $score / 5.0));
    }

    /** Completion & reliability — completed vs cancelled/failed. */
    private function scoreCompletion(DeliveryDriver $driver): float
    {
        $deliveries = $driver->deliveries();
        $completed = (int) $deliveries->where('status', 'delivered')->count();
        $cancelled = (int) $deliveries->whereIn('status', ['cancelled'])->count();
        $failed = (int) $deliveries->whereIn('status', ['failed', 'returned'])->count();
        $total = $completed + $cancelled + $failed;
        if ($total === 0) {
            return 0.7; // no history: neutral
        }
        return max(0.0, min(1.0, $completed / $total));
    }

    /** Acceptance behaviour — accepted offers vs rejected/expired. */
    private function scoreAcceptance(DeliveryDriver $driver): float
    {
        $offers = DeliveryOffer::query()->where('delivery_driver_id', $driver->id);
        $accepted = (int) $offers->where('status', DeliveryOffer::STATUS_ACCEPTED)->count();
        $declined = (int) $offers->whereIn('status', [DeliveryOffer::STATUS_REJECTED, DeliveryOffer::STATUS_EXPIRED])->count();
        $total = $accepted + $declined;
        if ($total === 0) {
            return 0.7;
        }
        return max(0.0, min(1.0, $accepted / $total));
    }

    /** Workload — fewer active deliveries score higher. */
    private function scoreWorkload(DeliveryDriver $driver, array $config): float
    {
        $active = $driver->deliveries()->whereIn('status', Delivery::ACTIVE_STATUSES)->count();
        $cap = max(1, (int) $config['matching_max_active_deliveries']);
        return max(0.0, min(1.0, 1.0 - ($active / $cap)));
    }

    /** GPS reliability — freshness + sanity of the last known location. */
    private function scoreGps(DeliveryDriver $driver, array $config): float
    {
        $location = $this->latestLocation($driver->id);
        if ($location === null) {
            return 0.0;
        }
        $accuracy = (float) ($location['accuracy'] ?? 999);
        $ageMinutes = now()->floatDiffInMinutes((string) $location['recorded_at']);
        $validity = (float) $config['matching_gps_validity_minutes'];

        $fresh = $ageMinutes <= $validity ? 1.0 : max(0.0, 1.0 - (($ageMinutes - $validity) / $validity));
        $accurate = $accuracy <= 100 ? 1.0 : max(0.0, 100.0 / $accuracy);
        $sane = $this->isSaneLocation($location) ? 1.0 : 0.0;

        return max(0.0, min(1.0, ($fresh + $accurate + $sane) / 3.0));
    }

    private function isSaneLocation(array $location): bool
    {
        $lat = (float) $location['latitude'];
        $lng = (float) $location['longitude'];
        return $lat >= -90 && $lat <= 90 && $lng >= -180 && $lng <= 180 && !($lat === 0.0 && $lng === 0.0);
    }

    private function latestLocation(int $driverId): ?array
    {
        $row = DeliveryLocationLog::query()
            ->where('delivery_driver_id', $driverId)
            ->orderByDesc('recorded_at')
            ->first();
        return $row === null ? null : $row->toArray();
    }

    private function haversine(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $earthRadius = 6371.0;
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = (sin($dLat / 2) ** 2) + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * (sin($dLng / 2) ** 2);
        return 2 * $earthRadius * asin(min(1.0, sqrt($a)));
    }

    private function createOffer(Delivery $delivery, array $candidate, array $scores, array $config): DeliveryOffer
    {
        $driver = $candidate['driver'];
        $offer = DeliveryOffer::create([
            'delivery_id' => $delivery->id,
            'delivery_driver_id' => $driver->id,
            'status' => DeliveryOffer::STATUS_PENDING,
            'score' => $scores['total'],
            'rank' => $candidate['rank'],
            'offered_at' => now(),
            'expires_at' => now()->addMinutes((int) $config['matching_offer_minutes']),
        ]);

        $this->notifications->notifyDriver(
            $driver,
            'delivery_offer',
            'عرض توصيل جديد',
            'لديك عرض توصيل للطلب ' . $delivery->order->order_number . '. قبّل العرض خلال ' . (int) $config['matching_offer_minutes'] . ' دقيقة.',
            'delivery',
            $delivery->id,
        );

        $this->log(
            $delivery->id,
            $driver->id,
            DeliveryMatchingLog::EVENT_OFFER_SENT,
            $candidate['rank'],
            $scores['eta'],
            $scores['rating'],
            $scores['completion'],
            $scores['acceptance'],
            $scores['workload'],
            $scores['gps'],
            $scores['total'],
            $offer->id,
            $this->candidatePayload($driver, $scores),
        );

        return $offer->fresh();
    }

    /**
     * Driver accepts an offer. Locks the offer and the delivery, closes any
     * competing pending offers, then performs the atomic assignment.
     */
    public function acceptOffer(DeliveryOffer $offer, int $driverUserId): Delivery
    {
        return InventoryTransaction::run(function () use ($offer, $driverUserId): Delivery {
            /** @var DeliveryOffer $locked */
            $locked = DeliveryOffer::query()->lockForUpdate()->findOrFail($offer->id);
            $driver = DeliveryDriver::query()->whereKey($locked->delivery_driver_id)->firstOrFail();

            abort_unless($driver->user_id === $driverUserId, Response::HTTP_FORBIDDEN, 'هذا العرض مخصص لمندوب آخر.');
            abort_unless($locked->isPending() && !$locked->isExpired(), Response::HTTP_CONFLICT, 'انتهت صلاحية العرض أو تم التعامل معه مسبقًا.');

            // Only one accepted offer per delivery, ever.
            abort_unless(
                !DeliveryOffer::query()->where('delivery_id', $locked->delivery_id)->where('status', DeliveryOffer::STATUS_ACCEPTED)->exists(),
                Response::HTTP_CONFLICT,
                'تم إسناد هذه التوصيلة بالفعل.',
            );

            DeliveryOffer::query()
                ->where('delivery_id', $locked->delivery_id)
                ->where('status', DeliveryOffer::STATUS_PENDING)
                ->whereKeyNot($locked->id)
                ->update(['status' => DeliveryOffer::STATUS_CANCELLED, 'responded_at' => now()]);

            $locked->update([
                'status' => DeliveryOffer::STATUS_ACCEPTED,
                'responded_at' => now(),
                'reason' => null,
            ]);

            $delivery = $this->assignment->assign(
                $locked->delivery->order,
                ['delivery_driver_id' => $driver->id],
                $driverUserId,
            );

            $this->log($locked->delivery_id, $driver->id, DeliveryMatchingLog::EVENT_ACCEPTED, $locked->rank, details: ['offer_id' => $locked->id], offerId: $locked->id);

            return $delivery;
        });
    }

    /** Driver rejects an offer; matching moves to the next candidate. */
    public function rejectOffer(DeliveryOffer $offer, int $driverUserId, ?string $reason = null): void
    {
        $deliveryId = null;
        InventoryTransaction::run(function () use ($offer, $driverUserId, $reason, &$deliveryId): void {
            /** @var DeliveryOffer $locked */
            $locked = DeliveryOffer::query()->lockForUpdate()->findOrFail($offer->id);
            $driver = DeliveryDriver::query()->whereKey($locked->delivery_driver_id)->firstOrFail();

            abort_unless($driver->user_id === $driverUserId, Response::HTTP_FORBIDDEN, 'هذا العرض مخصص لمندوب آخر.');
            abort_unless($locked->isPending(), Response::HTTP_CONFLICT, 'تم التعامل مع هذا العرض مسبقًا.');

            $locked->update([
                'status' => DeliveryOffer::STATUS_REJECTED,
                'reason' => $reason,
                'responded_at' => now(),
            ]);
            $this->log($locked->delivery_id, $driver->id, DeliveryMatchingLog::EVENT_REJECTED, $locked->rank, details: ['reason' => $reason], offerId: $locked->id);
            $deliveryId = $locked->delivery_id;
        });

        if ($deliveryId !== null) {
            $this->runMatching(Delivery::query()->find($deliveryId));
        }
    }

    /**
     * Queue-driven expiry sweep: expires stale pending offers and advances the
     * matching for each affected delivery. Does not rely on the driver app.
     */
    public function expireOffers(): int
    {
        $expired = DeliveryOffer::query()
            ->where('status', DeliveryOffer::STATUS_PENDING)
            ->where('expires_at', '<', now())
            ->get();

        foreach ($expired as $offer) {
            $deliveryId = null;
            InventoryTransaction::run(function () use ($offer, &$deliveryId): void {
                /** @var DeliveryOffer $locked */
                $locked = DeliveryOffer::query()->lockForUpdate()->findOrFail($offer->id);
                if (!$locked->isPending() || !$locked->isExpired()) {
                    return;
                }
                $locked->update([
                    'status' => DeliveryOffer::STATUS_EXPIRED,
                    'responded_at' => now(),
                    'reason' => 'انتهت مهلة العرض دون استجابة.',
                ]);
                $this->log($locked->delivery_id, $locked->delivery_driver_id, DeliveryMatchingLog::EVENT_EXPIRED, $locked->rank, details: ['reason' => 'انتهت مهلة العرض'], offerId: $locked->id);
                $deliveryId = $locked->delivery_id;
            });

            if ($deliveryId !== null) {
                $this->runMatching(Delivery::query()->find($deliveryId));
            }
        }

        return $expired->count();
    }

    /** Manual admin intervention: assign a specific eligible driver. */
    public function manualAssign(Delivery $delivery, DeliveryDriver $driver, int $adminUserId): Delivery
    {
        return InventoryTransaction::run(function () use ($delivery, $driver, $adminUserId): Delivery {
            /** @var Delivery $locked */
            $locked = Delivery::query()->lockForUpdate()->findOrFail($delivery->id);
            abort_unless(in_array($locked->status, [Delivery::STATUS_UNASSIGNED, Delivery::STATUS_AWAITING_REASSIGNMENT, Delivery::STATUS_ASSIGNED], true),
                Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن الإسناد اليدوي في هذه الحالة.');
            abort_unless($this->orderGuard->mayProceed($locked->order), Response::HTTP_UNPROCESSABLE_ENTITY, 'الطلب غير قابل للإسناد.');

            // Close any open offers so the manual assignment cannot race an offer.
            DeliveryOffer::query()->where('delivery_id', $locked->id)->where('status', DeliveryOffer::STATUS_PENDING)
                ->update(['status' => DeliveryOffer::STATUS_CANCELLED, 'responded_at' => now(), 'reason' => 'تم الإسناد اليدوي من الإدارة.']);

            $deliveryResult = $this->assignment->assign($locked->order, ['delivery_driver_id' => $driver->id], $adminUserId);
            $this->log($locked->id, $driver->id, DeliveryMatchingLog::EVENT_MANUAL, details: ['admin_user_id' => $adminUserId], offerId: null);

            return $deliveryResult;
        });
    }

    /** Admin re-runs matching (resets to unassigned then matches). */
    public function rerun(Delivery $delivery): array
    {
        return InventoryTransaction::run(function () use ($delivery): array {
            /** @var Delivery $locked */
            $locked = Delivery::query()->lockForUpdate()->findOrFail($delivery->id);
            if (!in_array($locked->status, [Delivery::STATUS_UNASSIGNED, Delivery::STATUS_AWAITING_REASSIGNMENT], true)) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن إعادة تشغيل المطابقة في هذه الحالة.');
            }
            // Clear prior attempt history so candidates can be re-considered.
            DeliveryOffer::query()->where('delivery_id', $locked->id)
                ->whereIn('status', [DeliveryOffer::STATUS_PENDING, DeliveryOffer::STATUS_REJECTED, DeliveryOffer::STATUS_EXPIRED])
                ->update(['status' => DeliveryOffer::STATUS_CANCELLED, 'responded_at' => now()]);
            $locked->update(['status' => Delivery::STATUS_UNASSIGNED]);

            return $this->runMatching($locked);
        });
    }

    /**
     * Evaluate and rank candidates for a delivery without sending an offer.
     * Used by the admin matching detail view.
     *
     * @return array{candidates: array, excluded: array, config: array}
     */
    public function preview(Delivery $delivery): array
    {
        $config = $this->config();
        $delivery->load('order.items');
        $ranked = $this->rankedCandidates($delivery, $config);

        $excluded = DeliveryMatchingLog::query()
            ->where('delivery_id', $delivery->id)
            ->where('event', DeliveryMatchingLog::EVENT_EXCLUDED)
            ->orderBy('id')
            ->get()
            ->map(static fn ($log): array => [
                'driver_id' => $log->delivery_driver_id,
                'reason' => $log->exclusion_reason,
            ])
            ->values()
            ->all();

        return [
            'candidates' => $ranked->map(fn (array $entry): array => $this->candidatePayload($entry['driver'], $entry['scores']))->values()->all(),
            'excluded' => $excluded,
            'config' => $config,
        ];
    }

    /** Candidate summary payload for admin review. */
    private function candidatePayload(DeliveryDriver $driver, ?array $scores = null): array
    {
        return [
            'driver_id' => $driver->id,
            'name' => $driver->user?->name,
            'vehicle_type' => $driver->vehicle_type,
            'city' => $driver->city,
            'score' => $scores['total'] ?? null,
            'eta_score' => $scores['eta'] ?? null,
            'rating_score' => $scores['rating'] ?? null,
            'completion_score' => $scores['completion'] ?? null,
            'acceptance_score' => $scores['acceptance'] ?? null,
            'workload_score' => $scores['workload'] ?? null,
            'gps_score' => $scores['gps'] ?? null,
        ];
    }

    private function log(
        int $deliveryId,
        ?int $driverId,
        string $event,
        int $rank = 0,
        ?float $eta = null,
        ?float $rating = null,
        ?float $completion = null,
        ?float $acceptance = null,
        ?float $workload = null,
        ?float $gps = null,
        ?float $total = null,
        ?int $offerId = null,
        ?array $details = null,
        bool $excluded = false,
    ): void {
        DeliveryMatchingLog::create([
            'delivery_id' => $deliveryId,
            'delivery_driver_id' => $driverId,
            'excluded' => $excluded,
            'exclusion_reason' => $excluded ? ($details['reason'] ?? null) : null,
            'event' => $event,
            'candidate_rank' => $rank,
            'score_eta' => $eta ?? 0,
            'score_rating' => $rating ?? 0,
            'score_completion' => $completion ?? 0,
            'score_acceptance' => $acceptance ?? 0,
            'score_workload' => $workload ?? 0,
            'score_gps' => $gps ?? 0,
            'total_score' => $total ?? 0,
            'offer_id' => $offerId,
            'details' => $details,
        ]);
    }
}
