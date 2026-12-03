<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Complaint;
use App\Models\Delivery;
use App\Models\Dispute;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Product;
use App\Models\Service;
use App\Models\ServiceRequest;
use App\Models\User;
use App\Models\Vendor;
use App\Support\AdminPermissionRegistry;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Global admin search.
 *
 * Every entity group is filtered by the caller's own permission, so a support
 * agent cannot discover a vendor's bank data or a finance record they may not
 * see. Groups the caller has no permission for are never queried at all.
 */
class AdminSearchController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $data = $request->validate([
            'q' => ['required', 'string', 'min:2', 'max:120'],
            'limit' => ['nullable', 'integer', 'min:1', 'max:20'],
        ]);

        $term = trim((string) $data['q']);
        $limit = (int) ($data['limit'] ?? 5);
        $user = $request->user();

        $groups = [];
        $total = 0;

        foreach (AdminPermissionRegistry::searchEntities() as $key => $definition) {
            if ($user === null || !$user->hasAdminPermission($definition['permission'])) {
                continue;
            }

            $items = $this->searchGroup($key, $term, $limit);
            $total += count($items);
            $groups[] = [
                'key' => $key,
                'label' => $definition['label'],
                'items' => $items,
            ];
        }

        return response()->json([
            'success' => true,
            'data' => $groups,
            'meta' => ['query' => $term, 'groups' => count($groups), 'results' => $total],
        ]);
    }

    /** @return array<int, array<string, mixed>> */
    private function searchGroup(string $key, string $term, int $limit): array
    {
        $like = '%' . $term . '%';
        $numeric = is_numeric($term) ? (int) $term : -1;

        return match ($key) {
            'users' => User::query()
                ->where('role', 'customer')
                ->where(fn ($query) => $query->where('name', 'like', $like)->orWhere('email', 'like', $like)->orWhere('phone', 'like', $like)->orWhere('id', $numeric))
                ->limit($limit)->get()
                ->map(fn (User $user): array => [
                    'id' => $user->id,
                    'title' => $user->name,
                    'reference' => 'CUS-' . $user->id,
                    'subtitle' => trim(($user->email ?? '') . ' · ' . ($user->phone ?? ''), ' ·'),
                    'status' => $user->status,
                    'screen' => 'users',
                ])->values()->all(),

            'vendors' => Vendor::query()
                ->where(fn ($query) => $query->where('store_name', 'like', $like)->orWhere('id', $numeric)->orWhereHas('user', fn ($user) => $user->where('name', 'like', $like)->orWhere('email', 'like', $like)))
                ->limit($limit)->get()
                ->map(fn (Vendor $vendor): array => [
                    'id' => $vendor->id,
                    'title' => $vendor->store_name,
                    'reference' => 'VND-' . $vendor->id,
                    'subtitle' => $vendor->status,
                    'status' => $vendor->status,
                    'screen' => 'vendors',
                ])->values()->all(),

            'orders' => Order::query()
                ->where(fn ($query) => $query->where('order_number', 'like', $like)->orWhere('id', $numeric)->orWhereHas('customer', fn ($customer) => $customer->where('name', 'like', $like)->orWhere('phone', 'like', $like)))
                ->limit($limit)->get()
                ->map(fn (Order $order): array => [
                    'id' => $order->id,
                    'title' => $order->order_number,
                    'reference' => $order->order_number,
                    'subtitle' => number_format((float) $order->total, 2) . ' · ' . $order->payment_status,
                    'status' => $order->status,
                    'screen' => 'orders',
                ])->values()->all(),

            'service_requests' => ServiceRequest::query()
                ->where(fn ($query) => $query->where('request_number', 'like', $like)->orWhere('id', $numeric)->orWhere('site_city', 'like', $like))
                ->limit($limit)->get()
                ->map(fn (ServiceRequest $serviceRequest): array => [
                    'id' => $serviceRequest->id,
                    'title' => $serviceRequest->request_number,
                    'reference' => $serviceRequest->request_number,
                    'subtitle' => (string) $serviceRequest->site_city,
                    'status' => $serviceRequest->request_status,
                    'screen' => 'service_requests',
                ])->values()->all(),

            'products' => Product::query()
                ->where(fn ($query) => $query->where('name', 'like', $like)->orWhere('sku', 'like', $like)->orWhere('id', $numeric))
                ->limit($limit)->get()
                ->map(fn (Product $product): array => [
                    'id' => $product->id,
                    'title' => $product->name,
                    'reference' => (string) ($product->sku ?? ('PRD-' . $product->id)),
                    'subtitle' => number_format((float) $product->price, 2),
                    'status' => $product->status,
                    'screen' => 'products',
                ])->values()->all(),

            'services' => Service::query()
                ->where(fn ($query) => $query->where('name', 'like', $like)->orWhere('id', $numeric))
                ->limit($limit)->get()
                ->map(fn (Service $service): array => [
                    'id' => $service->id,
                    'title' => $service->name,
                    'reference' => 'SRV-' . $service->id,
                    'subtitle' => (string) $service->service_type,
                    'status' => $service->status,
                    'screen' => 'services',
                ])->values()->all(),

            'payments' => Payment::query()
                ->where(fn ($query) => $query->where('provider_payment_id', 'like', $like)->orWhere('id', $numeric)->orWhereHas('order', fn ($order) => $order->where('order_number', 'like', $like)))
                ->limit($limit)->get()
                ->map(fn (Payment $payment): array => [
                    'id' => $payment->id,
                    'title' => 'PAY-' . $payment->id,
                    'reference' => (string) ($payment->provider_payment_id ?? ('PAY-' . $payment->id)),
                    'subtitle' => number_format((float) $payment->amount, 2) . ' ' . $payment->currency . ' · ' . $payment->provider,
                    'status' => $payment->status,
                    'screen' => 'payments',
                ])->values()->all(),

            'deliveries' => Delivery::query()
                ->where(fn ($query) => $query->where('id', $numeric)->orWhereHas('order', fn ($order) => $order->where('order_number', 'like', $like)))
                ->limit($limit)->get()
                ->map(fn (Delivery $delivery): array => [
                    'id' => $delivery->id,
                    'title' => 'SHP-' . $delivery->id,
                    'reference' => 'SHP-' . $delivery->id,
                    'subtitle' => 'ORDER #' . $delivery->order_id,
                    'status' => $delivery->status,
                    'screen' => 'delivery',
                ])->values()->all(),

            'complaints' => Complaint::query()
                ->where(fn ($query) => $query->where('ticket_number', 'like', $like)->orWhere('title', 'like', $like)->orWhere('id', $numeric))
                ->limit($limit)->get()
                ->map(fn (Complaint $complaint): array => [
                    'id' => $complaint->id,
                    'title' => $complaint->title,
                    'reference' => $complaint->ticket_number,
                    'subtitle' => (string) $complaint->complaint_type,
                    'status' => $complaint->status,
                    'screen' => 'complaints',
                ])->values()->all(),

            'disputes' => Dispute::query()
                ->where(fn ($query) => $query->where('case_number', 'like', $like)->orWhere('id', $numeric))
                ->limit($limit)->get()
                ->map(fn (Dispute $dispute): array => [
                    'id' => $dispute->id,
                    'title' => $dispute->case_number,
                    'reference' => $dispute->case_number,
                    'subtitle' => (string) $dispute->priority,
                    'status' => $dispute->status,
                    'screen' => 'disputes',
                ])->values()->all(),

            default => [],
        };
    }
}
