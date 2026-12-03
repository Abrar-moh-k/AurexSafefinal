<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Resources\CategoryResource;
use App\Models\Category;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CategoriesController extends Controller
{
    /**
     * Top-level taxonomy: the three sections, each with its active
     * sub-categories and approved product/service counts.
     */
    public function index(Request $request): JsonResponse
    {
        $query = trim((string) $request->query('q', ''));

        $sections = Category::query()
            ->where('category_type', Category::TYPE_SECTION)
            ->where('status', 'active')
            ->with([
                'children' => function ($builder): void {
                    $builder->where('status', 'active')
                        ->withCount([
                            'products as products_count' => fn ($b) => $b->where('status', 'approved'),
                            'services as services_count' => fn ($b) => $b->where('status', 'approved'),
                        ]);
                },
            ])
            ->when($query !== '', function ($builder) use ($query): void {
                $builder->where(function ($sub) use ($query): void {
                    $sub->where('name', 'like', "%{$query}%")
                        ->orWhere('name_en', 'like', "%{$query}%");
                });
            })
            ->orderBy('sort_order')
            ->orderBy('name')
            ->get();

        return response()->json([
            'success' => true,
            'data' => CategoryResource::collection($sections),
        ]);
    }

    /**
     * A single node (section or category) with its children and the
     * marketplace highlights that belong to it (and its descendants).
     */
    public function show(Request $request, Category $category): JsonResponse
    {
        abort_unless($category->status === 'active', 404);

        $locale = $request->header('Accept-Language') === 'en' ? 'en' : 'ar';
        $ids = $this->descendantIds($category);

        $children = $category->children()
            ->where('status', 'active')
            ->withCount([
                'products as products_count' => fn ($b) => $b->where('status', 'approved'),
                'services as services_count' => fn ($b) => $b->where('status', 'approved'),
            ])
            ->get();

        $featuredProducts = \App\Models\Product::query()
            ->with('vendor:id,store_name')
            ->where('status', 'approved')
            ->where(function ($builder) use ($ids): void {
                $builder->whereIn('category_id', $ids)
                    ->orWhereHas('categories', fn ($q) => $q->whereIn('categories.id', $ids));
            })
            ->orderByDesc('reviews_count')
            ->orderByDesc('rating')
            ->limit(8)
            ->get();

        $featuredServices = \App\Models\Service::query()
            ->with('vendor:id,store_name')
            ->where('status', 'approved')
            ->where(function ($builder) use ($ids): void {
                $builder->whereIn('category_id', $ids)
                    ->orWhereHas('categories', fn ($q) => $q->whereIn('categories.id', $ids));
            })
            ->orderByDesc('reviews_count')
            ->orderByDesc('rating')
            ->limit(8)
            ->get();

        $vendors = \App\Models\Vendor::query()
            ->where('status', 'approved')
            ->whereHas('products', fn ($q) => $q->whereIn('products.category_id', $ids)->where('products.status', 'approved'))
            ->orWhereHas('services', fn ($q) => $q->whereIn('services.category_id', $ids)->where('services.status', 'approved'))
            ->with('user:id,name')
            ->limit(6)
            ->get();

        return response()->json([
            'success' => true,
            'data' => [
                'category' => (new CategoryResource($category->loadCount(['children'])))->resolve($request),
                'children' => CategoryResource::collection($children)->resolve($request),
                'featured_products' => \App\Http\Resources\ProductResource::collection($featuredProducts)->resolve($request),
                'featured_services' => \App\Http\Resources\ServiceResource::collection($featuredServices)->resolve($request),
                'vendors' => $vendors->map(static fn ($v): array => [
                    'id' => $v->id,
                    'name' => $v->store_name,
                    'logo_url' => $v->logo_url,
                    'rating' => (float) $v->rating,
                ])->values()->all(),
                'locale' => $locale,
            ],
        ]);
    }

    /** Collect the node id plus all descendant ids (used for subtree queries). */
    private function descendantIds(Category $category): array
    {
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
}
