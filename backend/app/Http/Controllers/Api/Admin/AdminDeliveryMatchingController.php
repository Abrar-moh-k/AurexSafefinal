<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryMatchingLog;
use App\Models\DeliveryOffer;
use App\Services\ActivityLogger;
use App\Services\Delivery\DeliveryMatchingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Admin control panel for the hybrid courier matching engine:
 * review candidates, run/re-run matching, inspect logs and intervene manually.
 */
class AdminDeliveryMatchingController extends Controller
{
    public function __construct(private readonly DeliveryMatchingService $matching) {}

    /** Deliveries waiting for an assignment. */
    public function index(Request $request): JsonResponse
    {
        $query = Delivery::query()
            ->with(['order.customer', 'order.items', 'vendor.user'])
            ->whereIn('status', [Delivery::STATUS_UNASSIGNED, Delivery::STATUS_AWAITING_REASSIGNMENT]);

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $page = $query->orderByDesc('created_at')->paginate(min(max($request->integer('per_page', 15), 1), 100));

        return response()->json([
            'success' => true,
            'data' => $page->items()->map(static fn (Delivery $delivery): array => [
                'id' => $delivery->id,
                'order_number' => $delivery->order?->order_number,
                'status' => $delivery->status,
                'delivery_fee' => $delivery->delivery_fee !== null ? (float) $delivery->delivery_fee : null,
                'created_at' => $delivery->created_at?->toIso8601String(),
            ])->values()->all(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    /** Ranked candidates, exclusion reasons, open offers and logs for a delivery. */
    public function show(Delivery $delivery): JsonResponse
    {
        $delivery->load(['order.customer', 'order.items', 'vendor.user', 'driver.user']);

        $preview = $this->matching->preview($delivery);

        $offers = DeliveryOffer::query()->where('delivery_id', $delivery->id)->orderBy('id')->get();
        $logs = DeliveryMatchingLog::query()->where('delivery_id', $delivery->id)->orderBy('id')->get();

        return response()->json([
            'success' => true,
            'data' => [
                'delivery' => [
                    'id' => $delivery->id,
                    'order_number' => $delivery->order?->order_number,
                    'status' => $delivery->status,
                    'delivery_fee' => $delivery->delivery_fee !== null ? (float) $delivery->delivery_fee : null,
                    'driver_id' => $delivery->delivery_driver_id,
                ],
                'candidates' => $preview['candidates'],
                'excluded' => $preview['excluded'],
                'config' => $preview['config'],
                'offers' => $offers->map(static fn (DeliveryOffer $offer): array => [
                    'id' => $offer->id,
                    'driver_id' => $offer->delivery_driver_id,
                    'status' => $offer->status,
                    'score' => (float) $offer->score,
                    'rank' => (int) $offer->rank,
                    'offered_at' => $offer->offered_at?->toIso8601String(),
                    'expires_at' => $offer->expires_at?->toIso8601String(),
                    'reason' => $offer->reason,
                ])->values()->all(),
                'logs' => $logs->map(static fn (DeliveryMatchingLog $log): array => [
                    'id' => $log->id,
                    'driver_id' => $log->delivery_driver_id,
                    'event' => $log->event,
                    'excluded' => (bool) $log->excluded,
                    'exclusion_reason' => $log->exclusion_reason,
                    'candidate_rank' => (int) $log->candidate_rank,
                    'score_eta' => (float) $log->score_eta,
                    'score_rating' => (float) $log->score_rating,
                    'score_completion' => (float) $log->score_completion,
                    'score_acceptance' => (float) $log->score_acceptance,
                    'score_workload' => (float) $log->score_workload,
                    'score_gps' => (float) $log->score_gps,
                    'total_score' => (float) $log->total_score,
                    'created_at' => $log->created_at?->toIso8601String(),
                ])->values()->all(),
            ],
        ]);
    }

    public function run(Delivery $delivery): JsonResponse
    {
        $result = $this->matching->runMatching($delivery);

        return response()->json([
            'success' => true,
            'message' => $result['no_candidate'] ? 'لا يوجد مندوب مؤهل؛ تم وضع الطلب في انتظار إعادة الإسناد.' : 'تم إرسال عرض التوصيل لأفضل مندوب.',
            'data' => [
                'no_candidate' => $result['no_candidate'],
                'offer' => $result['offer'] ? [
                    'id' => $result['offer']->id,
                    'driver_id' => $result['offer']->delivery_driver_id,
                    'status' => $result['offer']->status,
                    'score' => (float) $result['offer']->score,
                    'expires_at' => $result['offer']->expires_at?->toIso8601String(),
                ] : null,
                'candidates' => $result['candidates'],
            ],
        ]);
    }

    public function rerun(Request $request, Delivery $delivery, ActivityLogger $activityLogger): JsonResponse
    {
        $result = $this->matching->rerun($delivery);
        $activityLogger->record($request, 'admin.delivery_matching.rerun', $delivery, 'تم إعادة تشغيل مطابقة التوصيل.');

        return response()->json([
            'success' => true,
            'message' => 'تم إعادة تشغيل المطابقة.',
            'data' => [
                'no_candidate' => $result['no_candidate'],
                'offer' => $result['offer'] ? ['id' => $result['offer']->id, 'driver_id' => $result['offer']->delivery_driver_id] : null,
            ],
        ]);
    }

    public function assign(Request $request, Delivery $delivery, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate([
            'delivery_driver_id' => ['required', 'integer', 'exists:delivery_drivers,id'],
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        $driver = DeliveryDriver::query()->whereKey($data['delivery_driver_id'])->firstOrFail();
        $result = $this->matching->manualAssign($delivery, $driver, (int) $request->user()->id);
        $activityLogger->record($request, 'admin.delivery_matching.manual_assign', $delivery, 'تم الإسناد اليدوي للتوصيل.', [
            'driver_id' => $driver->id,
            'reason' => $data['reason'] ?? null,
        ]);

        return response()->json([
            'success' => true,
            'message' => 'تم الإسناد اليدوي بنجاح.',
            'data' => ['delivery_id' => $result->id, 'status' => $result->status],
        ]);
    }

    /** Algorithm analytics: recent matching events across the system. */
    public function logs(Request $request): JsonResponse
    {
        $query = DeliveryMatchingLog::query()->with('driver.user')->latest();
        if ($request->filled('event')) {
            $query->where('event', $request->string('event')->toString());
        }
        if ($request->filled('delivery_id')) {
            $query->where('delivery_id', $request->integer('delivery_id'));
        }
        $page = $query->paginate(min(max($request->integer('per_page', 20), 1), 100));

        return response()->json([
            'success' => true,
            'data' => $page->items()->map(static fn (DeliveryMatchingLog $log): array => [
                'id' => $log->id,
                'delivery_id' => $log->delivery_id,
                'driver_id' => $log->delivery_driver_id,
                'driver_name' => $log->driver?->user?->name,
                'event' => $log->event,
                'excluded' => (bool) $log->excluded,
                'exclusion_reason' => $log->exclusion_reason,
                'candidate_rank' => (int) $log->candidate_rank,
                'total_score' => (float) $log->total_score,
                'created_at' => $log->created_at?->toIso8601String(),
            ])->values()->all(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }
}
