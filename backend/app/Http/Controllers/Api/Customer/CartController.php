<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Requests\AddToCartRequest;
use App\Http\Requests\UpdateCartItemRequest;
use App\Http\Resources\CartItemResource;
use App\Models\Cart;
use App\Models\CartItem;
use App\Models\Coupon;
use App\Models\Product;
use App\Models\ProductVariant;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class CartController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        return $this->respondWithCart($this->cartFor($request));
    }

    public function add(AddToCartRequest $request): JsonResponse
    {
        $cart = $this->cartFor($request);
        $product = Product::query()
            ->whereKey($request->integer('product_id'))
            ->where('status', 'approved')
            ->with('variants')
            ->first();

        if ($product === null) {
            return response()->json([
                'success' => false,
                'message' => 'Product is not available.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $variant = $this->resolveVariant($product, $request->integer('variant_id'));
        if ($request->filled('variant_id') && $variant === null) {
            return response()->json(['success' => false, 'message' => 'The selected product option is not available.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }
        if ($variant === null && $product->variants->isNotEmpty()) {
            return response()->json(['success' => false, 'message' => 'Select a product option before adding it to the cart.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }
        $quantity = $request->integer('quantity');
        $existingQuery = $cart->items()->where('product_id', $product->id);
        $existing = $variant === null
            ? $existingQuery->whereNull('product_variant_id')->first()
            : $existingQuery->where('product_variant_id', $variant->id)->first();
        $newQuantity = $quantity + ($existing?->quantity ?? 0);
        $global = $variant ?? $product;
        $availableQuantity = max(0, (int) $global->stock_quantity - (int) $global->reserved_quantity);

        if ($availableQuantity < $newQuantity) {
            return response()->json([
                'success' => false,
                'message' => 'Requested quantity exceeds available stock.',
                'available_quantity' => $availableQuantity,
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        if ($existing !== null) {
            $existing->update([
                'quantity' => $newQuantity,
                'unit_price' => $this->unitPrice($product, $variant),
            ]);
        } else {
            $cart->items()->create([
                'product_id' => $product->id,
                'product_variant_id' => $variant?->id,
                'quantity' => $quantity,
                'unit_price' => $this->unitPrice($product, $variant),
            ]);
        }

        return $this->respondWithCart($cart, 'Product added to cart.');
    }

    public function update(UpdateCartItemRequest $request, CartItem $item): JsonResponse
    {
        $cart = $this->cartFor($request);
        if ($item->cart_id !== $cart->id) {
            return response()->json(['success' => false, 'message' => 'Cart item not found.'], Response::HTTP_NOT_FOUND);
        }

        $item->load(['product', 'variant']);
        if ($item->product === null || $item->product->status !== 'approved') {
            return response()->json(['success' => false, 'message' => 'Product is not available.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $item->product->loadMissing('variants');
        if (($item->product_variant_id !== null && ($item->variant === null || !$item->variant->is_active))
            || ($item->product_variant_id === null && $item->product->variants->isNotEmpty())) {
            return response()->json(['success' => false, 'message' => 'Select an available product option.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }
        $quantity = $request->integer('quantity');
        $global = $item->variant ?? $item->product;
        $availableQuantity = max(0, (int) $global->stock_quantity - (int) $global->reserved_quantity);
        if ($quantity > $availableQuantity) {
            return response()->json([
                'success' => false,
                'message' => 'Requested quantity exceeds available stock.',
                'available_quantity' => $availableQuantity,
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $item->update([
            'quantity' => $quantity,
            'unit_price' => $this->unitPrice($item->product, $item->variant),
        ]);

        return $this->respondWithCart($cart, 'Cart quantity updated.');
    }

    public function remove(Request $request, CartItem $item): JsonResponse
    {
        $cart = $this->cartFor($request);
        if ($item->cart_id !== $cart->id) {
            return response()->json(['success' => false, 'message' => 'Cart item not found.'], Response::HTTP_NOT_FOUND);
        }

        $item->delete();
        return $this->respondWithCart($cart, 'Product removed from cart.');
    }

    public function applyCoupon(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'coupon_code' => ['required', 'string', 'max:80'],
        ]);
        $code = strtoupper(trim($validated['coupon_code']));
        $cart = $this->cartFor($request);
        $coupon = $this->activeCoupon($code);
        $subtotal = $this->subtotal($cart);
        if ($coupon === null || $subtotal < (float) $coupon->minimum_order_amount || !$this->couponMatchesCart($coupon, $cart)) {
            return response()->json(['success' => false, 'message' => 'Invalid, expired, or inapplicable coupon code.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }
        $cart->update(['coupon_code' => $coupon->code]);
        return $this->respondWithCart($cart, 'Coupon applied successfully.');
    }

    private function cartFor(Request $request): Cart
    {
        return Cart::firstOrCreate(
            ['customer_id' => $request->user()->id],
        )->load([
            'items.product.vendor',
            'items.product.category',
            'items.product.variants',
            'items.variant',
        ]);
    }

    private function respondWithCart(Cart $cart, string $message = 'Cart loaded successfully.'): JsonResponse
    {
        $cart->load(['items.product.vendor', 'items.product.category', 'items.product.variants', 'items.variant']);
        $subtotal = $this->subtotal($cart);
        $shipping = $subtotal > 0 ? 20.0 : 0.0;
        $tax = round($subtotal * 0.15, 2);
        $coupon = $cart->coupon_code ? $this->activeCoupon($cart->coupon_code) : null;
        $discount = $coupon !== null && $subtotal >= (float) $coupon->minimum_order_amount && $this->couponMatchesCart($coupon, $cart)
            ? $this->couponDiscount($coupon, $subtotal)
            : 0.0;
        $total = max(0.0, $subtotal + $shipping + $tax - $discount);

        return response()->json([
            'success' => true,
            'message' => $message,
            'data' => [
                'cart_id' => $cart->id,
                'items' => CartItemResource::collection($cart->items),
                'item_count' => (int) $cart->items->sum('quantity'),
                'coupon_code' => $coupon?->code,
                'summary' => [
                    'subtotal' => round($subtotal, 2),
                    'shipping' => $shipping,
                    'tax' => $tax,
                    'discount' => $discount,
                    'total' => $total,
                    'currency' => 'SAR',
                ],
            ],
        ]);
    }

    private function resolveVariant(Product $product, ?int $variantId): ?ProductVariant
    {
        if ($variantId === null) {
            return null;
        }
        return $product->variants->first(static fn (ProductVariant $variant): bool => $variant->id === $variantId && $variant->is_active);
    }

    private function unitPrice(Product $product, ?ProductVariant $variant): float
    {
        return $variant?->price !== null ? (float) $variant->price : (float) $product->price;
    }

    private function subtotal(Cart $cart): float
    {
        return (float) $cart->items->sum(fn (CartItem $item): float => (float) $item->unit_price * $item->quantity);
    }

    private function activeCoupon(string $code): ?Coupon
    {
        $now = now();
        return Coupon::query()
            ->whereRaw('UPPER(code) = ?', [$code])
            ->where('status', 'active')
            ->where(fn ($query) => $query->whereNull('starts_at')->orWhere('starts_at', '<=', $now))
            ->where(fn ($query) => $query->whereNull('ends_at')->orWhere('ends_at', '>=', $now))
            ->where(fn ($query) => $query->whereNull('usage_limit')->orWhereColumn('used_count', '<', 'usage_limit'))
            ->first();
    }

    private function couponMatchesCart(Coupon $coupon, Cart $cart): bool
    {
        $productIds = array_map('intval', $coupon->product_ids ?: []);
        $categoryIds = array_map('intval', $coupon->category_ids ?: []);
        if ($productIds === [] && $categoryIds === []) {
            return true;
        }
        return $cart->items->contains(static function (CartItem $item) use ($productIds, $categoryIds): bool {
            return in_array((int) $item->product_id, $productIds, true)
                || in_array((int) ($item->product?->category_id ?? 0), $categoryIds, true);
        });
    }

    private function couponDiscount(Coupon $coupon, float $subtotal): float
    {
        if ($coupon->discount_type === 'fixed') {
            return min($subtotal, (float) $coupon->discount_value);
        }
        return min($subtotal, round($subtotal * ((float) $coupon->discount_value / 100), 2));
    }
}
