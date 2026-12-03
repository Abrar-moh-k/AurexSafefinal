<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\DeliveryResource;
use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\Order;
use App\Services\ActivityLogger;
use App\Services\Delivery\DeliveryAssignmentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class AdminDeliveryController extends Controller
{
    public function __construct(private readonly DeliveryAssignmentService $assignment) {}

    public function index(Request $request): JsonResponse
    {
        $query = Delivery::query()->with(['order.customer', 'order.items', 'driver.user', 'vendor.user', 'proof', 'statusLogs'])->latest();
        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }
        $page = $query->paginate(min(max($request->integer('per_page', 15), 1), 100));

        return response()->json([
            'success' => true,
            'data' => DeliveryResource::collection($page->items())->resolve(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function drivers(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => DeliveryDriver::query()
                ->with('user')
                ->latest()
                ->get()
                ->map(static fn (DeliveryDriver $driver): array => [
                    'id' => $driver->id,
                    'user_id' => $driver->user_id,
                    'application_number' => $driver->application_number,
                    'name' => $driver->user?->name,
                    'email' => $driver->user?->email,
                    'phone' => $driver->user?->phone,
                    'city' => $driver->city,
                    'area' => $driver->area,
                    'vehicle_type' => $driver->vehicle_type,
                    'vehicle_number' => $driver->vehicle_number,
                    'status' => $driver->status,
                    'is_available' => (bool) $driver->is_available,
                ])
                ->values()
                ->all(),
        ]);
    }

    public function updateDriverStatus(Request $request, DeliveryDriver $driver, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'in:active,suspended,rejected,documents_required'],
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        $driver->load('user');
        if ($driver->user === null) {
            return response()->json([
                'success' => false,
                'message' => 'لا يوجد حساب مستخدم مرتبط بهذا المندوب.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $oldStatus = $driver->status;
        DB::transaction(function () use ($driver, $data, $oldStatus, $request, $activityLogger): void {
            $driver->update([
                'status' => $data['status'],
                'is_available' => $data['status'] === 'active' ? $driver->is_available : false,
            ]);
            $driver->user->update([
                'status' => $data['status'] === 'documents_required' ? 'pending' : $data['status'],
                'status_reason' => $data['reason'] ?? null,
                'status_changed_at' => now(),
            ]);
            if ($data['status'] !== 'active') {
                $driver->user->tokens()->delete();
            }
            $activityLogger->record(
                $request,
                'admin.delivery_driver.status_updated',
                $driver,
                'تم تحديث حالة المندوب.',
                ['from' => $oldStatus, 'to' => $data['status'], 'reason' => $data['reason'] ?? null],
            );
        });

        $fresh = $driver->fresh()->load('user');

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث حالة المندوب بنجاح.',
            'data' => [
                'id' => $fresh->id,
                'name' => $fresh->user?->name,
                'phone' => $fresh->user?->phone,
                'status' => $fresh->status,
                'is_available' => (bool) $fresh->is_available,
            ],
        ]);
    }

    public function assign(Request $request, Order $order): JsonResponse
    {
        $data = $request->validate([
            'delivery_driver_id' => ['required', 'integer', 'exists:delivery_drivers,id'],
            'delivery_fee' => ['nullable', 'numeric', 'min:0'],
            'pickup_address' => ['nullable', 'array'],
            'pickup_latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'pickup_longitude' => ['nullable', 'numeric', 'between:-180,180'],
            'delivery_latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'delivery_longitude' => ['nullable', 'numeric', 'between:-180,180'],
        ]);

        $delivery = $this->assignment->assign($order, $data, (int) $request->user()->id);

        return response()->json([
            'success' => true,
            'message' => 'تم إسناد التوصيلة.',
            'data' => (new DeliveryResource($delivery))->resolve(),
        ]);
    }
}
