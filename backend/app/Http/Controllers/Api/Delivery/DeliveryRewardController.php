<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Resources\DeliveryRewardResource;
use App\Models\DeliveryDriver;
use App\Services\Delivery\DeliveryRewardService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class DeliveryRewardController extends Controller
{
    public function __construct(private readonly DeliveryRewardService $rewards) {}

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);
        $overview = $this->rewards->overview($driver);

        return response()->json([
            'success' => true,
            'data' => [
                'active' => DeliveryRewardResource::collection($overview['active'])->resolve(),
                'history' => DeliveryRewardResource::collection($overview['history'])->resolve(),
                'total_earned' => $overview['total_earned'],
                'pending_potential' => $overview['pending_potential'],
            ],
        ]);
    }

    public function history(Request $request): JsonResponse
    {
        $driver = $this->driver($request);
        $overview = $this->rewards->overview($driver);

        return response()->json([
            'success' => true,
            'data' => DeliveryRewardResource::collection($overview['history'])->resolve(),
            'meta' => [
                'total_earned' => $overview['total_earned'],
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
