<?php

declare(strict_types=1);

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class DeliveryResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $items = $this->whenLoaded('order', function () {
            if ($this->order === null || !$this->order->relationLoaded('items')) {
                return [];
            }

            return $this->order->items->map(static fn ($item): array => [
                'id' => $item->id,
                'product_name' => $item->product_name,
                'quantity' => (int) $item->quantity,
                'unit_price' => (float) $item->unit_price,
                'line_total' => (float) $item->line_total,
            ])->values()->all();
        }, []);

        $distanceKm = $this->calculateDistanceKm();
        $estimatedMinutes = $distanceKm !== null
            ? (int) max(5, min(180, round($distanceKm * 3.2)))
            : null;

        $statusLogs = $this->whenLoaded('statusLogs', function () {
            return $this->statusLogs
                ->sortBy('created_at')
                ->map(static fn ($log): array => [
                    'id' => $log->id,
                    'from_status' => $log->from_status,
                    'to_status' => $log->to_status,
                    'to_status_label' => self::statusLabel((string) $log->to_status),
                    'note' => $log->note,
                    'created_at' => $log->created_at?->toIso8601String(),
                ])
                ->values()
                ->all();
        }, []);

        return [
            'id' => $this->id,
            'order_id' => $this->order_id,
            'order_number' => $this->order?->order_number,
            'order_status' => $this->order?->status,
            'order_total' => $this->order !== null ? (float) $this->order->total : 0.0,
            'payment_method' => $this->order?->payment_method,
            'notes' => $this->order?->notes,
            'service_type' => in_array($this->status, ['assigned', 'accepted', 'picking_up'], true) ? 'Pick Up' : 'Drop Off',
            'status' => $this->status,
            'status_label' => self::statusLabel($this->status),
            'delivery_fee' => (float) $this->delivery_fee,
            'distance_km' => $distanceKm,
            'estimated_minutes' => $estimatedMinutes,
            'items_count' => is_array($items) ? count($items) : 0,
            'pickup_address' => $this->pickup_address,
            'delivery_address' => $this->delivery_address,
            'pickup_coordinates' => $this->coordinates($this->pickup_latitude, $this->pickup_longitude),
            'delivery_coordinates' => $this->coordinates($this->delivery_latitude, $this->delivery_longitude),
            'items' => $items,
            'customer' => $this->whenLoaded('order', fn (): ?array => $this->order?->customer === null ? null : [
                'id' => $this->order->customer->id,
                'name' => $this->order->customer->name,
                'phone' => $this->order->customer->phone,
            ]),
            'vendor' => $this->whenLoaded('vendor', fn (): ?array => $this->vendor === null ? null : [
                'id' => $this->vendor->id,
                'name' => $this->vendor->store_name,
                'phone' => $this->vendor->user?->phone,
                'logo_url' => $this->vendor->logo_url ?? null,
            ]),
            'driver' => $this->whenLoaded('driver', fn (): ?array => $this->driver === null ? null : [
                'id' => $this->driver->id,
                'name' => $this->driver->user?->name,
                'phone' => $this->driver->user?->phone,
                'status' => $this->driver->status,
                'is_available' => (bool) $this->driver->is_available,
            ]),
            'created_at' => $this->created_at?->toIso8601String(),
            'accepted_at' => $this->accepted_at?->toIso8601String(),
            'assigned_at' => $this->assigned_at?->toIso8601String(),
            'picked_up_at' => $this->picked_up_at?->toIso8601String(),
            'out_for_delivery_at' => $this->out_for_delivery_at?->toIso8601String(),
            'arrived_at' => $this->arrived_at?->toIso8601String(),
            'delivered_at' => $this->delivered_at?->toIso8601String(),
            'status_logs' => $statusLogs,
            'rating' => $this->whenLoaded('rating', fn (): ?array => $this->rating === null ? null : [
                'rating' => (int) $this->rating->rating,
                'comment' => $this->rating->comment,
            ]),
            'proof' => $this->whenLoaded('proof', fn (): ?array => $this->proof === null ? null : [
                'method' => $this->proof->method,
                'verified_at' => $this->proof->verified_at?->toIso8601String(),
                'recipient_name' => $this->proof->recipient_name,
                'notes' => $this->proof->notes,
                'latitude' => $this->proof->latitude !== null ? (float) $this->proof->latitude : null,
                'longitude' => $this->proof->longitude !== null ? (float) $this->proof->longitude : null,
                'signature_captured' => $this->proof->signature_data !== null,
                // This authenticated endpoint is not a public storage URL.
                'proof_image_url' => $this->proof->proof_image_path !== null
                    ? url('/api/delivery/deliveries/' . $this->id . '/proof/image') : null,
            ]),
        ];
    }

    private function coordinates($latitude, $longitude): ?array
    {
        return $latitude === null || $longitude === null
            ? null
            : ['latitude' => (float) $latitude, 'longitude' => (float) $longitude];
    }

    private function calculateDistanceKm(): ?float
    {
        if (
            $this->pickup_latitude === null
            || $this->pickup_longitude === null
            || $this->delivery_latitude === null
            || $this->delivery_longitude === null
        ) {
            return null;
        }

        $lat1 = deg2rad((float) $this->pickup_latitude);
        $lon1 = deg2rad((float) $this->pickup_longitude);
        $lat2 = deg2rad((float) $this->delivery_latitude);
        $lon2 = deg2rad((float) $this->delivery_longitude);

        $dLat = $lat2 - $lat1;
        $dLon = $lon2 - $lon1;

        $a = sin($dLat / 2) ** 2 + cos($lat1) * cos($lat2) * sin($dLon / 2) ** 2;
        $c = 2 * atan2(sqrt($a), sqrt(1 - $a));

        return round(6371.0 * $c, 2);
    }

    public static function statusLabel(string $status): string
    {
        return match ($status) {
            'assigned' => 'تم إسناد التوصيل',
            'accepted' => 'تم قبول التوصيل',
            'picking_up' => 'متوجه للاستلام',
            'picked_up' => 'تم استلام الطلب',
            'out_for_delivery' => 'في الطريق إلى العميل',
            'arrived' => 'وصل إلى العميل',
            'delivered' => 'تم التسليم',
            'cancelled' => 'ملغي',
            'failed' => 'فشلت العملية',
            'returned' => 'مرتجع',
            default => 'غير مسند',
        };
    }
}
