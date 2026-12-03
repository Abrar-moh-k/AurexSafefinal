<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Models\DeliveryDriver;
use App\Models\DeliveryOffer;
use App\Services\Delivery\DeliveryMatchingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Driver-facing view of matching offers. Drivers can only see and respond to
 * offers addressed to them; assignment is always decided by the backend.
 */
class DeliveryOfferController extends Controller
{
    public function __construct(private readonly DeliveryMatchingService $matching) {}

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $offers = DeliveryOffer::query()
            ->where('delivery_driver_id', $driver->id)
            ->with(['delivery.order.customer', 'delivery.order.items', 'delivery.vendor.user'])
            ->orderByDesc('created_at')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $offers->map(static fn (DeliveryOffer $offer): array => [
                'id' => $offer->id,
                'delivery_id' => $offer->delivery_id,
                'status' => $offer->status,
                'score' => (float) $offer->score,
                'rank' => (int) $offer->rank,
                'offered_at' => $offer->offered_at?->toIso8601String(),
                'expires_at' => $offer->expires_at?->toIso8601String(),
                'responded_at' => $offer->responded_at?->toIso8601String(),
                'reason' => $offer->reason,
                'is_expired' => $offer->isExpired(),
                'delivery' => [
                    'id' => $offer->delivery_id,
                    'order_number' => $offer->delivery?->order?->order_number,
                    'status' => $offer->delivery?->status,
                    'delivery_fee' => $offer->delivery?->delivery_fee !== null ? (float) $offer->delivery->delivery_fee : null,
                ],
            ])->values()->all(),
        ]);
    }

    public function accept(Request $request, DeliveryOffer $offer): JsonResponse
    {
        $driver = $this->driver($request);
        abort_unless((int) $offer->delivery_driver_id === $driver->id, Response::HTTP_FORBIDDEN, 'هذا العرض غير مخصص لك.');

        $delivery = $this->matching->acceptOffer($offer, (int) $request->user()->id);

        return response()->json([
            'success' => true,
            'message' => 'تم قبول العرض وتأكيد الإسناد.',
            'data' => ['delivery_id' => $delivery->id, 'status' => $delivery->status],
        ]);
    }

    public function reject(Request $request, DeliveryOffer $offer): JsonResponse
    {
        $driver = $this->driver($request);
        abort_unless((int) $offer->delivery_driver_id === $driver->id, Response::HTTP_FORBIDDEN, 'هذا العرض غير مخصص لك.');

        $reason = trim((string) ($request->string('reason')->toString() ?: ''));
        $this->matching->rejectOffer($offer, (int) $request->user()->id, $reason !== '' ? $reason : null);

        return response()->json(['success' => true, 'message' => 'تم رفض العرض.']);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = DeliveryDriver::query()->where('user_id', $request->user()->id)->first();
        abort_unless($driver !== null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير موجود.');
        abort_unless($driver->status === 'active', Response::HTTP_FORBIDDEN, 'حساب المندوب غير معتمد بعد.');

        return $driver;
    }
}
