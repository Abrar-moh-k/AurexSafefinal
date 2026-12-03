<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Resources\ReviewResource;
use App\Models\Order;
use App\Models\Product;
use App\Models\Review;
use App\Models\Service;
use App\Models\ServiceRequest;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class ReviewController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'type' => ['required', 'in:product,service'],
            'item_id' => ['required', 'integer', 'min:1'],
            'order_id' => ['nullable', 'integer', 'exists:orders,id'],
            'service_request_id' => ['nullable', 'integer', 'exists:service_requests,id'],
            'rating' => ['required', 'integer', 'between:1,5'],
            'title' => ['nullable', 'string', 'max:160'],
            'body' => ['nullable', 'string', 'max:3000'],
        ]);

        $customerId = (int) $request->user()->id;
        [$reviewableType, $reviewable] = $this->resolveReviewable($data['type'], (int) $data['item_id']);
        $eligibility = $this->resolveEligibility($customerId, $data, $data['type'], (int) $data['item_id']);
        if (! $eligibility['eligible']) {
            throw ValidationException::withMessages(['review' => [$eligibility['reason']]]);
        }

        $duplicateQuery = Review::query()->where(['customer_id' => $customerId, 'reviewable_type' => $reviewableType, 'reviewable_id' => $reviewable->id]);
        if ($duplicateQuery->exists()) {
            throw ValidationException::withMessages(['review' => ['سبق لك تقييم هذا العنصر.']]);
        }

        $review = DB::transaction(function () use ($customerId, $data, $reviewableType, $reviewable): Review {
            $review = Review::query()->create([
                'customer_id' => $customerId,
                'reviewable_type' => $reviewableType,
                'reviewable_id' => $reviewable->id,
                'order_id' => $data['order_id'] ?? null,
                'service_request_id' => $data['service_request_id'] ?? null,
                'rating' => $data['rating'],
                'title' => $data['title'] ?? null,
                'body' => $data['body'] ?? null,
                'status' => 'approved',
            ]);
            $this->refreshRating($reviewableType, (int) $reviewable->id);
            return $review;
        });

        return response()->json(['success' => true, 'data' => new ReviewResource($review->load('customer')), 'message' => 'تم إرسال تقييمك بنجاح'], 201);
    }

    public function index(Request $request, string $type, int $id): JsonResponse
    {
        [$reviewableType, $reviewable] = $this->resolveReviewable($type, $id);
        $reviews = Review::query()->with('customer')->where(['reviewable_type' => $reviewableType, 'reviewable_id' => $reviewable->id, 'status' => 'approved'])->latest()->paginate((int) min(50, max(1, (int) $request->integer('per_page', 10))));
        return response()->json(['success' => true, 'data' => ReviewResource::collection($reviews->items()), 'meta' => ['current_page' => $reviews->currentPage(), 'last_page' => $reviews->lastPage(), 'per_page' => $reviews->perPage(), 'total' => $reviews->total()]]);
    }

    public function productReviews(Request $request, Product $product): JsonResponse
    {
        return $this->index($request, 'product', (int) $product->id);
    }

    public function serviceReviews(Request $request, Service $service): JsonResponse
    {
        return $this->index($request, 'service', (int) $service->id);
    }

    public function myReviews(Request $request): JsonResponse
    {
        $reviews = Review::query()->with(['customer', 'reviewable'])->where('customer_id', $request->user()->id)->latest()->paginate((int) min(50, max(1, (int) $request->integer('per_page', 10))));
        return response()->json(['success' => true, 'data' => ReviewResource::collection($reviews->items()), 'meta' => ['current_page' => $reviews->currentPage(), 'last_page' => $reviews->lastPage(), 'per_page' => $reviews->perPage(), 'total' => $reviews->total()]]);
    }

    public function update(Request $request, Review $review): JsonResponse
    {
        abort_unless((int) $review->customer_id === (int) $request->user()->id, 404);
        $data = $request->validate(['rating' => ['sometimes', 'integer', 'between:1,5'], 'title' => ['nullable', 'string', 'max:160'], 'body' => ['nullable', 'string', 'max:3000']]);
        DB::transaction(function () use ($review, $data): void {
            $review->update($data);
            $this->refreshRating((string) $review->reviewable_type, (int) $review->reviewable_id);
        });
        return response()->json(['success' => true, 'data' => new ReviewResource($review->fresh('customer')), 'message' => 'تم تحديث التقييم']);
    }

    public function destroy(Request $request, Review $review): JsonResponse
    {
        abort_unless((int) $review->customer_id === (int) $request->user()->id, 404);
        DB::transaction(function () use ($review): void {
            $type = (string) $review->reviewable_type;
            $id = (int) $review->reviewable_id;
            $review->delete();
            $this->refreshRating($type, $id);
        });
        return response()->json(['success' => true, 'data' => null, 'message' => 'تم حذف التقييم']);
    }

    public function eligibility(Request $request): JsonResponse
    {
        $data = $request->validate(['type' => ['required', 'in:product,service'], 'item_id' => ['required', 'integer', 'min:1'], 'order_id' => ['nullable', 'integer'], 'service_request_id' => ['nullable', 'integer']]);
        [$reviewableType, $reviewable] = $this->resolveReviewable($data['type'], (int) $data['item_id']);
        $result = $this->resolveEligibility((int) $request->user()->id, $data, $data['type'], (int) $data['item_id']);
        $duplicate = Review::query()->where(['customer_id' => $request->user()->id, 'reviewable_type' => $reviewableType, 'reviewable_id' => $reviewable->id])->exists();
        return response()->json(['success' => true, 'data' => ['eligible' => $result['eligible'] && ! $duplicate, 'reason' => $duplicate ? 'سبق لك تقييم هذا العنصر.' : $result['reason'], 'reviewable_type' => $reviewableType, 'reviewable_id' => $reviewable->id]]);
    }

    private function resolveReviewable(string $type, int $id): array
    {
        $modelClass = $type === 'product' ? Product::class : Service::class;
        $model = $modelClass::query()->findOrFail($id);
        return [$modelClass, $model];
    }

    private function resolveEligibility(int $customerId, array $data, string $type, int $itemId): array
    {
        if ($type === 'product') {
            if (empty($data['order_id'])) {
                return ['eligible' => false, 'reason' => 'يجب اختيار طلب مكتمل لتقييم المنتج.'];
            }
            $order = Order::query()->whereKey($data['order_id'])->where('customer_id', $customerId)->with('items')->first();
            $eligible = $order && $order->status === 'delivered' && $order->items->contains(fn ($item): bool => (int) $item->product_id === $itemId);
            return ['eligible' => (bool) $eligible, 'reason' => $eligible ? null : 'يمكن تقييم المنتج بعد استلام الطلب فقط.'];
        }

        if (empty($data['service_request_id'])) {
            return ['eligible' => false, 'reason' => 'يجب اختيار طلب خدمة مكتمل لتقييم الخدمة.'];
        }
        $serviceRequest = ServiceRequest::query()->whereKey($data['service_request_id'])->where('customer_id', $customerId)->first();
        $eligible = $serviceRequest && $serviceRequest->request_status === 'completed' && (bool) $serviceRequest->received_confirmation && (int) $serviceRequest->service_id === $itemId;
        return ['eligible' => (bool) $eligible, 'reason' => $eligible ? null : 'يمكن تقييم الخدمة بعد إكمالها وتأكيد الاستلام.'];
    }

    private function refreshRating(string $reviewableType, int $reviewableId): void
    {
        $average = (float) (Review::query()->where(['reviewable_type' => $reviewableType, 'reviewable_id' => $reviewableId, 'status' => 'approved'])->avg('rating') ?? 0);
        $count = Review::query()->where(['reviewable_type' => $reviewableType, 'reviewable_id' => $reviewableId, 'status' => 'approved'])->count();
        $modelClass = $reviewableType === Product::class ? Product::class : ($reviewableType === Service::class ? Service::class : null);
        if ($modelClass !== null) {
            $modelClass::query()->whereKey($reviewableId)->update(['rating' => round($average, 2), 'reviews_count' => $count]);
        }
    }
}
