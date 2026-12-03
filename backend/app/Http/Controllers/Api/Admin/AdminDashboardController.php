<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\ActivityLog;
use App\Models\Category;
use App\Models\Complaint;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Product;
use App\Models\Service;
use App\Models\ServiceRequest;
use App\Models\User;
use App\Models\Vendor;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AdminDashboardController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate([
            'period' => ['nullable', 'in:today,week,month,year,all'],
            'date_from' => ['nullable', 'date'],
            'date_to' => ['nullable', 'date', 'after_or_equal:date_from'],
        ]);
        $period = (string) ($filters['period'] ?? 'month');
        [$start, $end] = $this->resolveRange($period, $filters['date_from'] ?? null, $filters['date_to'] ?? null);
        $orders = $this->dateQuery(Order::query(), 'created_at', $start, $end);
        $services = $this->dateQuery(ServiceRequest::query(), 'created_at', $start, $end);
        $payments = $this->dateQuery(Payment::query(), 'paid_at', $start, $end);
        $users = $this->dateQuery(User::query(), 'created_at', $start, $end);
        $complaints = $this->dateQuery(Complaint::query(), 'created_at', $start, $end);

        $orderStatuses = ['pending', 'accepted', 'processing', 'shipped', 'delivered', 'cancelled'];
        $serviceStatuses = ['pending', 'accepted', 'in_progress', 'awaiting_confirmation', 'completed', 'cancelled'];
        $orderCounts = (clone $orders)->selectRaw('status, COUNT(*) as total')->groupBy('status')->pluck('total', 'status');
        $serviceCounts = (clone $services)->selectRaw('request_status, COUNT(*) as total')->groupBy('request_status')->pluck('total', 'request_status');
        $paidSales = (clone $payments)->where('status', 'paid')->sum('amount');

        $pendingActions = [
            'vendors_pending' => Vendor::query()->whereIn('status', ['pending', 'under_review'])->count(),
            'products_pending' => Product::query()->where('status', 'pending')->count(),
            'services_pending' => Service::query()->where('status', 'pending')->count(),
            'complaints_open' => Complaint::query()->whereIn('status', ['pending', 'under_review'])->count(),
            'orders_new' => (clone $orders)->where('status', 'pending')->count(),
            'payments_pending' => (clone $payments)->whereIn('status', ['initiated', 'pending'])->count(),
        ];

        $riskAlerts = [
            $this->risk('failed_payments', 'مدفوعات فاشلة تحتاج متابعة', (clone $payments)->where('status', 'failed')->count(), 'high', null),
            $this->risk('pending_payments', 'مدفوعات معلقة', $pendingActions['payments_pending'], 'medium', null),
            $this->risk('cancelled_orders', 'طلبات ملغاة خلال الفترة', (clone $orders)->where('status', 'cancelled')->count(), 'medium', 6),
            $this->risk('suspended_vendors', 'تجار موقوفون', Vendor::query()->whereIn('status', ['suspended', 'blocked'])->count(), 'high', 2),
            $this->risk('open_complaints', 'شكاوى مفتوحة', $pendingActions['complaints_open'], 'high', 8),
        ];

        $recentActivities = ActivityLog::query()->with('user:id,name')->latest('created_at')->limit(8)->get()->map(static fn (ActivityLog $log): array => [
            'id' => $log->id,
            'action' => $log->action,
            'description' => $log->description,
            'user_name' => $log->user?->name,
            'created_at' => $log->created_at?->toIso8601String(),
        ])->values();
        $recentOrders = (clone $orders)->with('customer:id,name')->latest('created_at')->limit(8)->get()->map(static fn (Order $order): array => [
            'id' => $order->id,
            'order_number' => $order->order_number,
            'customer_name' => $order->customer?->name,
            'total' => (float) $order->total,
            'currency' => 'SAR',
            'status' => $order->status,
            'status_label' => self::orderStatusLabel($order->status),
            'created_at' => $order->created_at?->toIso8601String(),
        ])->values();
        $recentComplaints = (clone $complaints)->with(['customer:id,name', 'vendor:id,store_name'])->latest('created_at')->limit(8)->get()->map(static fn (Complaint $complaint): array => [
            'id' => $complaint->id,
            'ticket_number' => $complaint->ticket_number,
            'title' => $complaint->title,
            'status' => $complaint->status,
            'customer_name' => $complaint->customer?->name,
            'vendor_name' => $complaint->vendor?->store_name,
            'created_at' => $complaint->created_at?->toIso8601String(),
        ])->values();

        return response()->json([
            'success' => true,
            'data' => [
                'period' => $period,
                'date_from' => $start?->toDateString(),
                'date_to' => $end?->toDateString(),
                'generated_at' => now()->toIso8601String(),
                'stats' => [
                    'users' => User::query()->whereIn('role', ['customer', 'vendor'])->count(),
                    'customers' => User::query()->where('role', 'customer')->count(),
                    'vendors' => Vendor::query()->count(),
                    'categories' => Category::query()->count(),
                    'products' => Product::query()->count(),
                    'products_pending' => $pendingActions['products_pending'],
                    'services' => Service::query()->count(),
                    'services_pending' => $pendingActions['services_pending'],
                    'orders' => Order::query()->count(),
                    'service_requests' => ServiceRequest::query()->count(),
                    'complaints_open' => $pendingActions['complaints_open'],
                ],
                'kpis' => [
                    'operations' => [
                        'new_users' => (clone $users)->whereIn('role', ['customer', 'vendor'])->count(),
                        'new_orders' => (clone $orders)->count(),
                        'completed_orders' => (clone $orders)->where('status', 'delivered')->count(),
                        'cancelled_orders' => (clone $orders)->where('status', 'cancelled')->count(),
                        'new_service_requests' => (clone $services)->count(),
                        'open_complaints' => $pendingActions['complaints_open'],
                    ],
                    'finance' => [
                        'paid_sales' => (float) $paidSales,
                        'paid_transactions' => (clone $payments)->where('status', 'paid')->count(),
                        'failed_transactions' => (clone $payments)->where('status', 'failed')->count(),
                    ],
                ],
                'pending_actions' => $pendingActions,
                'risk_alerts' => collect($riskAlerts)->filter(fn (array $alert): bool => $alert['total'] > 0)->values(),
                'orders_overview' => collect($orderStatuses)->map(fn (string $status): array => ['status' => $status, 'status_label' => self::orderStatusLabel($status), 'total' => (int) ($orderCounts[$status] ?? 0)])->values(),
                'service_requests_overview' => collect($serviceStatuses)->map(fn (string $status): array => ['status' => $status, 'status_label' => self::serviceStatusLabel($status), 'total' => (int) ($serviceCounts[$status] ?? 0)])->values(),
                'trends' => [
                    'orders' => $this->dailyTrend(clone $orders, 'created_at', 'total'),
                    'sales' => $this->dailyTrend(clone $payments, 'paid_at', 'amount', 'paid'),
                    'complaints' => $this->dailyTrend(clone $complaints, 'created_at', null),
                ],
                'recent_activities' => $recentActivities,
                'recent_orders' => $recentOrders,
                'recent_complaints' => $recentComplaints,
            ],
        ]);
    }

    private function resolveRange(string $period, ?string $dateFrom, ?string $dateTo): array
    {
        if ($dateFrom !== null || $dateTo !== null) {
            return [Carbon::parse($dateFrom ?? now()->subDays(30)->toDateString())->startOfDay(), Carbon::parse($dateTo ?? now()->toDateString())->endOfDay()];
        }
        return match ($period) {
            'today' => [now()->startOfDay(), now()->endOfDay()],
            'week' => [now()->startOfWeek(), now()->endOfDay()],
            'year' => [now()->startOfYear(), now()->endOfDay()],
            'all' => [null, null],
            default => [now()->startOfMonth(), now()->endOfDay()],
        };
    }

    private function dateQuery($query, string $column, ?Carbon $start, ?Carbon $end)
    {
        return $query->when($start !== null, fn ($builder) => $builder->where($column, '>=', $start))->when($end !== null, fn ($builder) => $builder->where($column, '<=', $end));
    }

    private function dailyTrend($query, string $dateColumn, ?string $sumColumn = null, ?string $status = null): array
    {
        if ($status !== null) $query->where('status', $status);
        $select = $sumColumn === null ? 'DATE(' . $dateColumn . ') as bucket, COUNT(*) as total' : 'DATE(' . $dateColumn . ') as bucket, SUM(' . $sumColumn . ') as total';
        return $query->whereNotNull($dateColumn)->selectRaw($select)->groupBy('bucket')->orderBy('bucket')->get()->map(fn (object $row): array => ['date' => $row->bucket, 'total' => (float) $row->total])->values()->all();
    }

    private function risk(string $key, string $label, int $total, string $severity, ?int $routeIndex): array
    {
        return ['key' => $key, 'label' => $label, 'total' => $total, 'severity' => $severity, 'route_index' => $routeIndex];
    }

    private static function orderStatusLabel(string $status): string
    {
        return ['pending' => 'جديد', 'accepted' => 'مقبول', 'processing' => 'قيد المعالجة', 'shipped' => 'قيد الشحن', 'delivered' => 'تم التسليم', 'cancelled' => 'ملغي'][$status] ?? $status;
    }

    private static function serviceStatusLabel(string $status): string
    {
        return ['pending' => 'قيد المراجعة', 'accepted' => 'مقبول', 'in_progress' => 'قيد التنفيذ', 'awaiting_confirmation' => 'بانتظار التأكيد', 'completed' => 'مكتمل', 'cancelled' => 'ملغي'][$status] ?? $status;
    }
}
