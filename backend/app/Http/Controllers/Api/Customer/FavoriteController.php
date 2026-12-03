<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Resources\FavoriteResource;
use App\Models\Favorite;
use App\Models\Product;
use App\Models\Service;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class FavoriteController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $type = $request->string('type')->toString();
        $query = Favorite::query()->where('customer_id', $request->user()->id)->with('favoritable');
        if ($type !== '') $query->where('favoritable_type', $this->modelClass($type));
        $favorites = $query->latest()->paginate(20);
        return response()->json(['success' => true, 'data' => FavoriteResource::collection($favorites->items()), 'meta' => ['current_page' => $favorites->currentPage(), 'last_page' => $favorites->lastPage(), 'per_page' => $favorites->perPage(), 'total' => $favorites->total()]]);
    }

    public function toggle(Request $request): JsonResponse
    {
        $payload = $request->validate(['type' => ['required', 'in:product,service'], 'id' => ['required', 'integer', 'min:1']]);
        $class = $this->modelClass($payload['type']);
        $item = $class::query()->where('status', 'approved')->find($payload['id']);
        if ($item === null || ($item instanceof Service && $item->availability_status === 'unavailable')) return response()->json(['success' => false, 'message' => 'This item is not available.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        $favorite = Favorite::query()->where(['customer_id' => $request->user()->id, 'favoritable_type' => $class, 'favoritable_id' => $item->id])->first();
        if ($favorite) {
            $favorite->delete();
            return response()->json(['success' => true, 'is_favorite' => false, 'message' => 'Removed from favorites.']);
        }
        $favorite = DB::transaction(fn (): Favorite => Favorite::create(['customer_id' => $request->user()->id, 'favoritable_type' => $class, 'favoritable_id' => $item->id]));
        return response()->json(['success' => true, 'is_favorite' => true, 'message' => 'Added to favorites.', 'data' => new FavoriteResource($favorite->load('favoritable'))], Response::HTTP_CREATED);
    }

    public function status(Request $request): JsonResponse
    {
        $payload = $request->validate(['type' => ['required', 'in:product,service'], 'id' => ['required', 'integer', 'min:1']]);
        return response()->json(['success' => true, 'is_favorite' => Favorite::query()->where(['customer_id' => $request->user()->id, 'favoritable_type' => $this->modelClass($payload['type']), 'favoritable_id' => $payload['id']])->exists()]);
    }

    public function destroy(Request $request, string $type, int $id): JsonResponse
    {
        if (!in_array($type, ['product', 'service'], true)) return response()->json(['success' => false, 'message' => 'Invalid favorite type.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        Favorite::query()->where(['customer_id' => $request->user()->id, 'favoritable_type' => $this->modelClass($type), 'favoritable_id' => $id])->delete();
        return response()->json(['success' => true, 'is_favorite' => false, 'message' => 'Removed from favorites.']);
    }

    private function modelClass(string $type): string
    {
        return match ($type) {
            'service' => Service::class,
            default => Product::class,
        };
    }
}
