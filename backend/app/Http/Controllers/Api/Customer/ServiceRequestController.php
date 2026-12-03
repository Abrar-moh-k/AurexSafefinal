<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Requests\CreateServiceRequest;
use App\Http\Resources\ServiceRequestResource;
use App\Models\Service;
use App\Models\ServiceRequest;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

class ServiceRequestController extends Controller
{
    public function index(\Illuminate\Http\Request $request): JsonResponse
    {
        $query = ServiceRequest::query()->with(['customer', 'service.vendor.user', 'service.category', 'vendor.user'])->where('customer_id', $request->user()->id);
        if ($request->filled('status')) $query->where('request_status', $request->string('status')->toString());
        $requests = $query->latest('request_date')->paginate(15);
        return response()->json(['success' => true, 'data' => ServiceRequestResource::collection($requests->items()), 'meta' => ['current_page' => $requests->currentPage(), 'last_page' => $requests->lastPage(), 'per_page' => $requests->perPage(), 'total' => $requests->total()]]);
    }

    public function store(CreateServiceRequest $request): JsonResponse
    {
        $customer = $request->user();
        $payload = $request->validated();
        $service = Service::query()
            ->with(['vendor.user', 'category'])
            ->where('status', 'approved')
            ->where('availability_status', '!=', 'unavailable')
            ->find($payload['service_id']);

        if ($service === null || $service->vendor?->status !== 'active') {
            return response()->json([
                'success' => false,
                'message' => 'This service is not available for requests.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $serviceRequest = DB::transaction(function () use ($customer, $payload, $service): ServiceRequest {
            $model = ServiceRequest::create([
                'customer_id' => $customer->id,
                'service_id' => $service->id,
                'vendor_id' => $service->vendor_id,
                'request_number' => 'SRV-' . now()->format('YmdHis') . '-' . Str::upper(Str::random(5)),
                'request_details' => $payload['request_details'],
                'request_status' => 'pending',
                'request_date' => now(),
                'scheduled_date' => $payload['scheduled_date'] ?? null,
                'scheduled_time' => $payload['scheduled_time'] ?? null,
                'estimated_duration_minutes' => $service->duration_minutes,
            ]);

            DB::table('customer_notifications')->insert([
                'customer_id' => $customer->id,
                'service_request_id' => $model->id,
                'title' => 'تم إرسال طلب الخدمة',
                'body' => "تم إرسال طلب الخدمة {$model->request_number} إلى التاجر للمراجعة.",
                'type' => 'service_request',
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            DB::table('vendor_notifications')->insert([
                'vendor_id' => $service->vendor_id,
                'service_request_id' => $model->id,
                'title' => 'طلب خدمة جديد',
                'body' => "لديك طلب خدمة جديد {$model->request_number} يحتاج إلى المراجعة.",
                'type' => 'service_request',
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            return $model;
        });

        $serviceRequest->load(['customer', 'service.vendor.user', 'service.category', 'vendor.user']);

        return response()->json([
            'success' => true,
            'message' => 'Service request created successfully.',
            'data' => new ServiceRequestResource($serviceRequest),
            'next_route' => 'service_request_tracking',
        ], Response::HTTP_CREATED);
    }

    public function show(int $serviceRequest): JsonResponse
    {
        $model = ServiceRequest::query()
            ->with(['customer', 'service.vendor.user', 'service.category', 'vendor.user'])
            ->where('customer_id', request()->user()->id)
            ->findOrFail($serviceRequest);

        return response()->json([
            'success' => true,
            'data' => new ServiceRequestResource($model),
        ]);
    }

    public function status(int $serviceRequest): JsonResponse
    {
        $model = ServiceRequest::query()
            ->where('customer_id', request()->user()->id)
            ->findOrFail($serviceRequest);

        return response()->json([
            'success' => true,
            'data' => [
                'id' => $model->id,
                'request_number' => $model->request_number,
                'request_status' => $model->request_status,
                'status_label' => ServiceRequestResource::statusLabel($model->request_status),
                'received_confirmation' => (bool) $model->received_confirmation,
                'updated_at' => $model->updated_at?->toIso8601String(),
            ],
        ]);
    }

    public function confirm(int $serviceRequest): JsonResponse
    {
        $model = ServiceRequest::query()
            ->where('customer_id', request()->user()->id)
            ->findOrFail($serviceRequest);

        if ($model->request_status !== 'completed') {
            return response()->json([
                'success' => false,
                'message' => 'Service can only be confirmed after completion.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $model->forceFill([
            'received_confirmation' => true,
            'confirmed_at' => now(),
        ])->save();

        DB::table('customer_notifications')->insert([
            'customer_id' => $model->customer_id,
            'service_request_id' => $model->id,
            'title' => 'تم تأكيد استلام الخدمة',
            'body' => "تم تأكيد استلام الخدمة للطلب {$model->request_number}.",
            'type' => 'service_request',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $model->load(['customer', 'service.vendor.user', 'service.category', 'vendor.user']);

        return response()->json([
            'success' => true,
            'message' => 'Service receipt confirmed successfully.',
            'data' => new ServiceRequestResource($model),
        ]);
    }
}
