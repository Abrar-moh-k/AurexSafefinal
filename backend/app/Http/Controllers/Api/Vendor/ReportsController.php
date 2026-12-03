<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Models\CommissionEntry;
use App\Models\Order;
use App\Models\Product;
use App\Models\ProductReturn;
use App\Models\ServiceRequest;
use App\Models\VendorWallet;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\StreamedResponse;

class ReportsController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        return response()->json(['success' => true, 'data' => $this->payload($request)]);
    }

    public function export(Request $request): StreamedResponse
    {
        $data = $this->payload($request);
        $filename = 'aurexsafe-vendor-report-' . $data['period']['from'] . '-to-' . $data['period']['to'] . '.csv';
        $rows = $data['daily'];

        return response()->streamDownload(function () use ($rows): void {
            $handle = fopen('php://output', 'wb');
            fwrite($handle, "\xEF\xBB\xBF");
            fputcsv($handle, ['التاريخ', 'مبيعات المنتجات', 'عدد الطلبات', 'طلبات الخدمات', 'العمولات'], ',', '"', '\\');
            foreach ($rows as $row) {
                fputcsv($handle, [$row['date'], $row['sales_total'], $row['orders_count'], $row['service_requests_count'], $row['commission_total']], ',', '"', '\\');
            }
            fclose($handle);
        }, $filename, ['Content-Type' => 'text/csv; charset=UTF-8']);
    }

    public function printableSummary(Request $request): JsonResponse
    {
        $data = $this->payload($request);
        $vendor = $request->user()->vendor;

        return response()->json([
            'success' => true,
            'data' => [
                'title' => 'تقرير الأداء المالي والتشغيلي — ' . ($vendor?->store_name ?? 'AurexSafe Vendor'),
                'generated_at' => now()->toIso8601String(),
                'report' => $data,
            ],
        ]);
    }

    private function payload(Request $request): array
    {
        [$from, $to, $label, $periodCode] = $this->period($request);
        $vendorId = (int) $request->user()->vendor?->id;
        abort_unless($vendorId > 0, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $orders = Order::query()
            ->with(['items.product'])
            ->whereBetween('created_at', [$from->startOfDay(), $to->endOfDay()])
            ->whereHas('items', fn ($query) => $query->where('vendor_id', $vendorId))
            ->get();
        $serviceRequests = ServiceRequest::query()
            ->with('service')
            ->where('vendor_id', $vendorId)
            ->whereBetween('created_at', [$from->startOfDay(), $to->endOfDay()])
            ->get();
        $commissions = CommissionEntry::query()
            ->where('vendor_id', $vendorId)
            ->whereBetween('created_at', [$from->startOfDay(), $to->endOfDay()])
            ->get();
        $returns = ProductReturn::query()
            ->where('vendor_id', $vendorId)
            ->whereBetween('created_at', [$from->startOfDay(), $to->endOfDay()])
            ->get();
        $products = Product::query()
            ->where('vendor_id', $vendorId)
            ->get(['id', 'price', 'stock_quantity', 'reserved_quantity', 'low_stock_threshold']);
        $wallet = VendorWallet::query()->where('vendor_id', $vendorId)->first();

        $salesTotal = 0.0;
        $ordersByStatus = [];
        $daily = [];
        $topProducts = [];
        foreach ($orders as $order) {
            $status = (string) $order->status;
            $ordersByStatus[$status] = ($ordersByStatus[$status] ?? 0) + 1;
            $date = $order->created_at?->toDateString() ?? $from->toDateString();
            $this->dailyRow($daily, $date);
            $daily[$date]['orders_count']++;
            if ($status === 'cancelled') {
                continue;
            }
            foreach ($order->items->where('vendor_id', $vendorId) as $item) {
                $amount = (float) $item->line_total;
                $salesTotal += $amount;
                $daily[$date]['sales_total'] += $amount;
                $key = (string) ($item->product_id ?: 'name:' . $item->product_name);
                if (!isset($topProducts[$key])) {
                    $topProducts[$key] = ['id' => $item->product_id, 'name' => $item->product_name, 'quantity' => 0, 'sales_total' => 0.0];
                }
                $topProducts[$key]['quantity'] += (int) $item->quantity;
                $topProducts[$key]['sales_total'] += $amount;
            }
        }

        $servicesByStatus = [];
        $topServices = [];
        foreach ($serviceRequests as $serviceRequest) {
            $status = (string) $serviceRequest->request_status;
            $servicesByStatus[$status] = ($servicesByStatus[$status] ?? 0) + 1;
            $date = $serviceRequest->created_at?->toDateString() ?? $from->toDateString();
            $this->dailyRow($daily, $date);
            $daily[$date]['service_requests_count']++;
            $service = $serviceRequest->service;
            $key = (string) ($serviceRequest->service_id ?: 'name:' . ($service?->name ?? 'خدمة'));
            if (!isset($topServices[$key])) {
                $topServices[$key] = ['id' => $serviceRequest->service_id, 'name' => $service?->name ?? 'خدمة', 'requests_count' => 0, 'completed_count' => 0];
            }
            $topServices[$key]['requests_count']++;
            if ($status === 'completed') {
                $topServices[$key]['completed_count']++;
            }
        }

        $commissionTotal = (float) $commissions->sum('platform_amount');
        $vendorEarnings = (float) $commissions->sum('vendor_amount');
        $returnsTotal = (float) $returns->whereIn('status', ['approved_by_vendor', 'refund_initiated', 'completed'])->sum('approved_refund_amount');
        $inventoryValuation = (float) $products->sum(fn (Product $p): float => ((float) $p->price) * ((int) $p->stock_quantity));

        foreach ($commissions as $commission) {
            $date = $commission->created_at?->toDateString() ?? $from->toDateString();
            $this->dailyRow($daily, $date);
            $daily[$date]['commission_total'] += (float) $commission->platform_amount;
        }
        ksort($daily);
        uasort($topProducts, fn (array $a, array $b): int => $b['sales_total'] <=> $a['sales_total']);
        uasort($topServices, fn (array $a, array $b): int => $b['requests_count'] <=> $a['requests_count']);

        return [
            'period' => ['code' => $periodCode, 'from' => $from->toDateString(), 'to' => $to->toDateString(), 'label' => $label],
            'kpis' => [
                'sales_total' => round($salesTotal, 2),
                'orders_total' => $orders->count(),
                'services_total' => $serviceRequests->count(),
                'commission_total' => round($commissionTotal, 2),
                'vendor_earnings' => round($vendorEarnings, 2),
                'returns_total' => round($returnsTotal, 2),
                'returns_count' => $returns->count(),
                'inventory_valuation' => round($inventoryValuation, 2),
                'low_stock_skus' => $products->filter(fn (Product $p): bool => $p->isLowStock())->count(),
                'completed_orders' => $orders->where('status', 'delivered')->count(),
                'completed_services' => $serviceRequests->where('request_status', 'completed')->count(),
            ],
            'orders_by_status' => $this->statusRows($ordersByStatus),
            'service_requests_by_status' => $this->statusRows($servicesByStatus),
            'daily' => array_values(array_map(fn (array $row): array => $this->roundRow($row), $daily)),
            'top_products' => array_values(array_slice($topProducts, 0, 10)),
            'top_services' => array_values(array_slice($topServices, 0, 10)),
            'wallet' => $wallet ? [
                'balance' => (float) $wallet->balance,
                'pending_balance' => (float) $wallet->pending_balance,
                'lifetime_earnings' => (float) $wallet->lifetime_earnings,
                'total_withdrawn' => (float) $wallet->total_withdrawn,
                'currency' => $wallet->currency,
            ] : null,
        ];
    }

    private function period(Request $request): array
    {
        $period = $request->string('period', '30d')->toString();
        $to = CarbonImmutable::today();
        if ($period === 'custom') {
            $data = $request->validate(['from' => ['required', 'date_format:Y-m-d'], 'to' => ['required', 'date_format:Y-m-d', 'after_or_equal:from']]);
            $from = CarbonImmutable::createFromFormat('Y-m-d', $data['from']);
            $to = CarbonImmutable::createFromFormat('Y-m-d', $data['to']);
            abort_if($from->diffInDays($to) > 366, 422, 'الفترة القصوى للتقرير سنة واحدة.');
            return [$from, $to, 'فترة مخصصة', 'custom'];
        }
        $days = match ($period) {
            'today' => 0,
            '7d' => 6,
            '90d' => 89,
            'year' => 364,
            '30d' => 29,
            default => abort(422, 'قيمة الفترة غير صالحة.'),
        };
        $label = match ($period) {
            'today' => 'اليوم',
            '7d' => 'آخر 7 أيام',
            '90d' => 'آخر 90 يومًا',
            'year' => 'آخر 365 يومًا',
            default => 'آخر 30 يومًا',
        };
        return [$to->subDays($days), $to, $label, $period];
    }

    private function dailyRow(array &$daily, string $date): void
    {
        $daily[$date] ??= ['date' => $date, 'sales_total' => 0.0, 'orders_count' => 0, 'service_requests_count' => 0, 'commission_total' => 0.0];
    }

    private function roundRow(array $row): array
    {
        $row['sales_total'] = round((float) $row['sales_total'], 2);
        $row['commission_total'] = round((float) $row['commission_total'], 2);
        return $row;
    }

    private function statusRows(array $statuses): array
    {
        return array_values(array_map(fn (string $status, int $count): array => ['status' => $status, 'count' => $count], array_keys($statuses), $statuses));
    }
}
