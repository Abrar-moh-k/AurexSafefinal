<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Resources\ServiceResource;
use App\Models\Service;
use Illuminate\Http\JsonResponse;
use Symfony\Component\HttpFoundation\Response;

class ServiceController extends Controller
{
    public function show(Service $service): JsonResponse
    {
        if ($service->status !== 'approved' || $service->availability_status === 'unavailable' || $service->vendor?->status !== 'active') {
            return response()->json([
                'success' => false,
                'message' => 'Service not found or unavailable.',
            ], Response::HTTP_NOT_FOUND);
        }

        $service->load(['vendor.user', 'category']);
        $related = Service::query()
            ->with(['vendor.user', 'category'])
            ->where('status', 'approved')
            ->where('availability_status', '!=', 'unavailable')
            ->where('vendor_id', $service->vendor_id)
            ->where('category_id', $service->category_id)
            ->where('id', '!=', $service->id)
            ->latest()
            ->limit(8)
            ->get();

        return response()->json([
            'success' => true,
            'data' => [
                'service' => new ServiceResource($service),
                'related_services' => ServiceResource::collection($related),
            ],
        ]);
    }
}
