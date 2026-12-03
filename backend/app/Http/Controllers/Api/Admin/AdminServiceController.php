<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminServiceResource;
use App\Models\Service;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class AdminServiceController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Service::query()->with(['vendor.user', 'category']);
        $this->filter($request, $query);
        $perPage = min(max($request->integer('per_page', 15), 1), 100);
        $paginator = $query->latest()->paginate($perPage)->withQueryString();
        return response()->json(['success' => true, 'data' => AdminServiceResource::collection($paginator)->resolve(), 'meta' => $this->meta($paginator), 'stats' => $this->stats()]);
    }

    public function show(Service $service): JsonResponse
    {
        return response()->json(['success' => true, 'data' => (new AdminServiceResource($service->load(['vendor.user', 'category'])))->resolve()]);
    }

    public function approve(Request $request, Service $service, ActivityLogger $activityLogger): JsonResponse
    {
        if ($service->vendor?->status !== 'active' || $service->vendor?->user?->status !== 'active') return response()->json(['success' => false, 'message' => 'لا يمكن اعتماد خدمة لتاجر غير معتمد ونشط.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        DB::transaction(function () use ($request, $service, $activityLogger): void {
            $service->update(['status' => 'approved', 'status_reason' => null, 'approved_at' => now(), 'suspended_at' => null]);
            $activityLogger->record($request, 'admin.service.approved', $service, 'تم اعتماد الخدمة.');
            $this->notifyVendor($service, 'تم اعتماد الخدمة', 'تم اعتماد خدمتك وأصبحت ظاهرة للعملاء.');
        });
        return $this->result($service, 'تم اعتماد الخدمة.');
    }

    public function reject(Request $request, Service $service, ActivityLogger $activityLogger): JsonResponse
    {
        return $this->setStatus($request, $service, 'rejected', $activityLogger);
    }

    public function suspend(Request $request, Service $service, ActivityLogger $activityLogger): JsonResponse
    {
        return $this->setStatus($request, $service, 'suspended', $activityLogger);
    }

    public function reactivate(Request $request, Service $service, ActivityLogger $activityLogger): JsonResponse
    {
        if ($service->vendor?->status !== 'active' || $service->vendor?->user?->status !== 'active') return response()->json(['success' => false, 'message' => 'لا يمكن إعادة تفعيل خدمة لتاجر غير معتمد ونشط.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        $service->update(['status' => 'approved', 'status_reason' => null, 'suspended_at' => null, 'approved_at' => $service->approved_at ?? now()]);
        $activityLogger->record($request, 'admin.service.reactivated', $service, 'تمت إعادة تفعيل الخدمة.');
        return $this->result($service, 'تمت إعادة تفعيل الخدمة.');
    }

    private function setStatus(Request $request, Service $service, string $status, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'min:3', 'max:1000']]);
        $service->update(['status' => $status, 'status_reason' => $data['reason'], 'suspended_at' => $status === 'suspended' ? now() : null]);
        $activityLogger->record($request, 'admin.service.' . $status, $service, 'تم تغيير حالة الخدمة.', ['reason' => $data['reason']]);
        $this->notifyVendor($service, $status === 'rejected' ? 'تم رفض الخدمة' : 'تم إيقاف الخدمة', $data['reason']);
        return $this->result($service, $status === 'rejected' ? 'تم رفض الخدمة.' : 'تم إيقاف الخدمة.');
    }

    private function notifyVendor(Service $service, string $title, string $body): void
    {
        if ($service->vendor_id === null) return;
        DB::table('vendor_notifications')->insert(['vendor_id' => $service->vendor_id, 'title' => $title, 'body' => $body, 'type' => 'service', 'read_at' => null, 'created_at' => now(), 'updated_at' => now()]);
    }

    private function result(Service $service, string $message): JsonResponse
    {
        return response()->json(['success' => true, 'message' => $message, 'data' => (new AdminServiceResource($service->fresh()->load(['vendor.user', 'category'])))->resolve()]);
    }

    private function filter(Request $request, $query): void
    {
        $search = trim($request->string('search')->toString());
        if ($search !== '') $query->where(static fn ($builder) => $builder->where('name', 'like', '%' . $search . '%')->orWhereHas('vendor', static fn ($vendor) => $vendor->where('store_name', 'like', '%' . $search . '%')));
        if ($request->filled('status')) $query->where('status', $request->string('status')->toString());
        if ($request->filled('category_id')) $query->where('category_id', $request->integer('category_id'));
        if ($request->filled('vendor_id')) $query->where('vendor_id', $request->integer('vendor_id'));
    }

    private function stats(): array
    {
        return ['total' => Service::query()->count(), 'pending' => Service::query()->where('status', 'pending')->count(), 'approved' => Service::query()->where('status', 'approved')->count(), 'rejected' => Service::query()->where('status', 'rejected')->count(), 'suspended' => Service::query()->where('status', 'suspended')->count()];
    }

    private function meta($paginator): array
    {
        return ['current_page' => $paginator->currentPage(), 'last_page' => $paginator->lastPage(), 'per_page' => $paginator->perPage(), 'total' => $paginator->total()];
    }
}
