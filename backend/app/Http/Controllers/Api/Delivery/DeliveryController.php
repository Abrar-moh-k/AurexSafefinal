<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Requests\Delivery\DeliveryConfirmRequest;
use App\Http\Requests\Delivery\DeliveryLocationRequest;
use App\Http\Requests\Delivery\DeliveryStatusRequest;
use App\Http\Resources\DeliveryDashboardResource;
use App\Http\Resources\DeliveryResource;
use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryEarning;
use App\Models\DeliveryShift;
use App\Services\Delivery\DeliveryDocumentService;
use App\Services\Delivery\DeliveryEarningsService;
use App\Services\Delivery\DeliveryLocationService;
use App\Services\Delivery\DeliveryNotificationService;
use App\Services\Delivery\DeliveryPerformanceService;
use App\Services\Delivery\DeliveryProofService;
use App\Services\Delivery\DeliveryStatusService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;

class DeliveryController extends Controller
{
    public function __construct(
        private readonly DeliveryNotificationService $notifications,
        private readonly DeliveryStatusService $statusService,
        private readonly DeliveryLocationService $locationService,
        private readonly DeliveryProofService $proofService,
        private readonly DeliveryDocumentService $documentService,
        private readonly DeliveryEarningsService $earningsService,
        private readonly DeliveryPerformanceService $performanceService,
    ) {}

    public function dashboard(Request $request): JsonResponse
    {
        $driver = $this->driver($request);
        $user = $request->user();

        $base = Delivery::query()->where('delivery_driver_id', $driver->id);
        $today = Delivery::query()
            ->where('delivery_driver_id', $driver->id)
            ->where('status', 'delivered')
            ->whereDate('delivered_at', now()->toDateString());

        $earningsSummary = $this->earningsService->summary($driver);
        $performance = $this->performanceService->metrics($driver);

        $currentTask = Delivery::query()
            ->with(['order.customer', 'order.items', 'vendor.user', 'proof', 'statusLogs'])
            ->where('delivery_driver_id', $driver->id)
            ->whereIn('status', Delivery::ACTIVE_STATUSES)
            ->latest('updated_at')
            ->first();

        $activeShift = DeliveryShift::query()
            ->where('delivery_driver_id', $driver->id)
            ->where('status', 'in_progress')
            ->latest('started_at')
            ->first();

        $shiftStart = $activeShift?->started_at ?? ($driver->is_available ? $driver->shift_started_at : null);

        $payload = [
            'driver_name' => $user?->name,
            'driver_email' => $user?->email,
            'driver_phone' => $user?->phone,
            'assigned' => (clone $base)->whereIn('status', Delivery::ACTIVE_STATUSES)->count(),
            'completed' => (clone $base)->where('status', 'delivered')->count(),
            'failed' => (clone $base)->whereIn('status', ['failed', 'returned'])->count(),
            'cancelled' => (clone $base)->where('status', 'cancelled')->count(),
            'today_completed' => (clone $today)->count(),
            'today_earnings' => $earningsSummary['today'],
            'week_earnings' => $earningsSummary['week'],
            'month_earnings' => $earningsSummary['month'],
            'earnings' => $earningsSummary['pending'],
            'paid_total' => $earningsSummary['paid'],
            'available_balance' => $earningsSummary['available_balance'],
            'unread_notifications' => $this->notifications->unreadCount($driver),
            'rating_average' => $performance['rating_average'],
            'success_rate' => $performance['success_rate'],
            'on_time_rate' => $performance['on_time_rate'],
            'avg_delivery_minutes' => $performance['avg_delivery_minutes'],
            'total_deliveries' => $performance['total_deliveries'],
            'is_available' => (bool) $driver->is_available,
            'shift_started_at' => $shiftStart?->toIso8601String(),
            'shift_duration_minutes' => $shiftStart !== null ? (int) $shiftStart->diffInMinutes(now()) : 0,
            'status' => $driver->status,
            'city' => $driver->city,
            'area' => $driver->area,
            'vehicle_type' => $driver->vehicle_type,
            'vehicle_number' => $driver->vehicle_number,
            'documents_expiring' => $driver->documents()
                ->whereNotNull('expires_at')
                ->whereDate('expires_at', '<=', now()->addDays(30)->toDateString())
                ->count(),
            'current_task' => $currentTask !== null ? (new DeliveryResource($currentTask))->resolve() : null,
        ];

        return response()->json([
            'success' => true,
            'data' => (new DeliveryDashboardResource($payload))->resolve(),
        ]);
    }

    public function updateAvailability(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $data = $request->validate([
            'is_available' => ['required', 'boolean'],
        ]);

        $wantsAvailable = (bool) $data['is_available'];

        if ($wantsAvailable) {
            $eligibility = $this->documentService->shiftEligibility($driver);
            if (!$eligibility['allowed']) {
                return response()->json([
                    'success' => false,
                    'message' => $eligibility['message'],
                    'code' => $eligibility['code'],
                ], Response::HTTP_UNPROCESSABLE_ENTITY);
            }
        } else {
            // Policy: prevent going offline while actively carrying an order
            // (picked_up / out_for_delivery / arrived) so customers are never stranded.
            $inTransit = $driver->deliveries()
                ->whereIn('status', ['picked_up', 'out_for_delivery', 'arrived'])
                ->count();
            if ($inTransit > 0) {
                return response()->json([
                    'success' => false,
                    'message' => "لا يمكن إيقاف المناوبة أثناء وجود {$inTransit} شحنة بحوزتك في طريق التسليم. أكمل التسليم أولًا.",
                    'code' => 'active_deliveries_in_transit',
                    'in_transit_count' => $inTransit,
                ], Response::HTTP_UNPROCESSABLE_ENTITY);
            }
        }

        $driver->update([
            'is_available' => $wantsAvailable,
            'shift_started_at' => $wantsAvailable ? ($driver->shift_started_at ?? now()) : null,
        ]);

        return response()->json([
            'success' => true,
            'message' => $driver->is_available ? 'تم تفعيل المناوبة لاستقبال المهام.' : 'تم إيقاف المناوبة مؤقتًا.',
            'data' => [
                'is_available' => (bool) $driver->is_available,
                'shift_started_at' => $driver->shift_started_at?->toIso8601String(),
            ],
        ]);
    }

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $query = Delivery::query()
            ->with(['order.customer', 'order.items', 'vendor.user', 'proof', 'statusLogs', 'rating'])
            ->where('delivery_driver_id', $driver->id);

        if ($request->filled('status')) {
            $status = $request->string('status')->toString();
            if (!in_array($status, Delivery::STATUSES, true)) {
                throw ValidationException::withMessages(['status' => 'حالة التوصيل غير معروفة.']);
            }
            $query->where('status', $status);
        }

        if ($request->filled('tab')) {
            $tab = $request->string('tab')->toString();
            match ($tab) {
                'active' => $query->whereIn('status', ['accepted', 'picking_up', 'picked_up', 'out_for_delivery', 'arrived']),
                'upcoming' => $query->where('status', 'assigned'),
                'completed' => $query->where('status', 'delivered'),
                'failed' => $query->whereIn('status', ['failed', 'returned']),
                'cancelled' => $query->where('status', 'cancelled'),
                default => null,
            };
        }

        if ($request->boolean('active_only')) {
            $query->whereIn('status', Delivery::ACTIVE_STATUSES);
        }

        if ($request->filled('q')) {
            $search = trim($request->string('q')->toString());
            $query->where(function ($sub) use ($search): void {
                $sub->whereHas('order', fn ($oq) => $oq->where('order_number', 'like', "%{$search}%"))
                    ->orWhereHas('vendor', fn ($vq) => $vq->where('store_name', 'like', "%{$search}%"))
                    ->orWhereHas('order.customer', fn ($cq) => $cq->where('name', 'like', "%{$search}%"));
            });
        }

        if ($request->filled('from')) {
            $query->whereDate('created_at', '>=', $request->date('from')->toDateString());
        }
        if ($request->filled('to')) {
            $query->whereDate('created_at', '<=', $request->date('to')->toDateString());
        }

        $sort = $request->string('sort', 'latest')->toString();
        match ($sort) {
            'oldest' => $query->oldest(),
            'fee_desc' => $query->orderByDesc('delivery_fee')->latest(),
            default => $query->latest(),
        };

        $page = $query->paginate(min(max($request->integer('per_page', 15), 1), 50));

        return response()->json([
            'success' => true,
            'data' => DeliveryResource::collection($page->items())->resolve(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function show(Request $request, Delivery $delivery): JsonResponse
    {
        $this->authorizeDriver($request, $delivery);

        return response()->json([
            'success' => true,
            'data' => (new DeliveryResource(
                $delivery->load(['order.customer', 'order.items', 'vendor.user', 'proof', 'statusLogs', 'rating'])
            ))->resolve(),
        ]);
    }

    public function updateStatus(DeliveryStatusRequest $request, Delivery $delivery): JsonResponse
    {
        $this->authorizeDriver($request, $delivery);
        $data = $request->validated();

        $updated = $this->statusService->transition(
            $delivery,
            (string) $data['status'],
            (int) $request->user()->id,
            $data['note'] ?? null,
            $data['failure_reason'] ?? null,
        );

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث حالة التوصيل.',
            'data' => (new DeliveryResource($updated))->resolve(),
        ]);
    }

    public function updateLocation(DeliveryLocationRequest $request, Delivery $delivery): JsonResponse
    {
        $driver = $this->authorizeDriver($request, $delivery);
        $data = $request->validated();
        abort_if(isset($data['expected_user_id']) && (int) $data['expected_user_id'] !== (int) $request->user()->id,
            409, 'تغير حساب المندوب؛ لم يُرسل الموقع.');
        $log = $this->locationService->record($driver, $delivery, $data);

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث موقعك الحالي.',
            'data' => [
                'delivery_id' => $delivery->id,
                'latitude' => (float) $log->latitude,
                'longitude' => (float) $log->longitude,
                'recorded_at' => $log->recorded_at?->toIso8601String(),
            ],
        ]);
    }

    public function syncLocations(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        if ($request->has('locations') && $request->has('points') && $request->input('locations') !== $request->input('points')) {
            throw \Illuminate\Validation\ValidationException::withMessages(['points' => 'أرسل مجموعة مواقع واحدة فقط أو مجموعتين متطابقتين.']);
        }
        if (!$request->has('locations') && $request->has('points')) {
            $request->merge(['locations' => $request->input('points')]);
        }

        $data = $request->validate([
            'expected_user_id' => ['nullable', 'integer', 'min:1'],
            'locations' => ['required', 'array', 'min:1', 'max:100'],
            'locations.*.delivery_id' => ['nullable', 'integer'],
            'locations.*.latitude' => ['required', 'numeric', 'between:-90,90'],
            'locations.*.longitude' => ['required', 'numeric', 'between:-180,180'],
            'locations.*.accuracy' => ['nullable', 'numeric', 'min:0', 'max:100000'],
            'locations.*.speed' => ['nullable', 'numeric', 'min:0', 'max:300'],
            'locations.*.heading' => ['nullable', 'numeric', 'between:0,360'],
            'locations.*.client_event_id' => ['nullable', 'string', 'max:100'],
            'locations.*.recorded_at' => ['nullable', 'date'],
        ]);

        abort_if(isset($data['expected_user_id']) && (int) $data['expected_user_id'] !== (int) $request->user()->id,
            409, 'تغير حساب المندوب؛ لم تتم مزامنة المواقع.');
        $result = $this->locationService->recordBatch($driver, $data['locations']);

        return response()->json([
            'success' => true,
            'message' => 'تمت مزامنة سجل المواقع بنجاح.',
            'data' => $result,
        ]);
    }

    public function confirmDelivery(DeliveryConfirmRequest $request, Delivery $delivery): JsonResponse
    {
        $this->authorizeDriver($request, $delivery);
        $result = $this->proofService->confirmWithOtp(
            $delivery,
            (string) $request->validated('otp'),
            (int) $request->user()->id,
            $request->safe()->except(['otp', 'proof_image']),
            $request->file('proof_image'),
        );

        if (!$result['ok']) {
            return response()->json(array_merge([
                'success' => false,
                'message' => $result['message'],
            ], $result['meta'] ?? []), $result['status_code']);
        }

        return response()->json([
            'success' => true,
            'message' => $result['message'],
            'data' => (new DeliveryResource($result['delivery']))->resolve(),
        ]);
    }

    public function proofImage(Request $request, Delivery $delivery): \Symfony\Component\HttpFoundation\StreamedResponse
    {
        $this->authorizeDriver($request, $delivery);
        $path = $delivery->proof?->proof_image_path;
        abort_if($path === null || !\Illuminate\Support\Facades\Storage::disk('local')->exists($path), 404);

        return \Illuminate\Support\Facades\Storage::disk('local')->response($path, null, [
            'Cache-Control' => 'private, no-store',
            'X-Content-Type-Options' => 'nosniff',
        ]);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = $request->user()->deliveryDriver;
        abort_if($driver === null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير مكتمل.');
        abort_unless($driver->status === 'active', Response::HTTP_FORBIDDEN, 'حساب المندوب غير معتمد بعد.');

        return $driver;
    }

    private function authorizeDriver(Request $request, Delivery $delivery): DeliveryDriver
    {
        $driver = $this->driver($request);
        abort_unless($driver->id === $delivery->delivery_driver_id, Response::HTTP_FORBIDDEN, 'هذه التوصيلة غير مسندة إليك.');

        return $driver;
    }
}
