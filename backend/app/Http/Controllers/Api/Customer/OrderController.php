<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Requests\CreateOrderRequest;
use App\Http\Resources\OrderResource;
use App\Models\Cart;
use App\Models\Coupon;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Services\OrderInventoryService;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;

class OrderController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Order::query()->with(['customer', 'items.vendor', 'delivery.driver.user'])->where('customer_id', $request->user()->id);
        if ($request->filled('status')) $query->where('status', $request->string('status')->toString());
        $orders = $query->latest('placed_at')->paginate(15);
        return response()->json(['success' => true, 'data' => OrderResource::collection($orders->items()), 'meta' => ['current_page' => $orders->currentPage(), 'last_page' => $orders->lastPage(), 'per_page' => $orders->perPage(), 'total' => $orders->total()]]);
    }

    public function store(CreateOrderRequest $request, OrderInventoryService $inventory): JsonResponse
    {
        $customer = $request->user();
        $payload = $request->validated();

        $order = \App\Support\InventoryTransaction::run(function () use ($customer, $payload, $inventory): Order {
            $cart = Cart::query()
                ->where('customer_id', $customer->id)
                ->lockForUpdate()
                ->first();

            if ($cart === null) {
                throw ValidationException::withMessages(['cart' => 'Your shopping cart is empty.']);
            }

            // Do not read product/variant rows through an old consistent
            // snapshot before acquiring the write locks below.
            $cart->load('items');
            if ($cart->items->isEmpty()) {
                throw ValidationException::withMessages(['cart' => 'Your shopping cart is empty.']);
            }

            // Acquire all product and option locks in stable order to avoid
            // opposite-cart deadlocks and validate duplicate rows as a group.
            $productIds = $cart->items->pluck('product_id')->unique()->sort()->values()->all();
            $lockedProducts = Product::query()->whereIn('id', $productIds)->orderBy('id')->lockForUpdate()->get()->keyBy('id');
            $variantIds = $cart->items->pluck('product_variant_id')->filter()->unique()->sort()->values()->all();
            $variantsById = ProductVariant::query()->whereIn('id', $variantIds)->orderBy('product_id')->orderBy('id')->lockForUpdate()->get()->keyBy('id');
            $lockedVariants = [];
            $requested = [];
            $subtotal = 0.0;
            foreach ($cart->items as $cartItem) {
                $product = $lockedProducts->get($cartItem->product_id);
                if ($product === null || $product->status !== 'approved') {
                    throw ValidationException::withMessages(['items' => "Product {$cartItem->product_id} is no longer available."]);
                }
                $variant = $cartItem->product_variant_id === null ? null : $variantsById->get($cartItem->product_variant_id);
                if ($cartItem->product_variant_id !== null && ($variant === null || (int) $variant->product_id !== (int) $product->id || !$variant->is_active)) {
                    throw ValidationException::withMessages(['items' => "The selected option for {$product->name} is no longer available."]);
                }
                $key = $product->id . ':' . ($variant?->id ?? 'base');
                $requested[$key] = ($requested[$key] ?? 0) + (int) $cartItem->quantity;
                $global = $variant ?? $product;
                $availableQuantity = (int) $global->stock_quantity - (int) $global->reserved_quantity;
                if ((int) $cartItem->quantity <= 0 || $availableQuantity < $requested[$key]) {
                    throw ValidationException::withMessages(['items' => "Insufficient unreserved stock for {$product->name}."]);
                }
                $lockedVariants[$cartItem->id] = $variant;
                $cartItem->setRelation('product', $product);
                $cartItem->setRelation('variant', $variant);
                $unitPrice = $variant?->price !== null ? (float) $variant->price : (float) $product->price;
                $cartItem->update(['unit_price' => $unitPrice]);
                $subtotal += $unitPrice * $cartItem->quantity;
            }

            $shipping = 20.0;
            $tax = round($subtotal * 0.15, 2);
            $coupon = $cart->coupon_code ? $this->activeCoupon($cart->coupon_code) : null;
            $discount = $coupon !== null && $subtotal >= (float) $coupon->minimum_order_amount && $this->couponMatchesCart($coupon, $cart)
                ? $this->couponDiscount($coupon, $subtotal)
                : 0.0;
            $total = max(0.0, $subtotal + $shipping + $tax - $discount);

            $order = Order::create([
                'customer_id' => $customer->id,
                'order_number' => 'ORD-' . now()->format('YmdHis') . '-' . Str::upper(Str::random(5)),
                'status' => 'pending',
                'payment_method' => $payload['payment_method'],
                'payment_status' => 'pending',
                'subtotal' => $subtotal,
                'shipping_fee' => $shipping,
                'tax' => $tax,
                'discount' => $discount,
                'total' => $total,
                'delivery_address' => $payload['delivery_address'],
                'notes' => $payload['notes'] ?? null,
                'placed_at' => now(),
            ]);

            foreach ($cart->items->sortBy([['product_id', 'asc'], ['id', 'asc']]) as $cartItem) {
                $product = $lockedProducts->get($cartItem->product_id);
                $variant = $lockedVariants[$cartItem->id];
                $unitPrice = $variant?->price !== null ? (float) $variant->price : (float) $product->price;
                $lineTotal = $unitPrice * $cartItem->quantity;
                $orderItem = $order->items()->create([
                    'product_id' => $product->id,
                    'variant_id' => $variant?->id,
                    'vendor_id' => $product->vendor_id,
                    'product_name' => $product->name,
                    'unit_price' => $unitPrice,
                    'quantity' => $cartItem->quantity,
                    'line_total' => $lineTotal,
                    'image_url' => $product->image_url,
                ]);
                $inventory->consume($orderItem, (int) $customer->id);

                if ($payload['payment_method'] === 'cash_on_delivery') {
                    DB::table('vendor_notifications')->insert([
                        'vendor_id' => $product->vendor_id,
                        'order_id' => $order->id,
                        'title' => 'New customer order',
                        'body' => "A new order {$order->order_number} contains {$cartItem->quantity} × {$product->name}.",
                        'type' => 'order',
                        'created_at' => now(),
                        'updated_at' => now(),
                    ]);
                }
            }

            DB::table('customer_notifications')->insert([
                'customer_id' => $customer->id,
                'order_id' => $order->id,
                'title' => 'Order created successfully',
                'body' => "Your order {$order->order_number} is now under review.",
                'type' => 'order',
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            if ($coupon !== null) {
                $coupon->increment('used_count');
            }
            $cart->items()->delete();
            $cart->update(['coupon_code' => null]);

            return $order;
        });

        $order->load(['customer', 'items.vendor']);
        return response()->json([
            'success' => true,
            'message' => 'Order created successfully.',
            'data' => new OrderResource($order),
            'next_route' => 'order_tracking',
        ], Response::HTTP_CREATED);
    }

    private function activeCoupon(string $code): ?Coupon
    {
        $now = now();
        return Coupon::query()->whereRaw('UPPER(code) = ?', [$code])->where('status', 'active')
            ->where(fn ($query) => $query->whereNull('starts_at')->orWhere('starts_at', '<=', $now))
            ->where(fn ($query) => $query->whereNull('ends_at')->orWhere('ends_at', '>=', $now))
            ->where(fn ($query) => $query->whereNull('usage_limit')->orWhereColumn('used_count', '<', 'usage_limit'))
            ->lockForUpdate()->first();
    }

    private function couponMatchesCart(Coupon $coupon, Cart $cart): bool
    {
        $productIds = array_map('intval', $coupon->product_ids ?: []);
        $categoryIds = array_map('intval', $coupon->category_ids ?: []);
        if ($productIds === [] && $categoryIds === []) return true;
        return $cart->items->contains(static fn ($item): bool => in_array((int) $item->product_id, $productIds, true) || in_array((int) ($item->product?->category_id ?? 0), $categoryIds, true));
    }

    private function couponDiscount(Coupon $coupon, float $subtotal): float
    {
        return $coupon->discount_type === 'fixed'
            ? min($subtotal, (float) $coupon->discount_value)
            : min($subtotal, round($subtotal * ((float) $coupon->discount_value / 100), 2));
    }

    public function show(Request $request, int $order): JsonResponse
    {
        $model = Order::query()
            ->with(['customer', 'items.vendor', 'delivery.driver.user'])
            ->where('customer_id', $request->user()->id)
            ->findOrFail($order);

        return response()->json([
            'success' => true,
            'data' => new OrderResource($model),
        ]);
    }

    public function status(Request $request, int $order): JsonResponse
    {
        $model = Order::query()
            ->with(['customer', 'items.vendor', 'delivery.driver.user'])
            ->where('customer_id', $request->user()->id)
            ->findOrFail($order);

        return response()->json([
            'success' => true,
            'data' => [
                'id' => $model->id,
                'order_number' => $model->order_number,
                'status' => $model->status,
                'status_label' => OrderResource::statusLabel($model->status),
                'updated_at' => $model->updated_at?->toIso8601String(),
            ],
        ]);
    }
}
