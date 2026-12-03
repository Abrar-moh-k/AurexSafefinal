<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminCategoryResource;
use App\Models\Category;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class AdminCategoryController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Category::query();
        $search = trim($request->string('search')->toString());
        if ($search !== '') {
            $query->where(function ($sub) use ($search): void {
                $sub->where('name', 'like', '%' . $search . '%')
                    ->orWhere('name_en', 'like', '%' . $search . '%');
            });
        }
        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }
        if ($request->filled('category_type')) {
            $query->where('category_type', $request->string('category_type')->toString());
        }

        $perPage = min(max($request->integer('per_page', 15), 1), 100);
        $paginator = $query->withCount(['products', 'services', 'children', 'productLinks', 'serviceLinks'])
            ->orderBy('category_type')
            ->orderBy('sort_order')
            ->orderBy('name')
            ->paginate($perPage)
            ->withQueryString();

        return response()->json([
            'success' => true,
            'data' => AdminCategoryResource::collection($paginator)->resolve(),
            'meta' => $this->meta($paginator),
            'stats' => $this->stats(),
        ]);
    }

    public function store(Request $request, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $this->validatePayload($request);

        abort_if($this->wouldBeCircular($data['parent_id'] ?? null, null),
            Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن أن يكون التصنيف الأب من سلفه.');
        abort_if($this->isDuplicate($data['name'], $data['parent_id'] ?? null, null),
            Response::HTTP_UNPROCESSABLE_ENTITY, 'التصنيف موجود بالفعل ضمن التصنيف الأب نفسه.');

        $category = Category::create($this->withDerivedFields($data));
        $activityLogger->record($request, 'admin.category.created', $category, 'تم إنشاء تصنيف.');

        return response()->json([
            'success' => true,
            'message' => 'تم إنشاء التصنيف.',
            'data' => (new AdminCategoryResource($category->loadCount(['products', 'services', 'children'])))->resolve(),
        ], Response::HTTP_CREATED);
    }

    public function show(Category $category): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => (new AdminCategoryResource($category->loadCount(['products', 'services', 'children', 'productLinks', 'serviceLinks'])))->resolve(),
        ]);
    }

    public function update(Request $request, Category $category, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $this->validatePayload($request, $category);

        $parentId = $data['parent_id'] ?? $category->parent_id;
        abort_if($this->wouldBeCircular($parentId, $category->id),
            Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يمكن أن يكون التصنيف الأب من سلفه.');
        abort_if($this->isDuplicate($data['name'], $parentId, $category->id),
            Response::HTTP_UNPROCESSABLE_ENTITY, 'التصنيف موجود بالفعل ضمن التصنيف الأب نفسه.');

        $category->update($this->withDerivedFields($data));
        $activityLogger->record($request, 'admin.category.updated', $category, 'تم تحديث التصنيف.');

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث التصنيف.',
            'data' => (new AdminCategoryResource($category->fresh()->loadCount(['products', 'services', 'children', 'productLinks', 'serviceLinks'])))->resolve(),
        ]);
    }

    public function destroy(Request $request, Category $category, ActivityLogger $activityLogger): JsonResponse
    {
        if ($category->products()->exists() || $category->services()->exists()
            || $category->productLinks()->exists() || $category->serviceLinks()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'لا يمكن حذف تصنيف مرتبط بمنتجات أو خدمات. عطّله بدلًا من حذفه.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }
        if ($category->children()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'لا يمكن حذف تصنيف يحتوي على تصنيفات فرعية. احذف الأبناء أولًا أو عطّله.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $id = $category->id;
        $category->delete();
        $activityLogger->record($request, 'admin.category.deleted', null, 'تم حذف التصنيف.', ['category_id' => $id]);

        return response()->json(['success' => true, 'message' => 'تم حذف التصنيف.']);
    }

    /** Aggregated taxonomy statistics for the admin overview. */
    public function stats(): array
    {
        $perType = Category::query()
            ->select('category_type')
            ->withCount(['products', 'services'])
            ->groupBy('category_type')
            ->get()
            ->mapWithKeys(static fn (Category $c): array => [
                $c->category_type => ['products' => (int) $c->products_count, 'services' => (int) $c->services_count],
            ])
            ->all();

        $empty = Category::query()
            ->where('category_type', Category::TYPE_CATEGORY)
            ->where('status', 'active')
            ->withCount(['products', 'services'])
            ->get()
            ->filter(static fn (Category $c): bool => (int) $c->products_count === 0 && (int) $c->services_count === 0)
            ->pluck('name')
            ->all();

        return [
            'total' => Category::query()->count(),
            'active' => Category::query()->where('status', 'active')->count(),
            'inactive' => Category::query()->where('status', 'inactive')->count(),
            'sections' => Category::query()->where('category_type', Category::TYPE_SECTION)->count(),
            'categories' => Category::query()->where('category_type', Category::TYPE_CATEGORY)->count(),
            'details' => Category::query()->where('category_type', Category::TYPE_DETAIL)->count(),
            'by_type' => $perType,
            'empty_categories' => array_values($empty),
        ];
    }

    private function validatePayload(Request $request, ?Category $category): array
    {
        $rules = [
            'name' => ['required', 'string', 'max:120'],
            'name_en' => ['nullable', 'string', 'max:120'],
            'icon' => ['nullable', 'string', 'max:80'],
            'image' => ['nullable', 'string', 'max:500'],
            'description' => ['nullable', 'string'],
            'description_en' => ['nullable', 'string'],
            'parent_id' => ['nullable', 'integer', 'exists:categories,id'],
            'category_type' => ['nullable', 'in:section,category,detail'],
            'status' => ['nullable', 'in:active,inactive'],
            'sort_order' => ['nullable', 'integer', 'min:0'],
        ];

        return $request->validate($rules);
    }

    /** Fill level / category_type derived from the parent, falling back to input. */
    private function withDerivedFields(array $data): array
    {
        $parentId = isset($data['parent_id']) ? (int) $data['parent_id'] : null;
        $parent = $parentId === null ? null : Category::query()->find($parentId);

        if ($parent === null) {
            $level = 1;
            $type = $data['category_type'] ?? Category::TYPE_SECTION;
            if ($type !== Category::TYPE_SECTION) {
                $type = Category::TYPE_SECTION;
            }
        } else {
            $level = $parent->level + 1;
            $type = match ($parent->category_type) {
                Category::TYPE_SECTION => Category::TYPE_CATEGORY,
                Category::TYPE_CATEGORY => Category::TYPE_DETAIL,
                default => Category::TYPE_DETAIL,
            };
        }

        return array_merge($data, [
            'level' => $level,
            'category_type' => $type,
            'icon' => $data['icon'] ?? 'category',
            'status' => $data['status'] ?? 'active',
            'sort_order' => $data['sort_order'] ?? 0,
        ]);
    }

    /** A parent must never be one of the category's own descendants. */
    private function wouldBeCircular(?int $parentId, ?int $categoryId): bool
    {
        if ($parentId === null) {
            return false;
        }
        if ($categoryId !== null && $parentId === $categoryId) {
            return true;
        }
        if ($categoryId === null) {
            return false;
        }

        $ids = [$categoryId];
        $stack = [$categoryId];
        while ($stack !== []) {
            $current = array_pop($stack);
            foreach (Category::query()->where('parent_id', $current)->pluck('id') as $id) {
                if ((int) $id === (int) $parentId) {
                    return true;
                }
                if (!in_array((int) $id, $ids, true)) {
                    $ids[] = (int) $id;
                    $stack[] = (int) $id;
                }
            }
        }

        return false;
    }

    /** A name must be unique among siblings of the same parent. */
    private function isDuplicate(string $name, ?int $parentId, ?int $ignoreId): bool
    {
        return Category::query()
            ->where('name', $name)
            ->when($parentId !== null, fn ($q) => $q->where('parent_id', $parentId))
            ->when($ignoreId !== null, fn ($q) => $q->whereKeyNot($ignoreId))
            ->exists();
    }

    private function meta($paginator): array
    {
        return [
            'current_page' => $paginator->currentPage(),
            'last_page' => $paginator->lastPage(),
            'per_page' => $paginator->perPage(),
            'total' => $paginator->total(),
        ];
    }
}
