<?php

declare(strict_types=1);

namespace App\Services;

use App\Models\CommissionEntry;
use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryEarning;
use App\Models\Faq;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductReturn;
use App\Models\QuoteRequest;
use App\Models\Service;
use App\Models\ServiceRequest;
use App\Models\Vendor;
use App\Models\VendorDocument;
use App\Models\VendorWallet;
use Illuminate\Support\Facades\DB;

class ChatbotTools
{
    public function customerContext(int $customerId, string $text): array
    {
        return [
            'products' => $this->productCards(null, $text),
            'services' => $this->serviceCards(null, $text),
            'faqs' => $this->faqs(),
            'orders' => Order::query()
                ->where('customer_id', $customerId)
                ->latest()
                ->limit(5)
                ->get()
                ->map(fn (Order $order): array => [
                    'id' => $order->id,
                    'order_number' => $order->order_number,
                    'status' => $order->status,
                    'total' => (float) $order->total,
                    'created_at' => $order->created_at?->toDateString(),
                ])
                ->values()
                ->all(),
            'service_requests' => ServiceRequest::query()
                ->where('customer_id', $customerId)
                ->latest()
                ->limit(5)
                ->get()
                ->map(fn (ServiceRequest $request): array => [
                    'id' => $request->id,
                    'request_number' => $request->request_number,
                    'status' => $request->request_status,
                    'created_at' => $request->created_at?->toDateString(),
                ])
                ->values()
                ->all(),
            'available_tools' => [
                'search_products',
                'search_services',
                'get_customer_orders',
                'get_service_request_status',
                'create_support_ticket_handoff',
            ],
        ];
    }

    public function vendorContext(int $vendorId, string $text): array
    {
        $vendor = Vendor::query()->find($vendorId);
        $wallet = VendorWallet::query()->where('vendor_id', $vendorId)->first();
        $allProducts = Product::query()->where('vendor_id', $vendorId)->get([
            'id',
            'name',
            'stock_quantity',
            'reserved_quantity',
            'low_stock_threshold',
            'status',
        ]);

        $lowStockItems = $allProducts->filter(fn (Product $p): bool => $p->isLowStock() || $p->isOutOfStock())
            ->take(5)
            ->map(fn (Product $p): string => "{$p->name} (المتاح: {$p->availableQuantity()})")
            ->values()
            ->all();

        $monthSales = (float) DB::table('orders')
            ->join('order_items', 'orders.id', '=', 'order_items.order_id')
            ->where('order_items.vendor_id', $vendorId)
            ->whereNotIn('orders.status', ['cancelled'])
            ->where('orders.created_at', '>=', now()->startOfMonth())
            ->sum('order_items.line_total');

        $commissionTotal = (float) CommissionEntry::query()
            ->where('vendor_id', $vendorId)
            ->sum('platform_amount');

        $openRfqs = QuoteRequest::query()
            ->whereIn('status', ['open', 'quoted'])
            ->where(function ($q) use ($vendorId): void {
                $q->whereNull('target_vendor_id')->orWhere('target_vendor_id', $vendorId);
            })
            ->count();

        $pendingReturns = ProductReturn::query()
            ->where('vendor_id', $vendorId)
            ->whereIn('status', ['requested', 'approved_by_vendor', 'item_received'])
            ->count();

        $expiringDocs = VendorDocument::query()
            ->where('vendor_id', $vendorId)
            ->whereNotNull('expiry_date')
            ->whereDate('expiry_date', '<=', now()->addDays(30)->toDateString())
            ->count();

        return [
            'products' => $this->productCards($vendorId, $text),
            'services' => $this->serviceCards($vendorId, $text),
            'faqs' => $this->faqs(),
            'orders' => Order::query()
                ->whereHas('items', fn ($query) => $query->where('vendor_id', $vendorId))
                ->latest()
                ->limit(5)
                ->get()
                ->map(fn (Order $order): array => [
                    'id' => $order->id,
                    'order_number' => $order->order_number,
                    'status' => $order->status,
                    'total' => (float) $order->items()->where('vendor_id', $vendorId)->sum('line_total') ?: (float) $order->total,
                    'created_at' => $order->created_at?->toDateString(),
                ])
                ->values()
                ->all(),
            'service_requests' => ServiceRequest::query()
                ->where('vendor_id', $vendorId)
                ->latest()
                ->limit(5)
                ->get()
                ->map(fn (ServiceRequest $request): array => [
                    'id' => $request->id,
                    'request_number' => $request->request_number,
                    'status' => $request->request_status,
                    'created_at' => $request->created_at?->toDateString(),
                ])
                ->values()
                ->all(),
            'vendor_business' => [
                'store_name' => $vendor?->store_name,
                'onboarding_status' => $vendor?->onboarding_status ?? $vendor?->status ?? 'active',
                'completion_percentage' => (int) ($vendor?->completion_percentage ?? 100),
                'available_balance' => round((float) ($wallet?->balance ?? 0), 2),
                'pending_balance' => round((float) ($wallet?->pending_balance ?? 0), 2),
                'month_sales' => round($monthSales, 2),
                'commission_total' => round($commissionTotal, 2),
                'low_stock_count' => $allProducts->filter(fn (Product $p): bool => $p->isLowStock())->count(),
                'out_of_stock_count' => $allProducts->filter(fn (Product $p): bool => $p->isOutOfStock())->count(),
                'low_stock_items' => $lowStockItems,
                'open_rfqs_count' => $openRfqs,
                'pending_returns_count' => $pendingReturns,
                'expiring_documents_count' => $expiringDocs,
            ],
            'available_tools' => [
                'search_vendor_products',
                'search_vendor_services',
                'get_vendor_order_status',
                'get_vendor_service_request_status',
                'get_vendor_business_insights',
                'human_handoff',
            ],
        ];
    }

    public function adminContext(string $text): array
    {
        return [
            'products' => $this->productCards(null, $text),
            'services' => $this->serviceCards(null, $text),
            'faqs' => $this->faqs(),
            'orders' => Order::query()
                ->latest()
                ->limit(10)
                ->get()
                ->map(fn (Order $order): array => [
                    'id' => $order->id,
                    'order_number' => $order->order_number,
                    'status' => $order->status,
                    'total' => (float) $order->total,
                    'created_at' => $order->created_at?->toDateString(),
                ])
                ->values()
                ->all(),
            'service_requests' => ServiceRequest::query()
                ->latest()
                ->limit(10)
                ->get()
                ->map(fn (ServiceRequest $request): array => [
                    'id' => $request->id,
                    'request_number' => $request->request_number,
                    'status' => $request->request_status,
                    'created_at' => $request->created_at?->toDateString(),
                ])
                ->values()
                ->all(),
            'metrics' => [
                'customers' => \App\Models\User::query()->where('role', 'customer')->count(),
                'vendors' => Vendor::query()->count(),
                'products' => Product::query()->count(),
                'services' => Service::query()->count(),
                'orders' => Order::query()->count(),
                'service_requests' => ServiceRequest::query()->count(),
                'complaints' => \App\Models\Complaint::query()->count(),
            ],
            'available_tools' => [
                'get_platform_metrics',
                'get_recent_orders',
                'get_recent_service_requests',
                'search_catalog',
                'human_handoff',
            ],
        ];
    }

    public function deliveryContext(int $driverId): array
    {
        $driver = DeliveryDriver::query()->find($driverId);
        $deliveries = Delivery::query()
            ->with('order')
            ->where('delivery_driver_id', $driverId)
            ->latest()
            ->limit(10)
            ->get()
            ->map(function (Delivery $delivery): array {
                $addr = $delivery->delivery_address;
                $formattedAddress = null;
                if (is_array($addr)) {
                    $formattedAddress = implode(' - ', array_filter([
                        $addr['city'] ?? null,
                        $addr['area'] ?? null,
                        $addr['details'] ?? ($addr['street'] ?? null),
                    ]));
                } elseif (is_string($addr)) {
                    $formattedAddress = $addr;
                }

                return [
                    'id' => $delivery->id,
                    'order_number' => (string) ($delivery->order?->order_number ?? "DEL-{$delivery->id}"),
                    'status' => $this->statusLabel((string) $delivery->status),
                    'address' => $formattedAddress ?: null,
                    'delivery_fee' => (float) $delivery->delivery_fee,
                ];
            })
            ->values()
            ->all();

        $assignedCount = Delivery::query()
            ->where('delivery_driver_id', $driverId)
            ->whereNotIn('status', ['delivered', 'failed', 'cancelled'])
            ->count();
        $completedCount = Delivery::query()
            ->where('delivery_driver_id', $driverId)
            ->where('status', 'delivered')
            ->count();
        $earningsTotal = (float) DeliveryEarning::query()
            ->where('delivery_driver_id', $driverId)
            ->sum('amount');
        $todayEarnings = (float) DeliveryEarning::query()
            ->where('delivery_driver_id', $driverId)
            ->whereDate('created_at', today())
            ->sum('amount');
        $pendingEarnings = (float) DeliveryEarning::query()
            ->where('delivery_driver_id', $driverId)
            ->where('status', 'pending')
            ->sum('amount');
        $paidEarnings = (float) DeliveryEarning::query()
            ->where('delivery_driver_id', $driverId)
            ->where('status', 'paid')
            ->sum('amount');
        $hasActiveShift = \App\Models\DeliveryShiftBooking::query()
            ->where('delivery_driver_id', $driverId)
            ->where('status', 'active')
            ->exists();
        $unreadNotifications = \App\Models\DeliveryNotification::query()
            ->where('delivery_driver_id', $driverId)
            ->whereNull('read_at')
            ->count();

        return [
            'deliveries' => $deliveries,
            'driver_stats' => [
                'is_available' => (bool) ($driver?->is_available ?? false),
                'has_active_shift' => $hasActiveShift,
                'assigned' => $assignedCount,
                'completed' => $completedCount,
                'earnings' => round($earningsTotal, 2),
                'today_earnings' => round($todayEarnings, 2),
                'pending_earnings' => round($pendingEarnings, 2),
                'paid_earnings' => round($paidEarnings, 2),
                'unread_notifications' => $unreadNotifications,
            ],
            'faqs' => $this->faqs(),
            'available_tools' => [
                'get_assigned_deliveries',
                'get_delivery_otp_instructions',
                'get_driver_earnings_summary',
                'human_handoff',
            ],
        ];
    }

    public function applyCustomerReadTool(int $customerId, string $text, array $analysis): array
    {
        if (($analysis['intent'] ?? null) !== 'order_tracking') {
            return $analysis;
        }

        if (($analysis['source'] ?? null) === 'llm' && trim((string) ($analysis['reply'] ?? '')) !== '') {
            return $analysis;
        }

        $orders = Order::query()->where('customer_id', $customerId)->latest()->limit(3)->get();
        $requests = ServiceRequest::query()->where('customer_id', $customerId)->latest()->limit(3)->get();
        if ($orders->isEmpty() && $requests->isEmpty()) {
            $analysis['reply'] = 'لم أجد طلبات أو طلبات خدمات مرتبطة بحسابك حاليًا.';
            return $analysis;
        }
        $orderText = $orders->map(fn (Order $order): string => "{$order->order_number}: {$this->statusLabel((string) $order->status)}")->implode('، ');
        $serviceText = $requests->map(fn (ServiceRequest $request): string => "{$request->request_number}: {$this->statusLabel((string) $request->request_status)}")->implode('، ');
        $parts = [];
        if ($orderText !== '') {
            $parts[] = "طلبات المنتجات: {$orderText}";
        }
        if ($serviceText !== '') {
            $parts[] = "طلبات الخدمات: {$serviceText}";
        }
        $analysis['reply'] = implode("\n", $parts);
        $analysis['confidence'] = max((float) ($analysis['confidence'] ?? 0), 0.9);
        return $analysis;
    }

    private function productCards(?int $vendorId, string $text): array
    {
        $query = Product::query()->with('vendor');
        if ($vendorId !== null) {
            $query->where('vendor_id', $vendorId);
        } else {
            $query->where('status', 'approved');
        }
        $this->applySearch($query, $text, ['name', 'description']);
        $products = $query->latest()->limit(12)->get();
        if ($products->isEmpty() && trim($text) !== '') {
            $fallback = Product::query()->with('vendor');
            if ($vendorId !== null) {
                $fallback->where('vendor_id', $vendorId);
            } else {
                $fallback->where('status', 'approved');
            }
            $products = $fallback->latest()->limit(12)->get();
        }
        return $products->map(fn (Product $product): array => [
            'id' => $product->id,
            'type' => 'product',
            'name' => $product->name,
            'price' => (float) $product->price,
            'currency' => $product->currency ?? 'SAR',
            'image_url' => $product->image_url,
            'vendor_name' => $product->vendor?->store_name,
            'status' => $product->status,
            'stock_quantity' => $product->stock_quantity,
        ])->values()->all();
    }

    private function serviceCards(?int $vendorId, string $text): array
    {
        $query = Service::query()->with('vendor');
        if ($vendorId !== null) {
            $query->where('vendor_id', $vendorId);
        } else {
            $query->where('status', 'approved')->where('availability_status', '!=', 'unavailable');
        }
        $this->applySearch($query, $text, ['name', 'description']);
        $services = $query->latest()->limit(12)->get();
        if ($services->isEmpty() && trim($text) !== '') {
            $fallback = Service::query()->with('vendor');
            if ($vendorId !== null) {
                $fallback->where('vendor_id', $vendorId);
            } else {
                $fallback->where('status', 'approved')->where('availability_status', '!=', 'unavailable');
            }
            $services = $fallback->latest()->limit(12)->get();
        }
        return $services->map(fn (Service $service): array => [
            'id' => $service->id,
            'type' => 'service',
            'name' => $service->name,
            'price' => (float) $service->price,
            'currency' => $service->currency ?? 'SAR',
            'image_url' => $service->image_url,
            'vendor_name' => $service->vendor?->store_name,
            'status' => $service->status,
            'availability_status' => $service->availability_status,
        ])->values()->all();
    }

    private function faqs(): array
    {
        return Faq::query()
            ->where('status', 'active')
            ->latest()
            ->limit(12)
            ->get()
            ->map(fn (Faq $faq): array => [
                'id' => $faq->id,
                'type' => 'faq',
                'question' => $faq->question,
                'answer' => $faq->answer,
            ])
            ->values()
            ->all();
    }

    private function applySearch($query, string $text, array $columns): void
    {
        $terms = array_values(array_filter(
            preg_split('/\s+/u', mb_strtolower(trim($text))) ?: [],
            fn (string $term): bool => mb_strlen($term) >= 3
        ));
        if ($terms === []) {
            return;
        }
        $query->where(function ($nested) use ($terms, $columns): void {
            foreach (array_slice($terms, 0, 5) as $term) {
                foreach ($columns as $column) {
                    $nested->orWhere($column, 'like', '%' . $term . '%');
                }
            }
        });
    }

    private function statusLabel(string $status): string
    {
        return [
            'pending' => 'قيد الانتظار',
            'accepted' => 'مقبول',
            'assigned' => 'مسند للمندوب',
            'picked_up' => 'تم الاستلام من المتجر',
            'out_for_delivery' => 'في الطريق للعميل',
            'arrived' => 'وصل للموقع',
            'processing' => 'قيد المعالجة',
            'preparing' => 'قيد التجهيز',
            'ready_for_pickup' => 'جاهز لاستلام المندوب',
            'shipped' => 'تم الشحن',
            'delivered' => 'تم التسليم',
            'completed' => 'مكتمل',
            'cancelled' => 'ملغي',
            'rejected' => 'مرفوض',
            'failed' => 'تعذر التسليم',
            'in_progress' => 'قيد التنفيذ',
        ][$status] ?? $status;
    }
}
