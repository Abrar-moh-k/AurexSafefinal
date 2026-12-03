<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Models\QuoteRequest;
use App\Models\VendorQuotation;
use App\Services\VendorEligibilityService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpFoundation\Response;

class QuotationController extends Controller
{
    public function __construct(
        private readonly VendorEligibilityService $eligibility
    ) {
    }

    public function rfqs(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $query = QuoteRequest::query()
            ->with([
                'customer:id,name,phone',
                'category:id,name',
                'quotations' => fn ($q) => $q->where('vendor_id', $vendor->id),
            ])
            ->where(function ($sub) use ($vendor): void {
                $sub->whereNull('target_vendor_id')
                    ->orWhere('target_vendor_id', $vendor->id);
            })
            ->latest();

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $page = $query->paginate(min($request->integer('per_page', 15), 50));

        return response()->json([
            'success' => true,
            'data' => collect($page->items())->map(fn (QuoteRequest $rfq): array => $this->formatRfq($rfq, $vendor->id))->values()->all(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function showRfq(Request $request, QuoteRequest $quoteRequest): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');
        abort_unless(
            $quoteRequest->target_vendor_id === null || (int) $quoteRequest->target_vendor_id === (int) $vendor->id,
            Response::HTTP_NOT_FOUND,
            'طلب عرض السعر غير متاح لهذا المتجر.'
        );

        $quoteRequest->load([
            'customer:id,name,phone',
            'category:id,name',
            'quotations' => fn ($q) => $q->where('vendor_id', $vendor->id)->with('items'),
        ]);

        return response()->json([
            'success' => true,
            'data' => $this->formatRfq($quoteRequest, $vendor->id, true),
        ]);
    }

    public function index(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $query = VendorQuotation::query()
            ->with(['quoteRequest.customer:id,name', 'items'])
            ->where('vendor_id', $vendor->id)
            ->latest();

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $page = $query->paginate(min($request->integer('per_page', 15), 50));

        return response()->json([
            'success' => true,
            'data' => collect($page->items())->map(fn (VendorQuotation $q): array => $this->formatQuotation($q))->values()->all(),
            'stats' => [
                'total' => VendorQuotation::where('vendor_id', $vendor->id)->count(),
                'submitted' => VendorQuotation::where('vendor_id', $vendor->id)->where('status', 'submitted')->count(),
                'accepted' => VendorQuotation::where('vendor_id', $vendor->id)->whereIn('status', ['accepted', 'converted_to_order'])->count(),
                'rejected' => VendorQuotation::where('vendor_id', $vendor->id)->where('status', 'rejected')->count(),
            ],
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function store(Request $request, QuoteRequest $quoteRequest): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        [$allowed, $reason] = $this->eligibility->canSubmitQuotations($vendor);
        abort_unless($allowed, Response::HTTP_FORBIDDEN, (string) $reason);

        abort_unless(
            $quoteRequest->target_vendor_id === null || (int) $quoteRequest->target_vendor_id === (int) $vendor->id,
            Response::HTTP_NOT_FOUND,
            'طلب عرض السعر غير متاح لهذا المتجر.'
        );
        abort_unless(in_array($quoteRequest->status, ['open', 'quoted'], true), 422, 'لم يعد طلب عرض السعر مفتوحًا لاستقبال عروض جديدة.');

        $data = $request->validate([
            'delivery_days' => ['required', 'integer', 'min:1', 'max:365'],
            'validity_days' => ['required', 'integer', 'min:1', 'max:180'],
            'tax_amount' => ['nullable', 'numeric', 'min:0'],
            'shipping_fee' => ['nullable', 'numeric', 'min:0'],
            'discount_amount' => ['nullable', 'numeric', 'min:0'],
            'warranty_terms' => ['nullable', 'string', 'max:2000'],
            'payment_terms' => ['nullable', 'string', 'max:200'],
            'technical_notes' => ['nullable', 'string', 'max:4000'],
            'attachment_url' => ['nullable', 'url', 'max:500'],
            'items' => ['required', 'array', 'min:1', 'max:50'],
            'items.*.product_id' => ['nullable', 'integer'],
            'items.*.service_id' => ['nullable', 'integer'],
            'items.*.item_name' => ['required', 'string', 'max:180'],
            'items.*.description' => ['nullable', 'string', 'max:500'],
            'items.*.unit' => ['nullable', 'string', 'max:40'],
            'items.*.quantity' => ['required', 'integer', 'min:1', 'max:100000'],
            'items.*.unit_price' => ['required', 'numeric', 'min:0.01'],
            'items.*.warranty_months' => ['nullable', 'integer', 'min:0', 'max:240'],
        ]);

        $quotation = DB::transaction(function () use ($vendor, $quoteRequest, $data): VendorQuotation {
            $subtotal = 0.0;
            $preparedItems = [];
            foreach ($data['items'] as $item) {
                $qty = (int) $item['quantity'];
                $unitPrice = round((float) $item['unit_price'], 2);
                $lineTotal = round($qty * $unitPrice, 2);
                $subtotal += $lineTotal;
                $preparedItems[] = [
                    'product_id' => $item['product_id'] ?? null,
                    'service_id' => $item['service_id'] ?? null,
                    'item_name' => trim($item['item_name']),
                    'description' => $item['description'] ?? null,
                    'unit' => $item['unit'] ?? 'piece',
                    'quantity' => $qty,
                    'unit_price' => $unitPrice,
                    'line_total' => $lineTotal,
                    'warranty_months' => (int) ($item['warranty_months'] ?? 0),
                ];
            }

            $tax = round((float) ($data['tax_amount'] ?? 0), 2);
            $shipping = round((float) ($data['shipping_fee'] ?? 0), 2);
            $discount = round((float) ($data['discount_amount'] ?? 0), 2);
            $total = max(0.01, round($subtotal + $tax + $shipping - $discount, 2));
            $validityDays = (int) $data['validity_days'];

            $existing = VendorQuotation::query()
                ->where('quote_request_id', $quoteRequest->id)
                ->where('vendor_id', $vendor->id)
                ->first();

            $payload = [
                'subtotal' => round($subtotal, 2),
                'tax_amount' => $tax,
                'shipping_fee' => $shipping,
                'discount_amount' => $discount,
                'total_amount' => $total,
                'currency' => $quoteRequest->currency ?? 'SAR',
                'delivery_days' => (int) $data['delivery_days'],
                'validity_days' => $validityDays,
                'valid_until' => now()->addDays($validityDays)->toDateString(),
                'warranty_terms' => $data['warranty_terms'] ?? null,
                'payment_terms' => $data['payment_terms'] ?? null,
                'technical_notes' => $data['technical_notes'] ?? null,
                'attachment_url' => $data['attachment_url'] ?? null,
                'status' => 'submitted',
                'submitted_at' => now(),
            ];

            if ($existing !== null) {
                abort_if(in_array($existing->status, ['accepted', 'converted_to_order'], true), 422, 'تم اعتماد العرض مسبقًا ولا يمكن تعديله.');
                $existing->update($payload);
                $existing->items()->delete();
                $existing->items()->createMany($preparedItems);
                $quotation = $existing;
            } else {
                $quotation = VendorQuotation::create($payload + [
                    'quotation_number' => 'QT-' . now()->format('Ymd') . '-' . random_int(1000, 9999),
                    'quote_request_id' => $quoteRequest->id,
                    'vendor_id' => $vendor->id,
                ]);
                $quotation->items()->createMany($preparedItems);
            }

            if ($quoteRequest->status === 'open') {
                $quoteRequest->update(['status' => 'quoted']);
            }

            DB::table('customer_notifications')->insert([
                'customer_id' => $quoteRequest->customer_id,
                'title' => 'عرض سعر جديد لطلبك',
                'body' => "قدم المتجر ({$vendor->store_name}) عرض سعر بقيمة {$total} {$quotation->currency} على الطلب ({$quoteRequest->rfq_number}).",
                'type' => 'quotation',
                'reference_type' => 'vendor_quotation',
                'reference_id' => $quotation->id,
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            return $quotation->load(['quoteRequest.customer:id,name', 'items']);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال عرض السعر للعميل بنجاح.',
            'data' => $this->formatQuotation($quotation),
        ], Response::HTTP_CREATED);
    }

    public function show(Request $request, VendorQuotation $quotation): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null && (int) $quotation->vendor_id === (int) $vendor->id, 404, 'عرض السعر غير موجود.');
        $quotation->load(['quoteRequest.customer:id,name,phone', 'items']);

        return response()->json([
            'success' => true,
            'data' => $this->formatQuotation($quotation),
        ]);
    }

    private function formatRfq(QuoteRequest $rfq, int $vendorId, bool $detailed = false): array
    {
        $myQuote = $rfq->quotations->firstWhere('vendor_id', $vendorId);
        $base = [
            'id' => $rfq->id,
            'rfq_number' => $rfq->rfq_number,
            'title' => $rfq->title,
            'organization_name' => $rfq->organization_name,
            'description' => $rfq->description,
            'category_name' => $rfq->category?->name,
            'customer_name' => $rfq->customer?->name,
            'delivery_city' => $rfq->delivery_city,
            'delivery_address' => $rfq->delivery_address,
            'required_by_date' => $rfq->required_by_date?->toDateString(),
            'budget_estimate' => $rfq->budget_estimate !== null ? (float) $rfq->budget_estimate : null,
            'currency' => $rfq->currency ?? 'SAR',
            'status' => $rfq->status,
            'items' => $rfq->items ?? [],
            'attachments' => $rfq->attachments ?? [],
            'has_submitted_quote' => $myQuote !== null,
            'my_quotation_id' => $myQuote?->id,
            'my_quotation_status' => $myQuote?->status,
            'created_at' => $rfq->created_at?->toIso8601String(),
        ];

        if ($detailed && $myQuote !== null) {
            $base['my_quotation'] = $this->formatQuotation($myQuote);
        }

        return $base;
    }

    private function formatQuotation(VendorQuotation $q): array
    {
        return [
            'id' => $q->id,
            'quotation_number' => $q->quotation_number,
            'quote_request_id' => $q->quote_request_id,
            'rfq_number' => $q->quoteRequest?->rfq_number,
            'rfq_title' => $q->quoteRequest?->title,
            'customer_name' => $q->quoteRequest?->customer?->name,
            'subtotal' => (float) $q->subtotal,
            'tax_amount' => (float) $q->tax_amount,
            'shipping_fee' => (float) $q->shipping_fee,
            'discount_amount' => (float) $q->discount_amount,
            'total_amount' => (float) $q->total_amount,
            'currency' => $q->currency ?? 'SAR',
            'delivery_days' => (int) $q->delivery_days,
            'validity_days' => (int) $q->validity_days,
            'valid_until' => $q->valid_until?->toDateString(),
            'warranty_terms' => $q->warranty_terms,
            'payment_terms' => $q->payment_terms,
            'technical_notes' => $q->technical_notes,
            'attachment_url' => $q->attachment_url,
            'status' => $q->status,
            'converted_order_id' => $q->converted_order_id,
            'submitted_at' => $q->submitted_at?->toIso8601String(),
            'items' => $q->relationLoaded('items') ? $q->items->map(static fn ($i): array => [
                'id' => $i->id,
                'product_id' => $i->product_id,
                'service_id' => $i->service_id,
                'item_name' => $i->item_name,
                'description' => $i->description,
                'unit' => $i->unit,
                'quantity' => (int) $i->quantity,
                'unit_price' => (float) $i->unit_price,
                'line_total' => (float) $i->line_total,
                'warranty_months' => (int) $i->warranty_months,
            ])->values()->all() : [],
        ];
    }
}
