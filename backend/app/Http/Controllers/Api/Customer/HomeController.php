<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Resources\CategoryResource;
use App\Http\Resources\ProductResource;
use App\Http\Resources\ServiceResource;
use App\Http\Resources\UserResource;
use App\Models\Category;
use App\Models\Product;
use App\Models\Service;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class HomeController extends Controller
{
    public function publicIndex(Request $request): JsonResponse
    {
        $authenticatedUser = $request->user('sanctum');
        if ($authenticatedUser instanceof \App\Models\User && $authenticatedUser->role === 'customer' && $authenticatedUser->isActive()) {
            $request->setUserResolver(static fn () => $authenticatedUser);

            return $this->index($request);
        }

        $categories = Category::query()
            ->where('status', 'active')
            ->orderBy('sort_order')
            ->orderBy('name')
            ->limit(8)
            ->get();
        $products = Product::query()
            ->with(['vendor', 'category'])
            ->where('status', 'approved')
            ->latest()
            ->limit(6)
            ->get();
        $services = Service::query()
            ->with(['vendor', 'category'])
            ->where('status', 'approved')
            ->where('availability_status', '!=', 'unavailable')
            ->latest()
            ->limit(6)
            ->get();

        return response()->json([
            'success' => true,
            'data' => [
                'profile' => [
                    'id' => 0,
                    'name' => 'زائر',
                    'email' => '',
                    'role' => 'guest',
                    'status' => 'active',
                ],
                'user' => ['id' => 0, 'name' => 'زائر', 'email' => '', 'role' => 'guest', 'status' => 'active'],
                'categories' => CategoryResource::collection($categories),
                'featured_products' => ProductResource::collection($products),
                'featured_services' => ServiceResource::collection($services),
                'popular_products' => ProductResource::collection($this->popularProducts()),
                'popular_services' => ServiceResource::collection($this->popularServices()),
                'unread_notifications_count' => 0,
                'unread_chats_count' => 0,
            ],
        ]);
    }

    public function index(Request $request): JsonResponse
    {
        $customerId = (int) $request->user()->id;
        $categories = Category::query()
            ->where('status', 'active')
            ->orderBy('sort_order')
            ->orderBy('name')
            ->limit(8)
            ->get();
        $products = Product::query()
            ->with(['vendor', 'category'])
            ->where('status', 'approved')
            ->latest()
            ->limit(6)
            ->get();
        $services = Service::query()
            ->with(['vendor', 'category'])
            ->where('status', 'approved')
            ->where('availability_status', '!=', 'unavailable')
            ->latest()
            ->limit(6)
            ->get();
        $unreadNotifications = DB::table('customer_notifications')
            ->where('customer_id', $customerId)
            ->whereNull('read_at')
            ->count();
        $unreadChats = DB::table('chat_threads')
            ->where('customer_id', $customerId)
            ->sum('unread_count');

        return response()->json([
            'success' => true,
            'data' => [
                'profile' => new UserResource($request->user()),
                'user' => new UserResource($request->user()),
                'categories' => CategoryResource::collection($categories),
                'featured_products' => ProductResource::collection($products),
                'featured_services' => ServiceResource::collection($services),
                'popular_products' => ProductResource::collection($this->popularProducts()),
                'popular_services' => ServiceResource::collection($this->popularServices()),
                'unread_notifications_count' => (int) $unreadNotifications,
                'unread_chats_count' => (int) $unreadChats,
            ],
        ]);
    }

    private function popularProducts()
    {
        $products = Product::query()
            ->with(['vendor', 'category'])
            ->withSum('orderItems as sales_quantity', 'quantity')
            ->where('status', 'approved')
            ->orderByDesc('sales_quantity')
            ->orderByDesc('rating')
            ->orderByDesc('reviews_count')
            ->latest()
            ->limit(6)
            ->get();
        return $products->map(function (Product $product): Product {
            $product->setAttribute('is_best_seller', (int) ($product->sales_quantity ?? 0) > 0);
            return $product;
        });
    }

    private function popularServices()
    {
        return Service::query()
            ->with(['vendor', 'category'])
            ->where('status', 'approved')
            ->where('availability_status', '!=', 'unavailable')
            ->orderByDesc('rating')
            ->orderByDesc('reviews_count')
            ->latest()
            ->limit(6)
            ->get();
    }
}
