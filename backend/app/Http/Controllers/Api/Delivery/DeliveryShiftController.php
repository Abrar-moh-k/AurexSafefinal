<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Requests\Delivery\DeliveryShiftRequest;
use App\Http\Resources\DeliveryShiftResource;
use App\Models\DeliveryDriver;
use App\Models\DeliveryShift;
use App\Services\Delivery\DeliveryShiftService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class DeliveryShiftController extends Controller
{
    public function __construct(private readonly DeliveryShiftService $shifts) {}

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $query = DeliveryShift::query()
            ->where(function ($q) use ($driver): void {
                $q->whereNull('delivery_driver_id')->orWhere('delivery_driver_id', $driver->id);
            })
            ->where('end_at', '>=', now())
            ->orderBy('start_at');

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        return response()->json([
            'success' => true,
            'data' => $query->limit(60)->get()->map(static fn (DeliveryShift $shift): array => self::payload($shift, $driver->id))->all(),
        ]);
    }

    public function store(DeliveryShiftRequest $request): JsonResponse
    {
        $this->requireAdmin($request);
        $shift = $this->shifts->create($request->validated());

        return response()->json([
            'success' => true,
            'message' => 'تم إنشاء المناوبة.',
            'data' => self::payload($shift, null),
        ], Response::HTTP_CREATED);
    }

    public function show(Request $request, DeliveryShift $shift): JsonResponse
    {
        $driver = $this->driver($request);
        $this->guardShiftOwnership($shift, $driver);

        return response()->json([
            'success' => true,
            'data' => self::payload($shift, $driver->id),
        ]);
    }

    public function book(Request $request, DeliveryShift $shift): JsonResponse
    {
        $driver = $this->driver($request);
        $result = $this->shifts->book($shift, $driver);

        return response()->json([
            'success' => true,
            'message' => 'تم حجز المناوبة بنجاح.',
            'data' => self::payload($result, $driver->id),
        ]);
    }

    public function cancelBooking(Request $request, DeliveryShift $shift): JsonResponse
    {
        $driver = $this->driver($request);
        $this->guardShiftOwnership($shift, $driver);
        $this->shifts->cancelBooking($shift, $driver);

        return response()->json(['success' => true, 'message' => 'تم إلغاء حجز المناوبة.']);
    }

    public function start(Request $request, DeliveryShift $shift): JsonResponse
    {
        $driver = $this->driver($request);
        $this->guardShiftOwnership($shift, $driver);
        $started = $this->shifts->start($shift, $driver);

        return response()->json([
            'success' => true,
            'message' => 'بدأت المناوبة، أنت الآن متاح لاستقبال المهام.',
            'data' => self::payload($started, $driver->id),
        ]);
    }

    public function end(Request $request, DeliveryShift $shift): JsonResponse
    {
        $driver = $this->driver($request);
        $this->guardShiftOwnership($shift, $driver);
        $result = $this->shifts->end($shift, $driver);
        $active = (int) $result['active_deliveries'];

        return response()->json([
            'success' => true,
            'message' => $active > 0
                ? "انتهت المناوبة. لديك {$active} توصيلة غير مكتملة ما زالت مسندة إليك."
                : 'انتهت المناوبة بنجاح.',
            'data' => self::payload($result['shift'], $driver->id),
        ]);
    }

    public function history(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $shifts = DeliveryShift::query()
            ->where('delivery_driver_id', $driver->id)
            ->whereIn('status', ['completed', 'missed', 'booked', 'in_progress'])
            ->latest('start_at')
            ->paginate(min(max($request->integer('per_page', 20), 1), 50));

        $workedMinutes = DeliveryShift::query()
            ->where('delivery_driver_id', $driver->id)
            ->whereNotNull('started_at')
            ->whereNotNull('ended_at')
            ->get()
            ->sum(static fn (DeliveryShift $shift): int => (int) $shift->started_at->diffInMinutes($shift->ended_at));

        return response()->json([
            'success' => true,
            'data' => array_map(static fn (DeliveryShift $shift): array => self::payload($shift, $driver->id), $shifts->items()),
            'meta' => [
                'current_page' => $shifts->currentPage(),
                'last_page' => $shifts->lastPage(),
                'total' => $shifts->total(),
                'completed' => DeliveryShift::query()->where('delivery_driver_id', $driver->id)->where('status', 'completed')->count(),
                'total_worked_hours' => round($workedMinutes / 60, 2),
            ],
        ]);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = $request->user()->deliveryDriver;
        abort_if($driver === null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير مكتمل.');
        abort_unless($driver->status === 'active', Response::HTTP_FORBIDDEN, 'حساب المندوب غير معتمد بعد.');

        return $driver;
    }

    private function guardShiftOwnership(DeliveryShift $shift, DeliveryDriver $driver): void
    {
        abort_unless($shift->delivery_driver_id === $driver->id, Response::HTTP_FORBIDDEN, 'هذه المناوبة ليست لك.');
    }

    private function requireAdmin(Request $request): void
    {
        abort_unless($request->user()?->isAdmin() === true, Response::HTTP_FORBIDDEN, 'هذه العملية للإدارة فقط.');
    }

    public static function payload(DeliveryShift $shift, ?int $driverId): array
    {
        return (new DeliveryShiftResource($shift, $driverId))->resolve();
    }
}
