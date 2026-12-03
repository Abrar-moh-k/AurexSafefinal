<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminServiceRequestResource;
use App\Models\ServiceRequest;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class AdminServiceRequestController extends Controller
{
    private const STATUSES = ['pending', 'accepted', 'in_progress', 'awaiting_confirmation', 'completed', 'cancelled'];

    public function index(Request $request): JsonResponse
    {
        $query = ServiceRequest::query()->with(['customer', 'service.category', 'vendor.user']);
        $this->filter($request, $query);

        $perPage = min(max($request->integer('per_page', 15), 1), 100);
        $paginator = $query->latest('request_date')->latest('id')->paginate($perPage)->withQueryString();

        return response()->json([
            'success' => true,
            'data' => AdminServiceRequestResource::collection($paginator->items())->resolve(),
            'meta' => $this->meta($paginator),
            'stats' => $this->stats(),
        ]);
    }

    public function show(ServiceRequest $serviceRequest): JsonResponse
    {
        $serviceRequest->load(['customer', 'service.category', 'vendor.user']);

        return response()->json([
            'success' => true,
            'data' => (new AdminServiceRequestResource($serviceRequest))->resolve(),
        ]);
    }

    public function updateStatus(Request $request, ServiceRequest $serviceRequest, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'string', 'in:' . implode(',', self::STATUSES)],
            'reason' => ['nullable', 'string', 'min:3', 'max:1000'],
        ]);

        $targetStatus = (string) $data['status'];
        $reason = isset($data['reason']) ? trim((string) $data['reason']) : null;
        if ($targetStatus === 'cancelled' && ($reason === null || $reason === '')) {
            return response()->json([
                'success' => false,
                'message' => 'سبب الإلغاء مطلوب.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $updated = DB::transaction(function () use ($request, $serviceRequest, $activityLogger, $targetStatus, $reason): ServiceRequest {
            $model = ServiceRequest::query()->with(['customer', 'service.category', 'vendor.user'])->lockForUpdate()->findOrFail($serviceRequest->id);
            $currentStatus = (string) $model->request_status;

            if ($currentStatus === $targetStatus) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'الطلب موجود بالفعل في الحالة المطلوبة.');
            }
            if (!$this->canTransition($currentStatus, $targetStatus)) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'انتقال حالة طلب الخدمة غير مسموح من الحالة الحالية.');
            }

            $updates = ['request_status' => $targetStatus];
            if ($targetStatus === 'completed') $updates['completed_date'] = now();
            $model->update($updates);

            $activityLogger->record(
                $request,
                'admin.service_request.status_changed',
                $model,
                'تم تحديث حالة طلب الخدمة من الإدارة.',
                ['from' => $currentStatus, 'to' => $targetStatus, 'reason' => $reason],
            );

            $this->notifyCustomer($model, $targetStatus, $reason);
            $this->notifyVendor($model, $targetStatus, $reason);

            return $model->fresh()->load(['customer', 'service.category', 'vendor.user']);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث حالة طلب الخدمة بنجاح.',
            'data' => (new AdminServiceRequestResource($updated))->resolve(),
        ]);
    }

    private function canTransition(string $from, string $to): bool
    {
        return in_array($to, match ($from) {
            'pending' => ['accepted', 'cancelled'],
            'accepted' => ['in_progress', 'cancelled'],
            'in_progress' => ['awaiting_confirmation', 'cancelled'],
            'awaiting_confirmation' => ['completed'],
            default => [],
        }, true);
    }

    private function filter(Request $request, $query): void
    {
        $search = trim($request->string('search')->toString());
        if ($search !== '') {
            $query->where(static function ($builder) use ($search): void {
                $builder->where('request_number', 'like', '%' . $search . '%')
                    ->orWhere('request_details', 'like', '%' . $search . '%')
                    ->orWhereHas('customer', static function ($customer) use ($search): void {
                        $customer->where('name', 'like', '%' . $search . '%')
                            ->orWhere('email', 'like', '%' . $search . '%')
                            ->orWhere('phone', 'like', '%' . $search . '%');
                    })
                    ->orWhereHas('service', static fn ($service) => $service->where('name', 'like', '%' . $search . '%'))
                    ->orWhereHas('vendor', static fn ($vendor) => $vendor->where('store_name', 'like', '%' . $search . '%'));
            });
        }
        if ($request->filled('status')) $query->where('request_status', $request->string('status')->toString());
        if ($request->filled('vendor_id')) $query->where('vendor_id', $request->integer('vendor_id'));
        if ($request->filled('service_id')) $query->where('service_id', $request->integer('service_id'));
    }

    private function stats(): array
    {
        $query = ServiceRequest::query();
        return [
            'total' => (clone $query)->count(),
            'pending' => (clone $query)->where('request_status', 'pending')->count(),
            'accepted' => (clone $query)->where('request_status', 'accepted')->count(),
            'in_progress' => (clone $query)->where('request_status', 'in_progress')->count(),
            'awaiting_confirmation' => (clone $query)->where('request_status', 'awaiting_confirmation')->count(),
            'completed' => (clone $query)->where('request_status', 'completed')->count(),
            'cancelled' => (clone $query)->where('request_status', 'cancelled')->count(),
        ];
    }

    private function meta($paginator): array
    {
        return [
            'current_page' => $paginator->currentPage(),
            'last_page' => $paginator->lastPage(),
            'per_page' => $paginator->perPage(),
            'total' => $paginator->total(),
        ];
    }

    private function notifyCustomer(ServiceRequest $request, string $status, ?string $reason): void
    {
        if ($request->customer_id === null) return;
        $body = 'تم تحديث طلب الخدمة ' . $request->request_number . ' إلى: ' . AdminServiceRequestResource::statusLabel($status) . '.';
        if ($reason !== null && $reason !== '') $body .= ' السبب: ' . $reason;
        DB::table('customer_notifications')->insert([
            'customer_id' => $request->customer_id,
            'service_request_id' => $request->id,
            'title' => 'تحديث حالة طلب الخدمة',
            'body' => $body,
            'type' => 'service_request',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function notifyVendor(ServiceRequest $request, string $status, ?string $reason): void
    {
        if ($request->vendor_id === null) return;
        $body = 'تم تحديث طلب الخدمة ' . $request->request_number . ' إلى: ' . AdminServiceRequestResource::statusLabel($status) . '.';
        if ($reason !== null && $reason !== '') $body .= ' السبب: ' . $reason;
        DB::table('vendor_notifications')->insert([
            'vendor_id' => $request->vendor_id,
            'service_request_id' => $request->id,
            'title' => 'تحديث حالة طلب خدمة',
            'body' => $body,
            'type' => 'service_request',
            'read_at' => null,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }
}
