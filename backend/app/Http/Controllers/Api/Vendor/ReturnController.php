<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Models\InventoryLocation;
use App\Models\Order;
use App\Models\OrderItem;
use App\Models\ProductReturnItem;
use App\Models\ProductReturn;
use App\Models\RefundRequest;
use App\Services\VendorInventoryService;
use App\Services\ActivityLogger;
use App\Support\FinancialApprovalPolicy;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class ReturnController extends Controller
{
    public function __construct(
        private readonly VendorInventoryService $inventoryService
    ) {
    }

    public function index(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, 422, 'لا يوجد متجر مرتبط بالحساب.');

        $query = ProductReturn::query()
            ->with(['order:id,order_number,total', 'customer:id,name,phone', 'items'])
            ->where('vendor_id', $vendor->id)
            ->latest();

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $page = $query->paginate(min($request->integer('per_page', 15), 50));

        return response()->json([
            'success' => true,
            'data' => collect($page->items())->map(fn (ProductReturn $r): array => $this->formatReturn($r))->values()->all(),
            'stats' => [
                'total' => ProductReturn::where('vendor_id', $vendor->id)->count(),
                'requested' => ProductReturn::where('vendor_id', $vendor->id)->where('status', 'requested')->count(),
                'approved' => ProductReturn::where('vendor_id', $vendor->id)->whereIn('status', ['approved_by_vendor', 'item_received', 'inspected'])->count(),
                'completed' => ProductReturn::where('vendor_id', $vendor->id)->whereIn('status', ['refund_initiated', 'completed'])->count(),
                'rejected' => ProductReturn::where('vendor_id', $vendor->id)->where('status', 'rejected_by_vendor')->count(),
            ],
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function show(Request $request, ProductReturn $productReturn): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null && (int) $productReturn->vendor_id === (int) $vendor->id, 404, 'طلب الإرجاع غير موجود.');

        $productReturn->load(['order:id,order_number,total,status', 'customer:id,name,phone', 'items']);

        return response()->json([
            'success' => true,
            'data' => $this->formatReturn($productReturn),
        ]);
    }

    public function decide(Request $request, ProductReturn $productReturn): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null && (int) $productReturn->vendor_id === (int) $vendor->id, 404, 'طلب الإرجاع غير موجود.');

        $data = $request->validate([
            'decision' => ['required', Rule::in(['approve', 'reject', 'escalate'])],
            'notes' => ['required', 'string', 'min:5', 'max:2000'],
            // The database stores two decimal places. Reject excess precision
            // rather than allowing the database to round a different amount.
            'approved_refund_amount' => [Rule::requiredIf($request->input('decision') === 'approve'), 'numeric', 'decimal:0,2', 'min:0'],
        ]);

        $nextStatus = match ($data['decision']) {
            'approve' => 'approved_by_vendor',
            'reject' => 'rejected_by_vendor',
            'escalate' => 'escalated_to_admin',
        };

        \App\Support\InventoryTransaction::run(function () use (&$productReturn, $vendor, $request, $data, $nextStatus): void {
            $productReturn = ProductReturn::query()->where('vendor_id', $vendor->id)->lockForUpdate()->findOrFail($productReturn->id);
            abort_unless($productReturn->status === 'requested', 422, 'تمت معالجة قرار طلب الإرجاع مسبقًا.');
            $approvedAmount = $data['decision'] === 'approve' ? (float) $data['approved_refund_amount'] : 0.0;
            abort_if($approvedAmount > (float) $productReturn->requested_refund_amount, 422, 'المبلغ المعتمد يتجاوز المبلغ المطلوب في المرتجع.');

            $productReturn->update([
                'status' => $nextStatus,
                'vendor_response_notes' => trim($data['notes']),
                'approved_refund_amount' => $approvedAmount,
                'reviewed_by' => $request->user()->id,
                'reviewed_at' => now(),
            ]);

            DB::table('customer_notifications')->insert([
                'customer_id' => $productReturn->customer_id,
                'order_id' => $productReturn->order_id,
                'title' => 'تحديث على طلب الإرجاع ' . $productReturn->return_number,
                'body' => trim($data['notes']),
                'type' => 'return',
                'reference_type' => 'product_return',
                'reference_id' => $productReturn->id,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم تسجيل قرار المتجر على طلب الإرجاع.',
            'data' => $this->formatReturn($productReturn->fresh()->load(['order', 'customer', 'items'])),
        ]);
    }

    public function inspectAndComplete(Request $request, ProductReturn $productReturn): JsonResponse
    {
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null && (int) $productReturn->vendor_id === (int) $vendor->id, 404, 'طلب الإرجاع غير موجود.');
        $data = $request->validate([
            'inspection_notes' => ['required', 'string', 'min:5', 'max:2000'],
            'restock_items' => ['required', 'boolean'],
            'initiate_refund' => ['required', 'boolean'],
            // Every inspection requires a real condition decision. A
            // restock additionally needs the actual receiving location.
            'restock_location_id' => [Rule::requiredIf($request->boolean('restock_items')), 'integer', 'min:1'],
            'item_conditions' => ['required', 'array', 'min:1', 'max:100'],
            'item_conditions.*.id' => ['required', 'integer', 'distinct'],
            'item_conditions.*.condition' => ['required', Rule::in(['saleable', 'damaged'])],
        ]);

        \App\Support\InventoryTransaction::run(function () use ($vendor, &$productReturn, $request, $data): void {
            // Serialize the return with order cancellation and every other
            // return of this order, then re-check the state under lock.
            $order = Order::query()->lockForUpdate()->findOrFail($productReturn->order_id);
            $productReturn = ProductReturn::query()->where('vendor_id', $vendor->id)->lockForUpdate()->findOrFail($productReturn->id);
            abort_unless((int) $productReturn->order_id === (int) $order->id, 422, 'مرجع الطلب غير صالح.');
            abort_unless(in_array($productReturn->status, ['approved_by_vendor', 'item_received', 'inspected'], true),
                422, 'لا يمكن تسجيل فحص المرتجع قبل الموافقة عليه أو بعد إكماله.');
            $productReturn->load('items');
            $conditions = collect($data['item_conditions'])->keyBy(static fn ($entry) => (int) $entry['id']);
            $actualIds = $productReturn->items->pluck('id')->map(static fn ($id): int => (int) $id)->sort()->values()->all();
            $submittedIds = $conditions->keys()->map(static fn ($id): int => (int) $id)->sort()->values()->all();
            abort_unless($actualIds !== [] && $actualIds === $submittedIds, 422, 'حدد حالة كل صنف مرتجع مرة واحدة.');

            if ($data['restock_items']) {
                abort_if($productReturn->restock_approved, 422, 'سُجلت إعادة مخزون سابقة لهذا المرتجع وتحتاج مراجعة.');
                // A return restock and a later cancellation must not both add
                // back the same units. Delivered is terminal for cancellation.
                abort_unless($order->status === 'delivered', 422, 'يلزم تأكيد تسليم الطلب قبل إعادة المرتجع للمخزون.');
                $locationId = (int) $data['restock_location_id'];
                abort_unless(InventoryLocation::query()->where('vendor_id', $vendor->id)
                    ->whereKey($locationId)->where('is_active', true)->exists(), 422, 'حدد موقع استلام نشطاً تابعاً لمتجرك.');
                abort_unless($conditions->contains(static fn ($entry): bool => $entry['condition'] === 'saleable'), 422,
                    'لم تحدد أصنافاً صالحة للبيع؛ اختر عدم إعادة المخزون إذا كانت جميعها غير صالحة.');
            }
            $quantitiesByOrderItem = [];
            foreach ($productReturn->items->sortBy('order_item_id') as $item) {
                $condition = $conditions->get((int) $item->id)['condition'];
                $original = OrderItem::query()->where('order_id', $order->id)
                    ->where('vendor_id', $vendor->id)->lockForUpdate()->find($item->order_item_id);
                abort_unless($original !== null && $original->product_id !== null
                    && (int) $original->product_id === (int) $item->product_id && (int) $item->quantity > 0,
                    422, 'صنف المرتجع لا يطابق صنف الطلب الأصلي.');
                $quantitiesByOrderItem[$original->id] = ($quantitiesByOrderItem[$original->id] ?? 0) + (int) $item->quantity;
                abort_if($quantitiesByOrderItem[$original->id] > (int) $original->quantity, 422, 'كمية المرتجع تتجاوز الكمية المباعة.');
                $item->update(['condition_status' => $condition]);
                if ($data['restock_items'] && $condition === 'saleable') {
                    abort_unless((int) $item->restocked_quantity === 0, 422, 'سُجلت إعادة مخزون سابقة لهذا الصنف.');
                    $alreadyRestocked = (int) ProductReturnItem::query()->where('order_item_id', $original->id)->sum('restocked_quantity');
                    abort_if($alreadyRestocked + (int) $item->quantity > (int) $original->quantity,
                        422, 'كمية المرتجعات التي أُعيدت للمخزون تتجاوز الكمية المباعة.');
                    $this->inventoryService->adjustStock(
                        vendor: $vendor,
                        productId: (int) $item->product_id,
                        movementType: 'return_restocked',
                        quantity: (int) $item->quantity,
                        reason: 'إعادة إدخال للمخزون بعد فحص المرتجع ' . $productReturn->return_number,
                        actorUserId: (int) $request->user()->id,
                        variantId: $original->variant_id !== null ? (int) $original->variant_id : null,
                        locationId: $locationId,
                        referenceType: 'product_return',
                        referenceId: $productReturn->id
                    );
                    $item->update(['restocked_quantity' => $item->quantity]);
                }
            }

            $refundId = $productReturn->refund_request_id;
            if ($data['initiate_refund'] && $refundId !== null) {
                $probe = RefundRequest::query()->find($refundId);
                $linkedPayment = $probe === null ? null : Payment::query()->lockForUpdate()->find($probe->payment_id);
                $linked = $linkedPayment === null ? null : RefundRequest::query()->lockForUpdate()->find($refundId);
                abort_unless($linked !== null && (int) $linked->payment_id === (int) $linkedPayment->id
                    && (int) $linkedPayment->order_id === (int) $order->id
                    && (string) $linked->idempotency_key === 'vendor-return-refund-' . $productReturn->id
                    && round((float) $linked->amount, 2) === round((float) $productReturn->approved_refund_amount, 2)
                    && in_array($linked->status, [FinancialApprovalPolicy::STATUS_PENDING, FinancialApprovalPolicy::DECISION_APPROVE, FinancialApprovalPolicy::STATUS_COMPLETED], true),
                    409, 'طلب الاسترداد المرتبط غير صالح أو منتهٍ ويتطلب مراجعة.');
            }
            if ($data['initiate_refund'] && $refundId === null) {
                abort_unless($order->status === 'delivered' && (float) $productReturn->approved_refund_amount > 0,
                    422, 'يلزم طلب مسلم ومبلغ استرداد معتمد أكبر من صفر.');
                // Never guess which successful payment funded a return when
                // the order has several paid/refunded payments. Hold it for
                // finance review until allocation policy is explicitly chosen.
                // Lock in ID order before consulting the refund ledger.
                $successfulPayments = Payment::query()->where('order_id', $order->id)
                    ->whereIn('status', ['paid', 'refunded'])->orderBy('id')->lockForUpdate()->get();
                abort_if($successfulPayments->count() > 1, 409,
                    'توجد عدة دفعات ناجحة للطلب؛ يلزم تحديد الدفعة ومراجعة الاسترداد مالياً.');
                $payment = $successfulPayments->firstWhere('status', 'paid');
                abort_unless($payment !== null, 422, 'لا توجد دفعة ناجحة قابلة للاسترداد؛ يلزم التحقق المالي.');
                $key = 'vendor-return-refund-' . $productReturn->id;
                $refund = RefundRequest::query()->where('idempotency_key', $key)->lockForUpdate()->first();
                if ($refund !== null) {
                    abort_unless((int) $refund->payment_id === (int) $payment->id
                        && (int) $refund->requested_by === (int) $request->user()->id
                        && round((float) $refund->amount, 2) === round((float) $productReturn->approved_refund_amount, 2)
                        && (string) $refund->reason === 'استرداد قيمة مرتجع معتمد رقم ' . $productReturn->return_number
                        && in_array($refund->status, [FinancialApprovalPolicy::STATUS_PENDING, FinancialApprovalPolicy::DECISION_APPROVE, FinancialApprovalPolicy::STATUS_COMPLETED], true),
                        409, 'مرجع الاسترداد مرتبط بسجل مختلف أو منتهٍ ويتطلب مراجعة.');
                } else {
                    // A prior non-locking read in this transaction may have
                    // established an old REPEATABLE READ snapshot. Read the
                    // committed ledger under lock after the payment lock.
                    $committed = (float) RefundRequest::query()->where('payment_id', $payment->id)->whereIn('status', [
                        FinancialApprovalPolicy::STATUS_PENDING, FinancialApprovalPolicy::DECISION_APPROVE, FinancialApprovalPolicy::STATUS_COMPLETED,
                    ])->orderBy('id')->lockForUpdate()->get(['amount'])->sum('amount');
                    $policy = FinancialApprovalPolicy::evaluateAmount((float) $payment->amount - $committed, (float) $productReturn->approved_refund_amount);
                    abort_unless($policy['allowed'], 422, $policy['message']);
                    $refund = RefundRequest::create([
                        'payment_id' => $payment->id,
                        'requested_by' => $request->user()->id,
                        'idempotency_key' => $key,
                        'amount' => $productReturn->approved_refund_amount,
                        'reason' => 'استرداد قيمة مرتجع معتمد رقم ' . $productReturn->return_number,
                        'status' => FinancialApprovalPolicy::STATUS_PENDING,
                    ]);
                    app(ActivityLogger::class)->record($request, 'refund_requested', $refund, 'تم إنشاء طلب استرداد مرتجع بانتظار موافقة مستقلة', [
                        'payment_id' => $payment->id, 'amount' => $refund->amount,
                        'refundable_remaining' => round((float) $payment->amount - $committed - (float) $refund->amount, 2),
                    ]);
                }
                $refundId = $refund->id;
            }

            $productReturn->update([
                'status' => $data['initiate_refund'] ? 'refund_initiated' : 'completed',
                'inspection_notes' => trim($data['inspection_notes']),
                'restock_approved' => (bool) $productReturn->restock_approved || (bool) $data['restock_items'],
                'refund_request_id' => $refundId,
                'received_at' => $productReturn->received_at ?? now(),
                'completed_at' => now(),
            ]);
        });

        return response()->json([
            'success' => true,
            'message' => 'تم تسجيل نتيجة فحص المرتجع.',
            'data' => $this->formatReturn($productReturn->fresh()->load(['order', 'customer', 'items'])),
        ]);
    }

    private function formatReturn(ProductReturn $r): array
    {
        return [
            'id' => $r->id,
            'return_number' => $r->return_number,
            'order_id' => $r->order_id,
            'order_number' => $r->order?->order_number,
            'customer_name' => $r->customer?->name,
            'customer_phone' => $r->customer?->phone,
            'return_type' => $r->return_type,
            'reason' => $r->reason,
            'customer_notes' => $r->customer_notes,
            'evidence_images' => $r->evidence_images ?? [],
            'status' => $r->status,
            'vendor_response_notes' => $r->vendor_response_notes,
            'inspection_notes' => $r->inspection_notes,
            'restock_approved' => (bool) $r->restock_approved,
            'requested_refund_amount' => (float) $r->requested_refund_amount,
            'approved_refund_amount' => (float) $r->approved_refund_amount,
            'refund_request_id' => $r->refund_request_id,
            'created_at' => $r->created_at?->toIso8601String(),
            'reviewed_at' => $r->reviewed_at?->toIso8601String(),
            'completed_at' => $r->completed_at?->toIso8601String(),
            'items' => $r->relationLoaded('items') ? $r->items->map(static fn ($i): array => [
                'id' => $i->id,
                'order_item_id' => $i->order_item_id,
                'product_id' => $i->product_id,
                'product_name' => $i->product_name,
                'quantity' => (int) $i->quantity,
                'unit_price' => (float) $i->unit_price,
                'line_total' => (float) $i->line_total,
                'condition_status' => $i->condition_status,
                'restocked_quantity' => (int) $i->restocked_quantity,
            ])->values()->all() : [],
        ];
    }
}
