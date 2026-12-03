<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Requests\CustomerSearchRequest;
use App\Http\Resources\ProductResource;
use App\Http\Resources\ServiceResource;
use App\Models\Category;
use App\Models\Product;
use App\Models\Service;
use App\Models\Vendor;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Collection;

class SearchController extends Controller
{
    public function index(CustomerSearchRequest $request): JsonResponse
    {
        $keyword = trim($request->string('q')->toString());
        $type = $request->string('type')->toString() ?: 'all';
        $limit = (int) ($request->integer('limit') ?: 10);
        $page = (int) ($request->integer('page') ?: 1);

        // Resolve the taxonomy scope: section / sub-category / category.
        // A section or sub-category expands to the set of descendant category ids.
        $scopeIds = $this->resolveCategoryScope($request);

        $items = collect();

        if (in_array($type, ['all', 'product'], true)) {
            $products = Product::query()
                ->with(['vendor', 'category'])
                ->where('status', 'approved')
                ->where(function ($builder) use ($keyword): void {
                    $builder
                        ->where('name', 'like', "%{$keyword}%")
                        ->orWhere('description', 'like', "%{$keyword}%")
                        ->orWhere('brand', 'like', "%{$keyword}%")
                        ->orWhereHas('vendor', fn ($vendor) => $vendor->where('store_name', 'like', "%{$keyword}%"));
                })
                ->when($scopeIds !== null, fn ($builder) => $builder->where(function ($q) use ($scopeIds): void {
                    $q->whereIn('category_id', $scopeIds)
                        ->orWhereHas('categories', fn ($c) => $c->whereIn('categories.id', $scopeIds));
                }))
                ->when($request->filled('brand'), fn ($builder) => $builder->where('brand', $request->string('brand')->toString()))
                ->when($request->filled('city'), fn ($builder) => $builder->whereHas(
                    'vendor',
                    fn ($v) => $v->where('city', $request->string('city')->toString())
                ))
                ->when($request->input('verified_vendor') === true || $request->input('verified_vendor') === '1', fn ($builder) => $builder->whereHas(
                    'vendor',
                    fn ($v) => $v->whereNotNull('email_verified_at')->whereNotNull('phone_verified_at')
                ))
                ->when($request->input('availability') === 'available', fn ($builder) => $builder->where('stock_quantity', '>', 0))
                ->when($request->input('availability') === 'unavailable', fn ($builder) => $builder->where('stock_quantity', '<=', 0))
                ->when($request->input('bestseller') === true || $request->input('bestseller') === '1', fn ($builder) => $builder->where('is_best_seller', true))
                ->when($request->input('offers') === true || $request->input('offers') === '1', fn ($builder) => $builder->where('is_promotion_active', true))
                ->when($request->filled('min_price'), fn ($builder) => $builder->where('price', '>=', $request->input('min_price')))
                ->when($request->filled('max_price'), fn ($builder) => $builder->where('price', '<=', $request->input('max_price')))
                ->when($this->hasVendorRatingFilter($request), function ($builder) use ($request): void {
                    $builder->whereHas('vendor', $this->vendorRatingConstraint($request));
                })
                ->get()
                ->map(fn (Product $product): array => [
                    'item' => ProductResource::make($product)->resolve(),
                    'type' => 'product',
                    'sort_price' => (float) $product->price,
                    'sort_rating' => (float) $product->rating,
                    'sort_date' => $product->created_at?->timestamp ?? 0,
                ]);

            $items = $items->concat($products);
        }

        if (in_array($type, ['all', 'service'], true)) {
            $services = Service::query()
                ->with(['vendor', 'category'])
                ->where('status', 'approved')
                ->where(function ($builder) use ($keyword): void {
                    $builder
                        ->where('name', 'like', "%{$keyword}%")
                        ->orWhere('description', 'like', "%{$keyword}%")
                        ->orWhereHas('vendor', fn ($vendor) => $vendor->where('store_name', 'like', "%{$keyword}%"));
                })
                ->when($scopeIds !== null, fn ($builder) => $builder->where(function ($q) use ($scopeIds): void {
                    $q->whereIn('category_id', $scopeIds)
                        ->orWhereHas('categories', fn ($c) => $c->whereIn('categories.id', $scopeIds));
                }))
                ->when($request->filled('city'), fn ($builder) => $builder->whereHas(
                    'vendor',
                    fn ($v) => $v->where('city', $request->string('city')->toString())
                ))
                ->when($request->input('verified_vendor') === true || $request->input('verified_vendor') === '1', fn ($builder) => $builder->whereHas(
                    'vendor',
                    fn ($v) => $v->whereNotNull('email_verified_at')->whereNotNull('phone_verified_at')
                ))
                ->when($request->filled('min_price'), fn ($builder) => $builder->where('price', '>=', $request->input('min_price')))
                ->when($request->filled('max_price'), fn ($builder) => $builder->where('price', '<=', $request->input('max_price')))
                ->get()
                ->map(fn (Service $service): array => [
                    'item' => ServiceResource::make($service)->resolve(),
                    'type' => 'service',
                    'sort_price' => (float) $service->price,
                    'sort_rating' => (float) $service->rating,
                    'sort_date' => $service->created_at?->timestamp ?? 0,
                ]);

            $items = $items->concat($services);
        }

        if ($type === 'all' || $type === 'vendor') {
            $vendors = Vendor::query()
                ->where('status', 'active')
                ->where('store_name', 'like', "%{$keyword}%")
                ->when($request->filled('city'), fn ($builder) => $builder->where('city', $request->string('city')->toString()))
                ->when($request->input('verified_vendor') === true || $request->input('verified_vendor') === '1', fn ($builder) => $builder->whereNotNull('email_verified_at')->whereNotNull('phone_verified_at'))
                ->when($this->hasVendorRatingFilter($request), function ($builder) use ($request): void {
                    $builder->where($this->vendorRatingConstraint($request));
                })
                ->get()
                ->map(fn (Vendor $vendor): array => [
                    'item' => [
                        'id' => $vendor->id,
                        'type' => 'vendor',
                        'name' => $vendor->store_name,
                        'description' => null,
                        'price' => null,
                        'currency' => 'SAR',
                        'image_url' => $vendor->logo_url,
                        'rating' => null,
                        'reviews_count' => 0,
                        'vendor' => ['id' => $vendor->id, 'name' => $vendor->store_name],
                        'category' => null,
                    ],
                    'type' => 'vendor',
                    'sort_price' => 0,
                    'sort_rating' => 0,
                    'sort_date' => $vendor->created_at?->timestamp ?? 0,
                ]);

            $items = $items->concat($vendors);
        }

        $sort = $request->string('sort')->toString() ?: 'newest';
        $items = $this->sortItems($items, $sort);
        $total = $items->count();
        $offset = ($page - 1) * $limit;
        $pageItems = $items->slice($offset, $limit)->values()->pluck('item');

        return response()->json([
            'success' => true,
            'data' => $pageItems,
            'meta' => [
                'current_page' => $page,
                'per_page' => $limit,
                'last_page' => max(1, (int) ceil($total / $limit)),
                'total' => $total,
            ],
        ]);
    }

    /**
     * Resolve section_id / sub_category_id / category_id into a flat list of
     * category ids (the node itself plus all descendants). Returns null when no
     * taxonomy filter is supplied so the query is left untouched.
     */
    private function resolveCategoryScope(\Illuminate\Http\Request $request): ?array
    {
        $nodeId = null;
        if ($request->filled('section_id')) {
            $nodeId = $request->integer('section_id');
        } elseif ($request->filled('sub_category_id')) {
            $nodeId = $request->integer('sub_category_id');
        } elseif ($request->filled('category_id')) {
            $nodeId = $request->integer('category_id');
        }

        if ($nodeId === null) {
            return null;
        }

        $category = Category::query()->find($nodeId);
        if ($category === null) {
            return [$nodeId];
        }

        $ids = [$category->id];
        $stack = [$category->id];

        while ($stack !== []) {
            $current = array_pop($stack);
            $childIds = Category::query()
                ->where('parent_id', $current)
                ->pluck('id')
                ->all();
            foreach ($childIds as $id) {
                if (!in_array($id, $ids, true)) {
                    $ids[] = $id;
                    $stack[] = $id;
                }
            }
        }

        return $ids;
    }

    private function hasVendorRatingFilter(\Illuminate\Http\Request $request): bool
    {
        return $request->filled('min_vendor_rating');
    }

    /**
     * Builds a constraint comparing a vendor's average product/service review
     * rating against the requested minimum. Uses a correlated subquery because
     * vendors do not store a denormalised rating column.
     */
    private function vendorRatingConstraint(\Illuminate\Http\Request $request): \Closure
    {
        return fn ($vendor) => $vendor->whereRaw(
            '(SELECT AVG(r.rating) FROM reviews r WHERE r.status = ? AND ((r.reviewable_type = ? AND r.reviewable_id IN (SELECT id FROM products WHERE vendor_id = vendors.id)) OR (r.reviewable_type = ? AND r.reviewable_id IN (SELECT id FROM services WHERE vendor_id = vendors.id)))) >= ?',
            ['approved', Product::class, Service::class, (float) $request->input('min_vendor_rating')]
        );
    }

    private function sortItems(Collection $items, string $sort): Collection
    {
        return match ($sort) {
            'price_asc' => $items->sortBy('sort_price')->values(),
            'price_desc' => $items->sortByDesc('sort_price')->values(),
            'rating' => $items->sortByDesc('sort_rating')->values(),
            'bestseller' => $items
                ->sortByDesc(fn (array $entry): array => [
                    (int) ($entry['item']['is_best_seller'] ?? 0),
                    (float) ($entry['sort_rating'] ?? 0),
                ])
                ->values(),
            default => $items->sortByDesc('sort_date')->values(),
        };
    }
}
