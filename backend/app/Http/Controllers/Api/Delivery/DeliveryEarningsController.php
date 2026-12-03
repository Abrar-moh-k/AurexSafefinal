<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Resources\DeliveryEarningResource;
use App\Http\Resources\DeliveryPayoutResource;
use App\Models\DeliveryDriver;
use App\Models\DeliveryEarning;
use App\Models\DeliveryPayout;
use App\Services\Delivery\DeliveryEarningsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class DeliveryEarningsController extends Controller
{
    public function __construct(private readonly DeliveryEarningsService $earnings) {}

    public function summary(Request $request): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => $this->earnings->summary($this->driver($request)),
        ]);
    }

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $query = DeliveryEarning::query()
            ->with(['delivery.order'])
            ->where('delivery_driver_id', $driver->id)
            ->latest();

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }
        if ($request->filled('from')) {
            $query->whereDate('created_at', '>=', $request->date('from')->toDateString());
        }
        if ($request->filled('to')) {
            $query->whereDate('created_at', '<=', $request->date('to')->toDateString());
        }

        $totalSum = round((float) (clone $query)->sum('amount'), 2);
        $page = $query->paginate(min(max($request->integer('per_page', 20), 1), 100));

        return response()->json([
            'success' => true,
            'data' => DeliveryEarningResource::collection($page->items())->resolve(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
                'sum' => $totalSum,
            ],
        ]);
    }

    public function transactions(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $earnings = DeliveryEarning::query()
            ->with(['delivery.order'])
            ->where('delivery_driver_id', $driver->id)
            ->latest()
            ->limit(100)
            ->get()
            ->map(static fn (DeliveryEarning $earning): array => [
                'id' => 'earning-' . $earning->id,
                'kind' => 'earning',
                'amount' => (float) $earning->amount,
                'net_amount' => $earning->resolvedNetAmount(),
                'status' => $earning->status,
                'title' => 'أرباح توصيلة #' . ($earning->delivery?->order?->order_number ?? $earning->delivery_id),
                'occurred_at' => $earning->created_at?->toIso8601String(),
            ]);

        $payouts = DeliveryPayout::query()
            ->where('delivery_driver_id', $driver->id)
            ->latest()
            ->limit(100)
            ->get()
            ->map(static fn (DeliveryPayout $payout): array => [
                'id' => 'payout-' . $payout->id,
                'kind' => 'payout',
                'amount' => -1 * (float) $payout->net_amount,
                'net_amount' => -1 * (float) $payout->net_amount,
                'status' => $payout->status,
                'title' => 'طلب تحويل #' . $payout->id,
                'occurred_at' => $payout->requested_at?->toIso8601String(),
            ]);

        $merged = $earnings->concat($payouts)->sortByDesc('occurred_at')->values()->all();

        return response()->json(['success' => true, 'data' => $merged]);
    }

    public function wallet(Request $request): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => $this->earnings->wallet($this->driver($request)),
        ]);
    }

    public function report(Request $request): JsonResponse
    {
        $period = $request->string('period', 'monthly')->toString();
        if (!in_array($period, ['daily', 'weekly', 'monthly'], true)) {
            $period = 'monthly';
        }

        return response()->json([
            'success' => true,
            'data' => $this->earnings->report($this->driver($request), $period),
        ]);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = $request->user()->deliveryDriver;
        abort_if($driver === null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير مكتمل.');
        abort_unless($driver->status === 'active', Response::HTTP_FORBIDDEN, 'حساب المندوب غير معتمد بعد.');

        return $driver;
    }

    public static function payoutPayload(DeliveryPayout $payout): array
    {
        return (new DeliveryPayoutResource($payout))->resolve();
    }
}
