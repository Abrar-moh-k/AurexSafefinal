<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Models\DeliveryDriver;
use App\Services\Delivery\DeliveryPerformanceService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class DeliveryPerformanceController extends Controller
{
    public function __construct(private readonly DeliveryPerformanceService $performance) {}

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        return response()->json([
            'success' => true,
            'data' => $this->performance->metrics($driver),
        ]);
    }

    public function ratings(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $ratings = $driver->ratings()->with('delivery')->latest()->paginate(20);
        $distribution = $driver->ratings()
            ->selectRaw('rating, COUNT(*) as total')
            ->groupBy('rating')
            ->pluck('total', 'rating')
            ->all();

        $avg = $driver->ratings()->avg('rating');

        return response()->json([
            'success' => true,
            'data' => array_map(static fn ($rating): array => [
                'id' => $rating->id,
                'rating' => (int) $rating->rating,
                'comment' => $rating->comment,
                'delivery_id' => $rating->delivery_id,
                'created_at' => $rating->created_at?->toIso8601String(),
            ], $ratings->items()),
            'meta' => [
                'current_page' => $ratings->currentPage(),
                'last_page' => $ratings->lastPage(),
                'total' => $ratings->total(),
                'average' => $avg === null ? null : round((float) $avg, 2),
                'distribution' => $distribution,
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
}
