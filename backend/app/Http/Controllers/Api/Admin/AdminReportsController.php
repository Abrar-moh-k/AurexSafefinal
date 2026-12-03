<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Complaint;
use App\Models\Order;
use App\Models\Product;
use App\Models\ServiceRequest;
use App\Models\Vendor;
use Illuminate\Http\JsonResponse;
use Symfony\Component\HttpFoundation\StreamedResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AdminReportsController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $period = $request->string('period')->toString() ?: 'month';
        $since = $this->periodStart($period);
        $orders = Order::query()->when($since, fn ($query) => $query->where('created_at', '>=', $since));
        $services = ServiceRequest::query()->when($since, fn ($query) => $query->where('created_at', '>=', $since));
        $revenue = (float) (clone $orders)->whereNotIn('status', ['cancelled'])->sum('total');

        $topVendors = Vendor::query()->with('user:id,name')->withCount(['products', 'services'])->orderByDesc('products_count')->limit(10)->get()->map(static fn (Vendor $vendor): array => ['id' => $vendor->id, 'name' => $vendor->store_name, 'owner_name' => $vendor->user?->name, 'products_count' => (int) $vendor->products_count, 'services_count' => (int) $vendor->services_count, 'status' => $vendor->status])->values();
        $topProducts = Product::query()->with('vendor:id,store_name')->withSum('orderItems as sales_total', 'line_total')->withSum('orderItems as sales_quantity', 'quantity')->orderByDesc('sales_total')->limit(10)->get()->map(static fn (Product $product): array => ['id' => $product->id, 'name' => $product->name, 'vendor_name' => $product->vendor?->store_name, 'sales_total' => (float) ($product->sales_total ?? 0), 'sales_quantity' => (int) ($product->sales_quantity ?? 0), 'price' => (float) $product->price])->values();
        $orderBreakdown = (clone $orders)->selectRaw('status, COUNT(*) as total')->groupBy('status')->pluck('total', 'status');
        $serviceBreakdown = (clone $services)->selectRaw('request_status, COUNT(*) as total')->groupBy('request_status')->pluck('total', 'request_status');

        return response()->json([
            'success' => true,
            'data' => [
                'period' => $period,
                'summary' => ['revenue' => $revenue, 'orders' => (clone $orders)->count(), 'completed_orders' => (clone $orders)->where('status', 'delivered')->count(), 'service_requests' => (clone $services)->count(), 'completed_services' => (clone $services)->where('request_status', 'completed')->count(), 'average_order_value' => (float) ((clone $orders)->whereNotIn('status', ['cancelled'])->avg('total') ?? 0)],
                'orders_by_status' => $orderBreakdown->map(fn ($total, $status): array => ['status' => $status, 'status_label' => $this->orderLabel((string) $status), 'total' => (int) $total])->values(),
                'services_by_status' => $serviceBreakdown->map(fn ($total, $status): array => ['status' => $status, 'status_label' => $this->serviceLabel((string) $status), 'total' => (int) $total])->values(),
                'top_vendors' => $topVendors,
                'top_products' => $topProducts,
                'complaints' => ['total' => Complaint::query()->when($since, fn ($query) => $query->where('created_at', '>=', $since))->count(), 'open' => Complaint::query()->when($since, fn ($query) => $query->where('created_at', '>=', $since))->whereIn('status', ['pending', 'under_review'])->count(), 'resolved' => Complaint::query()->when($since, fn ($query) => $query->where('created_at', '>=', $since))->where('status', 'resolved')->count(), 'rejected' => Complaint::query()->when($since, fn ($query) => $query->where('created_at', '>=', $since))->where('status', 'rejected')->count()],
            ],
        ]);
    }

    public function export(Request $request): StreamedResponse
    {
        $period = $request->string('period')->toString() ?: 'month';
        $since = $this->periodStart($period);
        $orders = Order::query()->with('customer:id,name')->when($since, fn ($query) => $query->where('created_at', '>=', $since))->orderBy('created_at');
        return response()->streamDownload(function () use ($orders): void {
            $handle = fopen('php://output', 'wb');
            fputcsv($handle, ['رقم الطلب', 'العميل', 'الحالة', 'الإجمالي', 'تاريخ الإنشاء']);
            $orders->chunk(500, function ($rows) use ($handle): void {
                foreach ($rows as $order) fputcsv($handle, [$order->order_number, $order->customer?->name, $order->status, $order->total, optional($order->created_at)->toDateTimeString()]);
            });
            fclose($handle);
        }, 'aurexsafe-report.csv', ['Content-Type' => 'text/csv; charset=UTF-8', 'Content-Disposition' => 'attachment; filename="aurexsafe-report.csv"']);
    }

    private function periodStart(string $period): ?\Illuminate\Support\Carbon
    {
        return match ($period) {
            'today' => now()->startOfDay(),
            'week' => now()->startOfWeek(),
            'year' => now()->startOfYear(),
            'all' => null,
            default => now()->startOfMonth(),
        };
    }

    private function orderLabel(string $status): string
    {
        return ['pending' => 'قيد المراجعة', 'accepted' => 'مقبول', 'processing' => 'قيد التجهيز', 'shipped' => 'تم الشحن', 'delivered' => 'تم التسليم', 'cancelled' => 'ملغي'][$status] ?? $status;
    }

    private function serviceLabel(string $status): string
    {
        return ['pending' => 'قيد المراجعة', 'accepted' => 'مقبول', 'in_progress' => 'قيد التنفيذ', 'awaiting_confirmation' => 'بانتظار التأكيد', 'completed' => 'مكتمل', 'cancelled' => 'ملغي'][$status] ?? $status;
    }
}
