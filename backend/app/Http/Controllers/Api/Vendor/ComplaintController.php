<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Http\Resources\ComplaintResource;
use App\Models\Complaint;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class ComplaintController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $vendorId = (int) $request->user()->vendor?->id;
        abort_unless($vendorId > 0, 422, 'لا يوجد متجر مرتبط بالحساب.');
        $complaints = Complaint::query()->with(['order', 'serviceRequest'])->where('vendor_id', $vendorId)->latest()->paginate(min($request->integer('per_page', 20), 50));
        return response()->json(['success' => true, 'data' => ComplaintResource::collection($complaints->items()), 'meta' => ['current_page' => $complaints->currentPage(), 'last_page' => $complaints->lastPage(), 'total' => $complaints->total()]]);
    }

    public function show(Request $request, int $complaint): JsonResponse
    {
        $vendorId = (int) $request->user()->vendor?->id;
        $model = Complaint::query()->with(['order', 'serviceRequest'])->where('vendor_id', $vendorId)->findOrFail($complaint);
        return response()->json(['success' => true, 'data' => new ComplaintResource($model)]);
    }

    public function status(Request $request, int $complaint): JsonResponse
    {
        $vendorId = (int) $request->user()->vendor?->id;
        $model = Complaint::query()->where('vendor_id', $vendorId)->findOrFail($complaint);
        return response()->json(['success' => true, 'data' => ['id' => $model->id, 'ticket_number' => $model->ticket_number, 'status' => $model->status, 'updated_at' => $model->updated_at?->toIso8601String()]]);
    }
}
