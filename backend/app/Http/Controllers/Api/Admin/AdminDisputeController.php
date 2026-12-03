<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminDisputeResource;
use App\Models\Complaint;
use App\Models\Dispute;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class AdminDisputeController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $filters = $request->validate(['search' => ['nullable', 'string', 'max:120'], 'status' => ['nullable', 'in:new,under_review,waiting_customer,waiting_vendor,resolved,closed,rejected'], 'priority' => ['nullable', 'in:low,medium,high,urgent'], 'per_page' => ['nullable', 'integer', 'min:1', 'max:100']]);
        $query = Dispute::query()->with(['customer:id,name,email', 'vendor:id,store_name', 'decider:id,name'])->when(!empty($filters['search']), fn ($builder) => $builder->where('case_number', 'like', '%' . trim($filters['search']) . '%')->orWhereHas('customer', fn ($customer) => $customer->where('name', 'like', '%' . trim($filters['search']) . '%')))->when(!empty($filters['status']), fn ($builder) => $builder->where('status', $filters['status']))->when(!empty($filters['priority']), fn ($builder) => $builder->where('priority', $filters['priority']))->latest(); $page = $query->paginate((int) ($filters['per_page'] ?? 20))->withQueryString();
        return response()->json(['success' => true, 'data' => AdminDisputeResource::collection($page->items()), 'meta' => ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'per_page' => $page->perPage(), 'total' => $page->total()], 'stats' => ['total' => (clone $query)->count(), 'open' => (clone $query)->whereNotIn('status', ['resolved', 'closed', 'rejected'])->count(), 'urgent' => (clone $query)->where('priority', 'urgent')->whereNotIn('status', ['resolved', 'closed', 'rejected'])->count(), 'refund_total' => (float) (clone $query)->sum('refund_amount')]]);
    }

    public function show(Dispute $dispute): JsonResponse
    {
        $dispute->load(['customer:id,name,email,phone', 'vendor:id,store_name', 'decider:id,name', 'complaint:id,ticket_number,title,description,status']);
        return response()->json(['success' => true, 'data' => new AdminDisputeResource($dispute)]);
    }

    public function storeFromComplaint(Request $request, Complaint $complaint, ActivityLogger $logger): JsonResponse
    {
        $data = $request->validate(['priority' => ['nullable', 'in:low,medium,high,urgent'], 'evidence_url' => ['nullable', 'url', 'max:500'], 'evidence_name' => ['nullable', 'string', 'max:180']]);
        $dispute = DB::transaction(function () use ($complaint, $data, $request): Dispute {
            return Dispute::create(['complaint_id' => $complaint->id, 'order_id' => $complaint->order_id, 'service_request_id' => $complaint->service_request_id, 'customer_id' => $complaint->customer_id, 'vendor_id' => $complaint->vendor_id, 'case_number' => 'DSP-' . now()->format('ymd') . '-' . Str::upper(Str::random(8)), 'priority' => $data['priority'] ?? 'medium', 'status' => 'new', 'evidence_url' => $data['evidence_url'] ?? null, 'evidence_name' => $data['evidence_name'] ?? null]);
        });
        $logger->record($request, 'dispute_created', $dispute, 'تم فتح نزاع من شكوى', ['complaint_id' => $complaint->id]);
        return response()->json(['success' => true, 'data' => new AdminDisputeResource($dispute->load(['customer:id,name,email', 'vendor:id,store_name'])), 'message' => 'تم فتح النزاع.'], 201);
    }

    public function updateStatus(Request $request, Dispute $dispute, ActivityLogger $logger): JsonResponse
    {
        $data = $request->validate(['status' => ['required', 'in:new,under_review,waiting_customer,waiting_vendor,resolved,closed,rejected'], 'priority' => ['nullable', 'in:low,medium,high,urgent'], 'decision' => ['nullable', 'string', 'max:5000'], 'resolution' => ['nullable', 'string', 'max:5000'], 'refund_amount' => ['nullable', 'numeric', 'min:0'], 'vendor_liability_amount' => ['nullable', 'numeric', 'min:0']]);
        $allowed = ['new' => ['under_review', 'rejected'], 'under_review' => ['waiting_customer', 'waiting_vendor', 'resolved', 'rejected'], 'waiting_customer' => ['under_review', 'resolved'], 'waiting_vendor' => ['under_review', 'resolved'], 'resolved' => ['closed'], 'closed' => [], 'rejected' => []];
        abort_unless(in_array($data['status'], $allowed[$dispute->status] ?? [], true) || $data['status'] === $dispute->status, 422, 'انتقال حالة النزاع غير مسموح.');
        $old = $dispute->only(['status', 'priority', 'decision', 'resolution', 'refund_amount', 'vendor_liability_amount']);
        $dispute->fill(array_filter(['status' => $data['status'], 'priority' => $data['priority'] ?? null, 'decision' => $data['decision'] ?? null, 'resolution' => $data['resolution'] ?? null, 'refund_amount' => $data['refund_amount'] ?? null, 'vendor_liability_amount' => $data['vendor_liability_amount'] ?? null], static fn ($value) => $value !== null));
        if (in_array($dispute->status, ['resolved', 'closed', 'rejected'], true)) { $dispute->decided_by = $request->user()?->id; $dispute->decided_at = now(); }
        $dispute->save();
        $logger->record($request, 'dispute_status_updated', $dispute, 'تم تحديث حالة النزاع', ['old' => $old, 'new' => $dispute->only(array_keys($old))]);
        return response()->json(['success' => true, 'data' => new AdminDisputeResource($dispute->fresh()->load(['customer:id,name,email', 'vendor:id,store_name', 'decider:id,name'])), 'message' => 'تم تحديث النزاع.']);
    }
}
