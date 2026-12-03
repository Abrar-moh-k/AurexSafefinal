<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Models\ChatThread;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductReturn;
use App\Models\QuoteRequest;
use App\Models\Review;
use App\Models\Service;
use App\Models\ServiceRequest;
use App\Models\VendorDocument;
use App\Models\VendorWallet;
use App\Models\WithdrawalRequest;
use App\Services\VendorEligibilityService;
use App\Services\VendorOnboardingRequirementsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class DashboardController extends Controller
{
    public function __construct(
        private readonly VendorOnboardingRequirementsService $requirements,
        private readonly VendorEligibilityService $eligibility
    ) {
    }

    public function index(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $orders = Order::query()->whereHas('items', fn ($items) => $items->where('vendor_id', $vendor->id));
        $services = ServiceRequest::query()->where('vendor_id', $vendor->id);

        $totalOrdersCount = (clone $orders)->count();
        $cancelledOrdersCount = (clone $orders)->where('status', 'cancelled')->count();
        $transactionSuccessRate = $totalOrdersCount > 0
            ? round((($totalOrdersCount - $cancelledOrdersCount) / $totalOrdersCount) * 100, 1)
            : 0.0;

        $totalThreads = ChatThread::query()->where('vendor_id', $vendor->id)->count();
        $respondedThreads = ChatThread::query()->where('vendor_id', $vendor->id)->where('unread_count', 0)->count();
        $unreadChatsCount = ChatThread::query()->where('vendor_id', $vendor->id)->where('unread_count', '>', 0)->count();
        $unreadNotificationsCount = DB::table('vendor_notifications')->where('vendor_id', $vendor->id)->whereNull('read_at')->count();

        $totalServiceRequests = (clone $services)->count();
        $handledServiceRequests = (clone $services)->whereNotIn('request_status', ['pending'])->count();
        $responseDenom = $totalThreads + $totalServiceRequests;
        $responseRate = $responseDenom > 0
            ? round((($respondedThreads + $handledServiceRequests) / $responseDenom) * 100, 1)
            : 0.0;

        $allProducts = Product::query()->where('vendor_id', $vendor->id)->get([
            'id',
            'stock_quantity',
            'reserved_quantity',
            'low_stock_threshold',
            'status',
        ]);
        $productIds = $allProducts->pluck('id');
        $lowStockCount = $allProducts->filter(fn (Product $p): bool => $p->isLowStock())->count();
        $outOfStockCount = $allProducts->filter(fn (Product $p): bool => $p->isOutOfStock())->count();

        $serviceIds = Service::query()->where('vendor_id', $vendor->id)->pluck('id');
        $reviewsQuery = Review::query()
            ->where('status', 'approved')
            ->where(function ($query) use ($productIds, $serviceIds): void {
                $query->where(function ($sub) use ($productIds): void {
                    $sub->whereIn('reviewable_type', ['product', Product::class])
                        ->whereIn('reviewable_id', $productIds);
                })->orWhere(function ($sub) use ($serviceIds): void {
                    $sub->whereIn('reviewable_type', ['service', Service::class])
                        ->whereIn('reviewable_id', $serviceIds);
                });
            });
        $reviewsCount = (clone $reviewsQuery)->count();
        $positiveReviewsCount = (clone $reviewsQuery)->where('rating', '>=', 4)->count();
        $happyFeedbackRate = $reviewsCount > 0
            ? round(($positiveReviewsCount / $reviewsCount) * 100, 1)
            : 0.0;

        $vendorGrossSales = (float) DB::table('orders')
            ->join('order_items', 'orders.id', '=', 'order_items.order_id')
            ->where('order_items.vendor_id', $vendor->id)
            ->whereNotIn('orders.status', ['cancelled'])
            ->sum('order_items.line_total');

        $periodSales = (float) DB::table('orders')
            ->join('order_items', 'orders.id', '=', 'order_items.order_id')
            ->where('order_items.vendor_id', $vendor->id)
            ->whereNotIn('orders.status', ['cancelled'])
            ->where('orders.created_at', '>=', now()->startOfMonth())
            ->sum('order_items.line_total');

        $todaySales = (float) DB::table('orders')
            ->join('order_items', 'orders.id', '=', 'order_items.order_id')
            ->where('order_items.vendor_id', $vendor->id)
            ->whereNotIn('orders.status', ['cancelled'])
            ->whereDate('orders.created_at', now()->toDateString())
            ->sum('order_items.line_total');

        $openRfqsCount = QuoteRequest::query()
            ->whereIn('status', ['open', 'quoted'])
            ->where(function ($q) use ($vendor): void {
                $q->whereNull('target_vendor_id')->orWhere('target_vendor_id', $vendor->id);
            })
            ->count();

        $pendingReturnsCount = ProductReturn::query()
            ->where('vendor_id', $vendor->id)
            ->whereIn('status', ['requested', 'approved_by_vendor', 'item_received'])
            ->count();

        $expiringDocumentsCount = VendorDocument::query()
            ->where('vendor_id', $vendor->id)
            ->whereNotNull('expiry_date')
            ->whereDate('expiry_date', '<=', now()->addDays(30)->toDateString())
            ->count();

        $wallet = VendorWallet::query()->firstOrCreate(
            ['vendor_id' => $vendor->id],
            ['currency' => 'SAR']
        );

        $recentTransactions = $wallet->transactions()
            ->latest()
            ->limit(5)
            ->get()
            ->map(fn ($tx): array => [
                'id' => $tx->id,
                'type' => $tx->type,
                'amount' => (float) $tx->amount,
                'status' => $tx->status,
                'description' => $tx->description,
                'created_at' => $tx->created_at?->toIso8601String(),
            ])
            ->values();

        $recentPayouts = WithdrawalRequest::query()
            ->where('vendor_id', $vendor->id)
            ->latest()
            ->limit(5)
            ->get()
            ->map(fn ($payout): array => [
                'id' => $payout->id,
                'amount' => (float) $payout->amount,
                'status' => $payout->status,
                'reason' => $payout->reason,
                'created_at' => $payout->created_at?->toIso8601String(),
            ])
            ->values();

        $alerts = [];
        if ($outOfStockCount > 0) {
            $alerts[] = ['type' => 'danger', 'code' => 'out_of_stock', 'title' => 'منتجات نفد مخزونها', 'message' => "يوجد {$outOfStockCount} منتج نفد من المخزون ويحتاج إلى تغذية فورية."];
        }
        if ($lowStockCount > 0) {
            $alerts[] = ['type' => 'warning', 'code' => 'low_stock', 'title' => 'تنبيه انخفاض المخزون', 'message' => "يوجد {$lowStockCount} منتج وصل إلى الحد الأدنى للتنبيه."];
        }
        if ($expiringDocumentsCount > 0) {
            $alerts[] = ['type' => 'warning', 'code' => 'expiring_docs', 'title' => 'وثائق امتثال تقترب من الانتهاء', 'message' => "لديك {$expiringDocumentsCount} وثيقة منتهية أو تنتهي خلال 30 يومًا."];
        }
        if ($pendingReturnsCount > 0) {
            $alerts[] = ['type' => 'info', 'code' => 'pending_returns', 'title' => 'طلبات إرجاع بانتظار المراجعة', 'message' => "يوجد {$pendingReturnsCount} طلب إرجاع بانتظار قرار المتجر."];
        }

        return response()->json([
            'success' => true,
            'data' => [
                'vendor' => [
                    'id' => $vendor->id,
                    'store_name' => $vendor->store_name,
                    'business_type' => $vendor->business_type,
                    'status' => $vendor->status,
                    'onboarding_status' => $vendor->onboarding_status ?? ($vendor->status === 'active' ? 'active' : 'draft'),
                    'onboarding_status_label_ar' => $this->requirements->statusLabel((string) ($vendor->onboarding_status ?: $vendor->status)),
                    'completion_percentage' => (int) ($vendor->completion_percentage ?? 100),
                    'logo_url' => $vendor->logo_url,
                    'banner_url' => $vendor->banner_url,
                ],
                'stats' => [
                    'products_count' => $allProducts->count(),
                    'pending_products_count' => $allProducts->where('status', 'pending')->count(),
                    'low_stock_count' => $lowStockCount,
                    'out_of_stock_count' => $outOfStockCount,
                    'services_count' => $serviceIds->count(),
                    'pending_services_count' => Service::where('vendor_id', $vendor->id)->where('status', 'pending')->count(),
                    'new_orders_count' => (clone $orders)->whereIn('status', ['pending', 'accepted'])->count(),
                    'processing_orders_count' => (clone $orders)->whereIn('status', ['processing', 'ready_for_pickup'])->count(),
                    'pending_service_requests_count' => (clone $services)->whereIn('request_status', ['pending', 'accepted'])->count(),
                    'open_rfqs_count' => $openRfqsCount,
                    'pending_returns_count' => $pendingReturnsCount,
                    'unread_notifications_count' => $unreadNotificationsCount,
                    'unread_chats_count' => $unreadChatsCount,
                    'expiring_documents_count' => $expiringDocumentsCount,
                    'today_sales' => $todaySales,
                    'gross_sales' => $vendorGrossSales,
                ],
                'kpis' => [
                    'transaction_success_rate' => $transactionSuccessRate,
                    'response_rate' => $responseRate,
                    'happy_feedback_rate' => $happyFeedbackRate,
                    'total_orders' => $totalOrdersCount,
                    'reviews_count' => $reviewsCount,
                ],
                'earnings' => [
                    'lifetime_earnings' => max((float) $wallet->lifetime_earnings, $vendorGrossSales),
                    'period_earnings' => $periodSales,
                    'today_earnings' => $todaySales,
                    'available_balance' => (float) $wallet->balance,
                    'pending_balance' => (float) $wallet->pending_balance,
                    'total_withdrawn' => (float) $wallet->total_withdrawn,
                    'currency' => $wallet->currency ?? 'SAR',
                ],
                'alerts' => $alerts,
                'eligibility' => $this->eligibility->summary($vendor),
                'recent_transactions' => $recentTransactions,
                'recent_payouts' => $recentPayouts,
                'recent_orders' => (clone $orders)
                    ->latest()
                    ->limit(5)
                    ->get()
                    ->map(fn ($order): array => [
                        'id' => $order->id,
                        'order_number' => $order->order_number,
                        'status' => $order->status,
                        'total' => (float) $order->items()->where('vendor_id', $vendor->id)->sum('line_total') ?: (float) $order->total,
                        'created_at' => $order->created_at?->toIso8601String(),
                    ])
                    ->values(),
                'recent_service_requests' => (clone $services)
                    ->with('service')
                    ->latest()
                    ->limit(5)
                    ->get()
                    ->map(fn ($item): array => [
                        'id' => $item->id,
                        'request_number' => $item->request_number,
                        'service_name' => $item->service?->name,
                        'status' => $item->request_status,
                        'created_at' => $item->created_at?->toIso8601String(),
                    ])
                    ->values(),
            ],
        ]);
    }
}
