<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Http\Requests\CreateComplaintRequest;
use App\Http\Resources\ComplaintResource;
use App\Models\Complaint;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

class ComplaintController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Complaint::query()
            ->with(['order', 'serviceRequest'])
            ->where('customer_id', $request->user()->id);

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $complaints = $query->latest()->paginate(20);

        return response()->json([
            'success' => true,
            'data' => ComplaintResource::collection($complaints->items()),
            'meta' => [
                'current_page' => $complaints->currentPage(),
                'last_page' => $complaints->lastPage(),
                'per_page' => $complaints->perPage(),
                'total' => $complaints->total(),
            ],
        ]);
    }

    public function store(CreateComplaintRequest $request): JsonResponse
    {
        $payload = $request->validated();
        $customerId = (int) $request->user()->id;
        $vendorId = isset($payload['vendor_id']) ? (int) $payload['vendor_id'] : null;

        if (!empty($payload['order_id'])) {
            $order = DB::table('orders')
                ->leftJoin('order_items', 'orders.id', '=', 'order_items.order_id')
                ->where('orders.id', $payload['order_id'])
                ->where('orders.customer_id', $customerId)
                ->first(['orders.id', 'order_items.vendor_id']);

            if ($order === null) {
                return response()->json([
                    'success' => false,
                    'message' => 'الطلب المحدد غير موجود في حسابك.',
                ], Response::HTTP_FORBIDDEN);
            }

            $orderVendorId = $order->vendor_id !== null ? (int) $order->vendor_id : null;
            if ($vendorId !== null && $orderVendorId !== null && $vendorId !== $orderVendorId) {
                return response()->json([
                    'success' => false,
                    'message' => 'لا يمكن ربط الشكوى ببائع غير مرتبط بالطلب.',
                ], Response::HTTP_UNPROCESSABLE_ENTITY);
            }
            $vendorId ??= $orderVendorId;
        }

        if (!empty($payload['service_request_id'])) {
            $serviceRequest = DB::table('service_requests')
                ->where('id', $payload['service_request_id'])
                ->where('customer_id', $customerId)
                ->first(['id', 'vendor_id']);

            if ($serviceRequest === null) {
                return response()->json([
                    'success' => false,
                    'message' => 'طلب الخدمة المحدد غير موجود في حسابك.',
                ], Response::HTTP_FORBIDDEN);
            }

            $requestVendorId = $serviceRequest->vendor_id !== null ? (int) $serviceRequest->vendor_id : null;
            if ($vendorId !== null && $requestVendorId !== null && $vendorId !== $requestVendorId) {
                return response()->json([
                    'success' => false,
                    'message' => 'لا يمكن ربط الشكوى ببائع غير مرتبط بطلب الخدمة.',
                ], Response::HTTP_UNPROCESSABLE_ENTITY);
            }
            $vendorId ??= $requestVendorId;
        }

        $complaint = DB::transaction(function () use ($payload, $customerId, $vendorId): Complaint {
            $model = Complaint::create([
                'customer_id' => $customerId,
                'vendor_id' => $vendorId,
                'order_id' => $payload['order_id'] ?? null,
                'service_request_id' => $payload['service_request_id'] ?? null,
                'ticket_number' => 'CMP-' . now()->format('YmdHis') . '-' . Str::upper(Str::random(5)),
                'complaint_type' => $payload['complaint_type'],
                'title' => $payload['title'],
                'description' => $payload['description'],
                'preferred_contact' => $payload['preferred_contact'] ?? 'app',
                'consent_at' => now(),
                'attachment_url' => $payload['attachment_url'] ?? null,
                'attachment_name' => $payload['attachment_name'] ?? null,
                'status' => 'pending',
            ]);

            $model->updates()->create([
                'status' => 'pending',
                'note' => 'تم استلام الشكوى وستتم مراجعتها من فريق الدعم.',
                'actor_type' => 'system',
            ]);

            DB::table('customer_notifications')->insert([
                'customer_id' => $customerId,
                'title' => 'تم استلام شكواك',
                'body' => "تم إنشاء تذكرة الشكوى {$model->ticket_number} وستتم مراجعتها قريبًا.",
                'type' => 'complaint',
                'reference_type' => 'complaint',
                'reference_id' => $model->id,
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            DB::table('admin_notifications')->insert([
                'title' => 'شكوى جديدة من عميل',
                'body' => "تم إنشاء شكوى جديدة {$model->ticket_number} وتحتاج إلى المراجعة.",
                'type' => 'complaint',
                'complaint_id' => $model->id,
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            return $model;
        });

        $complaint->load(['order', 'serviceRequest', 'updates']);

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال الشكوى بنجاح.',
            'data' => new ComplaintResource($complaint),
        ], Response::HTTP_CREATED);
    }

    public function show(Request $request, int $complaint): JsonResponse
    {
        $model = Complaint::query()
            ->with(['order', 'serviceRequest', 'updates'])
            ->where('customer_id', $request->user()->id)
            ->findOrFail($complaint);

        return response()->json(['success' => true, 'data' => new ComplaintResource($model)]);
    }

    public function status(Request $request, int $complaint): JsonResponse
    {
        $model = Complaint::query()
            ->with('updates')
            ->where('customer_id', $request->user()->id)
            ->findOrFail($complaint);

        return response()->json([
            'success' => true,
            'data' => [
                'id' => $model->id,
                'ticket_number' => $model->ticket_number,
                'status' => $model->status,
                'status_label' => ComplaintResource::statusLabel($model->status),
                'resolution' => $model->resolution,
                'updated_at' => $model->updated_at?->toIso8601String(),
                'last_update' => $model->updates->last() === null ? null : [
                    'status' => $model->updates->last()->status,
                    'note' => $model->updates->last()->note,
                    'created_at' => $model->updates->last()->created_at?->toIso8601String(),
                ],
            ],
        ]);
    }
}
