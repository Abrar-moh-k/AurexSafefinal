<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Http\Requests\UpdateServiceRequestStatus;
use App\Http\Resources\ServiceRequestResource;
use App\Models\ServiceRequest;
use App\Models\ServiceVisitReport;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class ServiceRequestController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $vendorId = $request->user()->vendor?->id;
        abort_unless($vendorId, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $query = ServiceRequest::with(['customer', 'service', 'visitReports'])
            ->where('vendor_id', $vendorId)
            ->latest();

        if ($request->filled('status')) {
            $query->where('request_status', $request->string('status')->toString());
        }
        if ($request->filled('search')) {
            $term = trim($request->string('search')->toString());
            $query->where('request_number', 'like', "%{$term}%");
        }

        $page = $query->paginate(min($request->integer('per_page', 15), 50));

        return response()->json([
            'success' => true,
            'data' => ServiceRequestResource::collection($page->items())->resolve(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function show(Request $request, int $serviceRequest): JsonResponse
    {
        $model = ServiceRequest::with(['customer', 'service.vendor.user', 'service.category', 'vendor.user', 'visitReports'])
            ->where('vendor_id', $request->user()->vendor?->id)
            ->findOrFail($serviceRequest);

        return response()->json([
            'success' => true,
            'data' => (new ServiceRequestResource($model))->resolve(),
        ]);
    }

    public function updateStatus(UpdateServiceRequestStatus $request, int $serviceRequest): JsonResponse
    {
        $vendor = $request->user()->vendor;
        $model = ServiceRequest::query()
            ->with(['customer', 'service.vendor.user', 'service.category', 'vendor.user', 'visitReports'])
            ->where('vendor_id', $vendor?->id)
            ->findOrFail($serviceRequest);

        $payload = $request->validated();
        if (!$this->canTransition((string) $model->request_status, (string) $payload['status'])) {
            return response()->json(['success' => false, 'message' => 'انتقال حالة طلب الخدمة غير مسموح.'], 422);
        }

        $changes = [
            'request_status' => $payload['status'],
            'scheduled_date' => $payload['scheduled_date'] ?? $model->scheduled_date,
            'scheduled_time' => $payload['scheduled_time'] ?? $model->scheduled_time,
            'estimated_arrival_minutes' => $payload['estimated_arrival_minutes'] ?? $model->estimated_arrival_minutes,
            'technician_name' => $payload['technician_name'] ?? $model->technician_name,
            'technician_avatar_url' => $payload['technician_avatar_url'] ?? $model->technician_avatar_url,
            'technician_phone' => $payload['technician_phone'] ?? $model->technician_phone,
            'rejection_reason' => $request->input('rejection_reason', $model->rejection_reason),
            'reschedule_reason' => $request->input('reschedule_reason', $model->reschedule_reason),
        ];
        if ($payload['status'] === 'completed') {
            $changes['completed_date'] = $model->completed_date ?? now();
        }

        DB::transaction(function () use ($model, $changes, $payload): void {
            $model->forceFill($changes)->save();
            DB::table('customer_notifications')->insert([
                'customer_id' => $model->customer_id,
                'service_request_id' => $model->id,
                'title' => 'تحديث حالة طلب الخدمة',
                'body' => "تم تحديث طلب الخدمة {$model->request_number} إلى: " . ServiceRequestResource::statusLabel($payload['status']),
                'type' => 'service_request',
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        });

        $model->refresh()->load(['customer', 'service.vendor.user', 'service.category', 'vendor.user', 'visitReports']);

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث حالة طلب الخدمة بنجاح.',
            'data' => new ServiceRequestResource($model),
        ]);
    }

    public function submitQuote(Request $request, int $serviceRequest): JsonResponse
    {
        $vendor = $request->user()->vendor;
        $model = ServiceRequest::query()
            ->where('vendor_id', $vendor?->id)
            ->findOrFail($serviceRequest);

        $data = $request->validate([
            'quoted_price' => ['required', 'numeric', 'min:1'],
            'quote_notes' => ['required', 'string', 'min:5', 'max:2000'],
            'scheduled_date' => ['nullable', 'date'],
            'scheduled_time' => ['nullable', 'string', 'max:40'],
        ]);

        DB::transaction(function () use ($model, $data): void {
            $model->update([
                'quoted_price' => round((float) $data['quoted_price'], 2),
                'quote_notes' => trim($data['quote_notes']),
                'quote_status' => 'pending_customer',
                'scheduled_date' => $data['scheduled_date'] ?? $model->scheduled_date,
                'scheduled_time' => $data['scheduled_time'] ?? $model->scheduled_time,
            ]);

            DB::table('customer_notifications')->insert([
                'customer_id' => $model->customer_id,
                'service_request_id' => $model->id,
                'title' => 'عرض سعر لطلب الخدمة ' . $model->request_number,
                'body' => "قدم مزود الخدمة عرض سعر بقيمة {$model->quoted_price} ر.س: {$model->quote_notes}",
                'type' => 'service_request',
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال عرض سعر الخدمة للعميل.',
            'data' => (new ServiceRequestResource($model->fresh()->load(['customer', 'service', 'visitReports'])))->resolve(),
        ]);
    }

    public function storeVisitReport(Request $request, int $serviceRequest): JsonResponse
    {
        $vendor = $request->user()->vendor;
        $model = ServiceRequest::query()
            ->where('vendor_id', $vendor?->id)
            ->findOrFail($serviceRequest);

        $data = $request->validate([
            'technician_name' => ['required', 'string', 'min:2', 'max:160'],
            'technician_phone' => ['nullable', 'string', 'max:40'],
            'visit_status' => ['required', 'in:inspected,completed,follow_up_required,failed_access'],
            'findings' => ['required', 'string', 'min:5', 'max:4000'],
            'actions_taken' => ['required', 'string', 'min:5', 'max:4000'],
            'recommendations' => ['nullable', 'string', 'max:3000'],
            'safety_compliance_result' => ['required', 'in:compliant,partially_compliant,non_compliant'],
            'next_inspection_due_at' => ['nullable', 'date'],
            'before_images' => ['nullable', 'array', 'max:6'],
            'before_images.*' => ['string', 'max:500'],
            'after_images' => ['nullable', 'array', 'max:6'],
            'after_images.*' => ['string', 'max:500'],
            'report_pdf_url' => ['nullable', 'url', 'max:500'],
            'mark_awaiting_confirmation' => ['nullable', 'boolean'],
        ]);

        $report = DB::transaction(function () use ($vendor, $model, $data): ServiceVisitReport {
            $created = ServiceVisitReport::create([
                'service_request_id' => $model->id,
                'vendor_id' => $vendor->id,
                'report_number' => 'SVR-' . now()->format('Ymd') . '-' . random_int(1000, 9999),
                'technician_name' => trim($data['technician_name']),
                'technician_phone' => $data['technician_phone'] ?? $model->technician_phone,
                'visit_status' => $data['visit_status'],
                'findings' => trim($data['findings']),
                'actions_taken' => trim($data['actions_taken']),
                'recommendations' => $data['recommendations'] ?? null,
                'safety_compliance_result' => $data['safety_compliance_result'],
                'next_inspection_due_at' => $data['next_inspection_due_at'] ?? null,
                'before_images' => $data['before_images'] ?? [],
                'after_images' => $data['after_images'] ?? [],
                'report_pdf_url' => $data['report_pdf_url'] ?? null,
            ]);

            if (!empty($data['mark_awaiting_confirmation']) && in_array($model->request_status, ['accepted', 'in_progress'], true)) {
                $model->update([
                    'request_status' => 'awaiting_confirmation',
                    'technician_name' => trim($data['technician_name']),
                ]);
            }

            DB::table('customer_notifications')->insert([
                'customer_id' => $model->customer_id,
                'service_request_id' => $model->id,
                'title' => 'تقرير فحص وتنفيذ فني جديد',
                'body' => "تم إصدار تقرير الزيارة الفنية رقم {$created->report_number} لطلب الخدمة {$model->request_number}.",
                'type' => 'service_request',
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            return $created;
        });

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ تقرير الزيارة الفنية وإشعار العميل.',
            'data' => $report,
        ], Response::HTTP_CREATED);
    }

    private function canTransition(string $from, string $to): bool
    {
        return in_array($to, match ($from) {
            'pending' => ['accepted', 'completed', 'cancelled'],
            'accepted' => ['in_progress', 'cancelled'],
            'in_progress' => ['awaiting_confirmation', 'cancelled'],
            'awaiting_confirmation' => ['completed'],
            default => [],
        }, true);
    }
}
