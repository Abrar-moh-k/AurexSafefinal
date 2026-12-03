<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Requests\Delivery\DeliveryPayoutRequest;
use App\Http\Resources\DeliveryPayoutResource;
use App\Models\DeliveryDriver;
use App\Models\DeliveryPayout;
use App\Services\Delivery\DeliveryPayoutService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class DeliveryPayoutController extends Controller
{
    public function __construct(private readonly DeliveryPayoutService $payouts) {}

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $page = DeliveryPayout::query()
            ->where('delivery_driver_id', $driver->id)
            ->latest()
            ->paginate(min(max($request->integer('per_page', 20), 1), 50));

        return response()->json([
            'success' => true,
            'data' => DeliveryPayoutResource::collection($page->items())->resolve(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function store(DeliveryPayoutRequest $request): JsonResponse
    {
        $driver = $this->driver($request);
        $data = $request->validated();
        abort_if(isset($data['client_user_id']) && (int) $data['client_user_id'] !== (int) $request->user()->id,
            Response::HTTP_CONFLICT, 'تغيّر الحساب؛ أعد تسجيل الدخول بالحساب الأصلي للتحقق من طلب التحويل.');

        $created = $this->payouts->requestPayout(
            $driver,
            (float) $data['amount'],
            $data['payment_method'] ?? null,
            $data['idempotency_key'] ?? null,
        );

        return response()->json([
            'success' => true,
            'message' => $created->wasRecentlyCreated
                ? 'تم إرسال طلب التحويل وسيتم مراجعته من الإدارة.'
                : 'تمت إعادة نتيجة طلب التحويل السابق.',
            'data' => (new DeliveryPayoutResource($created))->resolve(),
        ], $created->wasRecentlyCreated ? Response::HTTP_CREATED : Response::HTTP_OK);
    }

    public function show(Request $request, int $payout): JsonResponse
    {
        $driver = $this->driver($request);
        $model = DeliveryPayout::query()
            ->where('delivery_driver_id', $driver->id)
            ->findOrFail($payout);

        return response()->json([
            'success' => true,
            'data' => (new DeliveryPayoutResource($model))->resolve(),
        ]);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = $request->user()->deliveryDriver;
        abort_if($driver === null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير مكتمل.');
        abort_unless($driver->status === 'active', Response::HTTP_FORBIDDEN, 'حساب المندوب غير معتمد بعد.');

        return $driver;
    }
}
