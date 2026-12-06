<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class OrderResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $statuses = ['pending', 'accepted', 'processing', 'ready_for_pickup', 'shipped', 'delivered'];
        $currentIndex = array_search($this->status, $statuses, true);
        $currentIndex = $currentIndex === false ? 0 : $currentIndex;

        return [
            'id' => $this->id,
            'order_number' => $this->order_number,
            'status' => $this->status,
            'status_label' => self::statusLabel($this->status),
            'status_steps' => collect($statuses)->map(static function (string $status, int $index) use ($currentIndex): array {
                return [
                    'key' => $status,
                    'label' => self::statusLabel($status),
                    'completed' => $index <= $currentIndex,
                    'current' => $index === $currentIndex,
                ];
            })->values()->all(),
            'customer' => [
                'id' => $this->customer?->id,
                'name' => $this->customer?->name,
                'email' => $this->customer?->email,
                'phone' => $this->customer?->phone,
            ],
            'delivery_address' => $this->delivery_address,
            'delivery' => $this->whenLoaded('delivery', fn (): ?array => $this->delivery === null ? null : ['id' => $this->delivery->id, 'status' => $this->delivery->status, 'status_label' => DeliveryResource::statusLabel($this->delivery->status), 'driver_name' => $this->delivery->driver?->user?->name, 'driver_phone' => $this->delivery->driver?->user?->phone]),
            'payment_method' => $this->payment_method,
            'payment_status' => $this->payment_status,
            'notes' => $this->notes,
            'subtotal' => (float) $this->subtotal,
            'shipping_fee' => (float) $this->shipping_fee,
            'tax' => (float) $this->tax,
            'discount' => (float) $this->discount,
            'total' => (float) $this->total,
            'item_count' => (int) $this->items->sum('quantity'),
            'placed_at' => $this->placed_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'items' => OrderItemResource::collection($this->whenLoaded('items')),
        ];
    }

    public static function statusLabel(string $status): string
    {
        return match ($status) {
            'accepted' => 'تم قبول الطلب',
            'processing' => 'جاري التجهيز',
            'ready_for_pickup' => 'جاهز للاستلام',
            'cancelled' => 'ملغي',
            'failed' => 'فشل التسليم',
            'returned' => 'مرتجع',
            'shipped' => 'تم الشحن',
            'delivered' => 'تم التسليم',
            default => 'قيد المراجعة',
        };
    }
}
