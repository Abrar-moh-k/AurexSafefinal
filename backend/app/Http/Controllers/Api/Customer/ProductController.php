<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductResource;
use App\Models\Product;
use Illuminate\Http\JsonResponse;
use Symfony\Component\HttpFoundation\Response;

class ProductController extends Controller
{
    public function show(Product $product): JsonResponse
    {
        if ($product->status !== 'approved') {
            return response()->json([
                'success' => false,
                'message' => 'Product not found.',
            ], Response::HTTP_NOT_FOUND);
        }

        $product->load(['vendor', 'category', 'variants' => fn ($query) => $query->where('is_active', true)->orderBy('id')]);
        $related = Product::query()
            ->with(['vendor', 'category'])
            ->where('status', 'approved')
            ->where('category_id', $product->category_id)
            ->where('id', '!=', $product->id)
            ->latest()
            ->limit(8)
            ->get();

        return response()->json([
            'success' => true,
            'data' => [
                'product' => new ProductResource($product),
                'related_products' => ProductResource::collection($related),
            ],
        ]);
    }
}
