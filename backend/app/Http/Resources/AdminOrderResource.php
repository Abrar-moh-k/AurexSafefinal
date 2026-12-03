<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AdminOrderResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $status = (string) $this->status;
        $vendors = $this->whenLoaded('items')
            ? $this->items->filter(static fn ($item) => $item->vendor !== null)->map(static fn ($item): array => [
                'id' => $item->vendor->id,
                'name' => $item->vendor->store_name,
            ])->unique('id')->values()->all()
            : [];

        return [
            'id' => $this->id,
            'order_number' => $this->order_number,
            'status' => $status,
            'status_label' => self::statusLabel($status),
            'payment_method' => $this->payment_method,
            'payment_method_label' => self::paymentMethodLabel((string) $this->payment_method),
            'payment_status' => $this->payment_status,
            'payment_status_label' => self::paymentStatusLabel((string) $this->payment_status),
            'customer' => [
                'id' => $this->customer?->id,
                'name' => $this->customer?->name,
                'email' => $this->customer?->email,
                'phone' => $this->customer?->phone,
            ],
            'vendors' => $vendors,
            'delivery_address' => $this->delivery_address,
            'notes' => $this->notes,
            'subtotal' => (float) $this->subtotal,
            'shipping_fee' => (float) $this->shipping_fee,
            'tax' => (float) $this->tax,
            'discount' => (float) $this->discount,
            'total' => (float) $this->total,
            'item_count' => $this->whenLoaded('items', fn (): int => (int) $this->items->sum('quantity'), 0),
            'placed_at' => $this->placed_at?->toIso8601String(),
            'accepted_at' => $this->accepted_at?->toIso8601String(),
            'processing_at' => $this->processing_at?->toIso8601String(),
            'shipped_at' => $this->shipped_at?->toIso8601String(),
            'delivered_at' => $this->delivered_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'items' => OrderItemResource::collection($this->whenLoaded('items')),
        ];
    }

    public static function statusLabel(string $status): string
    {
        return match ($status) {
            'accepted' => 'مقبول',
            'processing' => 'قيد التجهيز',
            'shipped' => 'تم الشحن',
            'delivered' => 'تم التسليم',
            'cancelled' => 'ملغي',
            default => 'قيد المراجعة',
        };
    }

    private static function paymentMethodLabel(string $method): string
    {
        return match ($method) {
            'cash_on_delivery' => 'الدفع عند الاستلام',
            'card' => 'بطاقة بنكية',
            'bank_transfer' => 'تحويل بنكي',
            default => $method !== '' ? $method : 'غير محدد',
        };
    }

    private static function paymentStatusLabel(string $status): string
    {
        return match ($status) {
            'paid' => 'مدفوع',
            'failed' => 'فشل الدفع',
            'refunded' => 'مسترد',
            default => 'قيد الانتظار',
        };
    }
}
