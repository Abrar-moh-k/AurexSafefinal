<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminComplaintResource;
use App\Models\Complaint;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class AdminComplaintController extends Controller
{
    private const STATUSES = ['pending', 'under_review', 'resolved', 'rejected'];

    public function index(Request $request): JsonResponse
    {
        $query = Complaint::query()->with(['customer', 'vendor.user', 'order', 'serviceRequest']);
        $this->filter($request, $query);
        $perPage = min(max($request->integer('per_page', 15), 1), 100);
        $paginator = $query->latest()->paginate($perPage)->withQueryString();

        return response()->json([
            'success' => true,
            'data' => AdminComplaintResource::collection($paginator->items())->resolve(),
            'meta' => $this->meta($paginator),
            'stats' => $this->stats(),
        ]);
    }

    public function show(Complaint $complaint): JsonResponse
    {
        $complaint->load(['customer', 'vendor.user', 'order', 'serviceRequest']);
        return response()->json([
            'success' => true,
            'data' => (new AdminComplaintResource($complaint))->resolve(),
        ]);
    }

    public function updateStatus(Request $request, Complaint $complaint, ActivityLogger $activityLogger): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'string', 'in:' . implode(',', self::STATUSES)],
            'resolution' => ['nullable', 'string', 'min:3', 'max:5000'],
        ]);
        $targetStatus = (string) $data['status'];
        $resolution = isset($data['resolution']) ? trim((string) $data['resolution']) : null;
        if (in_array($targetStatus, ['resolved', 'rejected'], true) && ($resolution === null || $resolution === '')) {
            return response()->json(['success' => false, 'message' => 'الحل أو سبب القرار مطلوب.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $updated = DB::transaction(function () use ($request, $complaint, $activityLogger, $targetStatus, $resolution): Complaint {
            $model = Complaint::query()->with(['customer', 'vendor.user', 'order', 'serviceRequest'])->lockForUpdate()->findOrFail($complaint->id);
            $currentStatus = (string) $model->status;
            if ($currentStatus === $targetStatus) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'الشكوى موجودة بالفعل في الحالة المطلوبة.');
            }
            if (!$this->canTransition($currentStatus, $targetStatus)) {
                abort(Response::HTTP_UNPROCESSABLE_ENTITY, 'انتقال حالة الشكوى غير مسموح من الحالة الحالية.');
            }

            $updates = ['status' => $targetStatus];
            if ($resolution !== null && $resolution !== '') $updates['resolution'] = $resolution;
            if (in_array($targetStatus, ['resolved', 'rejected'], true)) $updates['reviewed_at'] = now();
            $model->update($updates);

            // Timeline entry so the customer app can show real progress.
            $model->updates()->create([
                'status' => $targetStatus,
                'note' => $resolution,
                'actor_type' => 'admin',
                'actor_id' => $request->user()?->id,
            ]);

            DB::table('admin_notifications')->where('complaint_id', $model->id)->whereNull('read_at')->update(['read_at' => now(), 'updated_at' => now()]);
            $activityLogger->record($request, 'admin.complaint.status_changed', $model, 'تم تحديث حالة الشكوى من الإدارة.', ['from' => $currentStatus, 'to' => $targetStatus, 'resolution' => $resolution]);
            $this->notifyCustomer($model, $targetStatus, $resolution);
            $this->notifyVendor($model, $targetStatus, $resolution);

            return $model->fresh()->load(['customer', 'vendor.user', 'order', 'serviceRequest']);
        });

        return response()->json(['success' => true, 'message' => 'تم تحديث الشكوى بنجاح.', 'data' => (new AdminComplaintResource($updated))->resolve()]);
    }

    private function canTransition(string $from, string $to): bool
    {
        return in_array($to, match ($from) {
            'pending' => ['under_review', 'rejected'],
            'under_review' => ['resolved', 'rejected'],
            default => [],
        }, true);
    }

    private function filter(Request $request, $query): void
    {
        $search = trim($request->string('search')->toString());
        if ($search !== '') {
            $query->where(static function ($builder) use ($search): void {
                $builder->where('ticket_number', 'like', '%' . $search . '%')
                    ->orWhere('title', 'like', '%' . $search . '%')
                    ->orWhere('description', 'like', '%' . $search . '%')
                    ->orWhereHas('customer', static function ($customer) use ($search): void {
                        $customer->where('name', 'like', '%' . $search . '%')->orWhere('email', 'like', '%' . $search . '%')->orWhere('phone', 'like', '%' . $search . '%');
                    })
                    ->orWhereHas('vendor', static fn ($vendor) => $vendor->where('store_name', 'like', '%' . $search . '%'));
            });
        }
        if ($request->filled('status')) $query->where('status', $request->string('status')->toString());
        if ($request->filled('complaint_type')) $query->where('complaint_type', $request->string('complaint_type')->toString());
        if ($request->filled('vendor_id')) $query->where('vendor_id', $request->integer('vendor_id'));
    }

    private function stats(): array
    {
        $query = Complaint::query();
        return [
            'total' => (clone $query)->count(),
            'pending' => (clone $query)->where('status', 'pending')->count(),
            'under_review' => (clone $query)->where('status', 'under_review')->count(),
            'resolved' => (clone $query)->where('status', 'resolved')->count(),
            'rejected' => (clone $query)->where('status', 'rejected')->count(),
        ];
    }

    private function meta($paginator): array
    {
        return ['current_page' => $paginator->currentPage(), 'last_page' => $paginator->lastPage(), 'per_page' => $paginator->perPage(), 'total' => $paginator->total()];
    }

    private function notifyCustomer(Complaint $complaint, string $status, ?string $resolution): void
    {
        $body = 'تم تحديث شكواك ' . $complaint->ticket_number . ' إلى: ' . AdminComplaintResource::statusLabel($status) . '.';
        if ($resolution !== null && $resolution !== '') $body .= ' التفاصيل: ' . $resolution;
        DB::table('customer_notifications')->insert([
            'customer_id' => $complaint->customer_id,
            'title' => 'تحديث الشكوى',
            'body' => $body,
            'type' => 'complaint',
            'reference_type' => 'complaint',
            'reference_id' => $complaint->id,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function notifyVendor(Complaint $complaint, string $status, ?string $resolution): void
    {
        if ($complaint->vendor_id === null) return;
        $body = 'تم تحديث الشكوى المرتبطة بك ' . $complaint->ticket_number . ' إلى: ' . AdminComplaintResource::statusLabel($status) . '.';
        if ($resolution !== null && $resolution !== '') $body .= ' التفاصيل: ' . $resolution;
        DB::table('vendor_notifications')->insert([
            'vendor_id' => $complaint->vendor_id,
            'title' => 'تحديث شكوى مرتبطة بمتجرك',
            'body' => $body,
            'type' => 'complaint',
            'read_at' => null,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }
}
