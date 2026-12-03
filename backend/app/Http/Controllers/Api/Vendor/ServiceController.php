<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Http\Requests\VendorServiceRequest;
use App\Http\Resources\VendorServiceResource;
use App\Models\Service;
use App\Services\VendorCategoryService;
use App\Services\VendorEligibilityService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class ServiceController extends Controller
{
    public function __construct(
        private readonly VendorEligibilityService $eligibility,
        private readonly VendorCategoryService $categories
    ) {
    }

    public function index(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $query = Service::with('category')->where('vendor_id', $vendor->id)->latest();
        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }
        if ($request->filled('service_type')) {
            $query->where('service_type', $request->string('service_type')->toString());
        }
        if ($request->filled('category_id')) {
            $query->where('category_id', $request->integer('category_id'));
        }
        if ($request->filled('search')) {
            $query->where('name', 'like', '%' . trim($request->string('search')->toString()) . '%');
        }

        $page = $query->paginate(min($request->integer('per_page', 15), 50));

        return response()->json([
            'success' => true,
            'data' => VendorServiceResource::collection($page->items())->resolve(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
            'stats' => $this->stats($vendor->id),
        ]);
    }

    public function store(VendorServiceRequest $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 403, 'يجب اعتماد متجر التاجر قبل إضافة الخدمات.');

        $data = $request->validated();
        [$categoryIds, $primaryCategoryId] = $this->categories->resolve($vendor, $data, 'service', (int) $data['category_id']);
        $data['category_id'] = $primaryCategoryId;

        unset($data['vendor_id']);
        $service = $vendor->services()->create($data + [
            'status' => 'pending',
            'currency' => $data['currency'] ?? 'SAR',
            'service_type' => $data['service_type'] ?? 'maintenance',
            'pricing_mode' => $data['pricing_mode'] ?? 'fixed',
            'availability_status' => $data['availability_status'] ?? 'available',
        ]);
        $service->syncCategories($categoryIds, $primaryCategoryId);

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال الخدمة للمراجعة.',
            'data' => (new VendorServiceResource($service->load('category')))->resolve(),
        ], 201);
    }

    public function show(Request $request, Service $service): JsonResponse
    {
        $this->owned($request, $service);

        return response()->json([
            'success' => true,
            'data' => (new VendorServiceResource($service->load('category')))->resolve(),
        ]);
    }

    public function update(VendorServiceRequest $request, Service $service): JsonResponse
    {
        $this->owned($request, $service);
        $vendor = $request->user()->vendor;
        $data = $request->validated();
        [$categoryIds, $primaryCategoryId] = $this->categories->resolve($vendor, $data, 'service', (int) $data['category_id']);
        $data['category_id'] = $primaryCategoryId;

        unset($data['vendor_id']);
        $service->update($data + [
            'status' => 'pending',
            'status_reason' => null,
            'approved_at' => null,
        ]);
        $service->syncCategories($categoryIds, $primaryCategoryId);

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ الخدمة وإرسالها للمراجعة.',
            'data' => (new VendorServiceResource($service->fresh()->load('category')))->resolve(),
        ]);
    }

    public function destroy(Request $request, Service $service): JsonResponse
    {
        $this->owned($request, $service);
        abort_if($service->status === 'approved', 422, 'لا يمكن حذف خدمة معتمدة؛ استخدم إخفاءها.');
        $service->delete();

        return response()->json(['success' => true, 'message' => 'تم حذف الخدمة.']);
    }

    public function availability(Request $request, Service $service): JsonResponse
    {
        $this->owned($request, $service);
        $data = $request->validate(['availability_status' => ['required', 'in:available,unavailable']]);
        $service->update(['availability_status' => $data['availability_status']]);

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث توفر الخدمة.',
            'data' => (new VendorServiceResource($service->fresh()->load('category')))->resolve(),
        ]);
    }

    private function owned(Request $request, Service $service): void
    {
        abort_unless($request->user()->vendor?->id === $service->vendor_id, Response::HTTP_NOT_FOUND, 'الخدمة غير موجودة.');
    }

    private function stats(int $vendorId): array
    {
        return [
            'total' => Service::where('vendor_id', $vendorId)->count(),
            'pending' => Service::where('vendor_id', $vendorId)->where('status', 'pending')->count(),
            'approved' => Service::where('vendor_id', $vendorId)->where('status', 'approved')->count(),
            'rejected' => Service::where('vendor_id', $vendorId)->where('status', 'rejected')->count(),
        ];
    }
}
