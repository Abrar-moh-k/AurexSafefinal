<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductResource;
use App\Http\Resources\ServiceResource;
use App\Models\Vendor;
use Illuminate\Http\JsonResponse;
use Symfony\Component\HttpFoundation\Response;

class VendorStoreController extends Controller
{
    public function show(Vendor $vendor): JsonResponse
    {
        if (!in_array($vendor->status, ['active', 'approved'], true)) {
            return response()->json([
                'success' => false,
                'message' => 'المتجر غير متاح حاليًا.',
            ], Response::HTTP_NOT_FOUND);
        }

        $vendor->loadMissing('user:id,name,phone');

        $products = $vendor->products()
            ->with(['vendor', 'category'])
            ->where('status', 'approved')
            ->latest()
            ->get();

        $services = $vendor->services()
            ->with(['vendor', 'category'])
            ->where('status', 'approved')
            ->where('availability_status', '!=', 'unavailable')
            ->latest()
            ->get();

        $ratedItems = $products->concat($services)->filter(static fn ($item): bool => (float) $item->rating > 0);
        $avgRating = $ratedItems->isNotEmpty()
            ? round((float) $ratedItems->avg(static fn ($item): float => (float) $item->rating), 1)
            : 0.0;
        $reviewsCount = (int) $products->sum('reviews_count') + (int) $services->sum('reviews_count');

        return response()->json([
            'success' => true,
            'data' => [
                'vendor' => [
                    'id' => $vendor->id,
                    'name' => $vendor->store_name,
                    'description' => $vendor->store_description,
                    'business_type' => $vendor->business_type,
                    'logo_url' => $vendor->logo_url,
                    'rating' => $avgRating,
                    'reviews_count' => $reviewsCount,
                    'products_count' => $products->count(),
                    'services_count' => $services->count(),
                ],
                'products' => ProductResource::collection($products)->resolve(),
                'services' => ServiceResource::collection($services)->resolve(),
            ],
        ]);
    }
}
