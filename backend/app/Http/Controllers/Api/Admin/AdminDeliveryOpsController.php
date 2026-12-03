<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Api\Delivery\DeliveryDocumentController;
use App\Http\Controllers\Api\Delivery\DeliveryEarningsController;
use App\Http\Controllers\Api\Delivery\DeliverySafetyController;
use App\Http\Controllers\Api\Delivery\DeliveryShiftController;
use App\Http\Controllers\Api\Delivery\DeliverySupportController;
use App\Http\Controllers\Controller;
use App\Models\DeliveryDocument;
use App\Models\DeliveryDriver;
use App\Models\DeliveryPayout;
use App\Models\DeliveryReward;
use App\Models\DeliverySafetyIncident;
use App\Models\DeliveryShift;
use App\Models\DeliverySupportTicket;
use App\Services\ActivityLogger;
use App\Services\Delivery\DeliveryNotificationService;
use App\Services\Delivery\DeliveryDocumentService;
use App\Services\Delivery\DeliveryPayoutLedger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpFoundation\StreamedResponse;

/**
 * Admin-side delivery operations.
 *
 * Every mutation is scoped, validated server-side and written to the audit
 * log with the acting admin. Money movements (payout review) are idempotent
 * and transactional so a double click cannot double-pay a driver.
 */
class AdminDeliveryOpsController extends Controller
{
    public function __construct(
        private readonly DeliveryNotificationService $notifications,
        private readonly ActivityLogger $activityLogger,
    ) {}

    // ---------------------------------------------------------------- shifts
    public function shifts(Request $request): JsonResponse
    {
        $query = DeliveryShift::query()->with('driver.user')->orderByDesc('start_at');

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }
        if ($request->filled('from')) {
            $query->where('start_at', '>=', $request->date('from')->startOfDay());
        }

        return response()->json([
            'success' => true,
            'data' => $query->limit(200)->get()->map(static fn (DeliveryShift $shift): array => DeliveryShiftController::payload($shift, null) + [
                'driver_name' => $shift->driver?->user?->name,
                'driver_phone' => $shift->driver?->user?->phone,
            ])->all(),
        ]);
    }

    public function storeShift(Request $request): JsonResponse
    {
        $data = $request->validate([
            'zone' => ['nullable', 'string', 'max:120'],
            'start_at' => ['required', 'date', 'after:now'],
            'end_at' => ['required', 'date', 'after:start_at'],
            'repeat_days' => ['nullable', 'integer', 'between:1,30'],
        ]);

        $start = \Illuminate\Support\Carbon::parse($data['start_at']);
        $end = \Illuminate\Support\Carbon::parse($data['end_at']);
        if ($start->diffInMinutes($end) > 720) {
            throw ValidationException::withMessages(['end_at' => 'لا يمكن أن تتجاوز المناوبة 12 ساعة.']);
        }

        $repeat = (int) ($data['repeat_days'] ?? 1);
        $created = DB::transaction(function () use ($start, $end, $data, $repeat): array {
            $shifts = [];
            for ($i = 0; $i < $repeat; $i++) {
                $shifts[] = DeliveryShift::create([
                    'zone' => $data['zone'] ?? null,
                    'start_at' => $start->copy()->addDays($i),
                    'end_at' => $end->copy()->addDays($i),
                    'status' => 'available',
                ]);
            }

            return $shifts;
        });

        $this->activityLogger->record($request, 'admin.delivery_shift.created', null, 'تم إنشاء مناوبات توصيل.', [
            'count' => count($created),
            'zone' => $data['zone'] ?? null,
        ]);

        return response()->json([
            'success' => true,
            'message' => 'تم إنشاء ' . count($created) . ' مناوبة.',
            'data' => array_map(static fn (DeliveryShift $shift): array => DeliveryShiftController::payload($shift, null), $created),
        ], Response::HTTP_CREATED);
    }

    public function destroyShift(Request $request, DeliveryShift $shift): JsonResponse
    {
        if ($shift->status === 'in_progress') {
            return response()->json([
                'success' => false,
                'message' => 'لا يمكن حذف مناوبة قيد التنفيذ.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $this->activityLogger->record($request, 'admin.delivery_shift.deleted', $shift, 'تم حذف مناوبة توصيل.');
        $shift->delete();

        return response()->json(['success' => true, 'message' => 'تم حذف المناوبة.']);
    }

    // ------------------------------------------------------------- documents
    public function documents(Request $request): JsonResponse
    {
        $query = DeliveryDocument::query()->with('driver.user')->latest();

        if ($request->filled('review_status')) {
            $query->where('review_status', $request->string('review_status')->toString());
        }
        if ($request->filled('driver_id')) {
            $query->where('delivery_driver_id', $request->integer('driver_id'));
        }

        $page = $query->paginate(min(max($request->integer('per_page', 20), 1), 100));

        return response()->json([
            'success' => true,
            'data' => array_map(static fn (DeliveryDocument $doc): array => DeliveryDocumentController::payload($doc) + [
                'driver_id' => $doc->delivery_driver_id,
                'driver_name' => $doc->driver?->user?->name,
                'driver_phone' => $doc->driver?->user?->phone,
            ], $page->items()),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
                'pending' => DeliveryDocument::query()->where('review_status', 'pending')->count(),
            ],
        ]);
    }

    public function downloadDocument(Request $request, DeliveryDocument $document, DeliveryDocumentService $documents): StreamedResponse
    {
        $response = $documents->download($document);
        $this->activityLogger->record($request, 'admin.delivery_document.accessed', $document, 'تم الوصول إلى وثيقة مندوب.', [
            'driver_id' => $document->delivery_driver_id,
        ]);
        return $response;
    }

    public function reviewDocument(Request $request, DeliveryDocument $document): JsonResponse
    {
        $data = $request->validate([
            'review_status' => ['required', 'string', 'in:approved,rejected'],
            'rejection_reason' => ['required_if:review_status,rejected', 'nullable', 'string', 'max:1000'],
        ]);

        $document->update([
            'review_status' => $data['review_status'],
            'reviewed_by' => $request->user()->id,
            'reviewed_at' => now(),
            'rejection_reason' => $data['review_status'] === 'rejected' ? $data['rejection_reason'] : null,
        ]);

        $driver = $document->driver;
        if ($driver !== null) {
            $this->notifications->notifyDriver(
                $driver,
                'document',
                $data['review_status'] === 'approved' ? 'تم اعتماد وثيقتك' : 'تم رفض وثيقتك',
                $data['review_status'] === 'approved'
                    ? "تم اعتماد الوثيقة ({$document->document_type}) بنجاح."
                    : "سبب الرفض: {$data['rejection_reason']}",
                'delivery_document',
                $document->id,
            );

            // If a required document is rejected the driver leaves the field
            // roster immediately — safety-critical, not cosmetic.
            if ($data['review_status'] === 'rejected' && $driver->is_available) {
                $driver->update(['is_available' => false]);
            }
        }

        $this->activityLogger->record($request, 'admin.delivery_document.reviewed', $document, 'تمت مراجعة وثيقة مندوب.', [
            'status' => $data['review_status'],
        ]);

        return response()->json([
            'success' => true,
            'message' => 'تم حفظ قرار المراجعة.',
            'data' => DeliveryDocumentController::payload($document->fresh()),
        ]);
    }

    // ------------------------------------------------------- safety incidents
    public function safetyIncidents(Request $request): JsonResponse
    {
        $query = DeliverySafetyIncident::query()->with('driver.user')->latest();
        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $page = $query->paginate(min(max($request->integer('per_page', 20), 1), 100));

        return response()->json([
            'success' => true,
            'data' => array_map(static fn (DeliverySafetyIncident $incident): array => DeliverySafetyController::payload($incident) + [
                'driver_id' => $incident->delivery_driver_id,
                'driver_name' => $incident->driver?->user?->name,
                'driver_phone' => $incident->driver?->user?->phone,
            ], $page->items()),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
                'open' => DeliverySafetyIncident::query()->whereIn('status', ['open', 'investigating'])->count(),
            ],
        ]);
    }

    public function updateIncident(Request $request, DeliverySafetyIncident $incident): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'string', 'in:investigating,resolved,dismissed'],
        ]);

        $incident->update(['status' => $data['status']]);
        $this->activityLogger->record($request, 'admin.delivery_safety.reviewed', $incident, 'تمت مراجعة بلاغ أمان.', [
            'status' => $data['status'],
        ]);

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث حالة البلاغ.',
            'data' => DeliverySafetyController::payload($incident->fresh()),
        ]);
    }

    // ---------------------------------------------------------- support tickets
    public function supportTickets(Request $request): JsonResponse
    {
        $query = DeliverySupportTicket::query()->with('driver.user')->latest();
        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $page = $query->paginate(min(max($request->integer('per_page', 20), 1), 100));

        return response()->json([
            'success' => true,
            'data' => array_map(static fn (DeliverySupportTicket $ticket): array => DeliverySupportController::payload($ticket, true) + [
                'driver_id' => $ticket->delivery_driver_id,
                'driver_name' => $ticket->driver?->user?->name,
            ], $page->items()),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
                'open' => DeliverySupportTicket::query()->whereIn('status', ['open', 'in_progress'])->count(),
            ],
        ]);
    }

    public function replyTicket(Request $request, DeliverySupportTicket $ticket): JsonResponse
    {
        $data = $request->validate(['message' => ['required', 'string', 'min:1', 'max:4000']]);

        if ($ticket->status === 'closed') {
            return response()->json(['success' => false, 'message' => 'التذكرة مغلقة.'], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $message = $ticket->messages()->create([
            'sender_id' => $request->user()->id,
            'sender_type' => 'admin',
            'message' => $data['message'],
        ]);

        $ticket->update(['status' => 'in_progress', 'assigned_admin_id' => $request->user()->id]);

        if ($ticket->driver !== null) {
            $this->notifications->notifyDriver(
                $ticket->driver,
                'support',
                'رد جديد من الدعم',
                mb_substr($data['message'], 0, 160),
                'delivery_support_ticket',
                $ticket->id,
            );
        }

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال الرد.',
            'data' => ['id' => $message->id, 'created_at' => $message->created_at?->toIso8601String()],
        ], Response::HTTP_CREATED);
    }

    public function updateTicket(Request $request, DeliverySupportTicket $ticket): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'string', 'in:open,in_progress,resolved,closed'],
        ]);

        $ticket->update([
            'status' => $data['status'],
            'resolved_at' => in_array($data['status'], ['resolved', 'closed'], true) ? now() : null,
        ]);

        $this->activityLogger->record($request, 'admin.delivery_support.updated', $ticket, 'تم تحديث تذكرة دعم مندوب.', [
            'status' => $data['status'],
        ]);

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث التذكرة.',
            'data' => DeliverySupportController::payload($ticket->fresh(), true),
        ]);
    }

    // ------------------------------------------------------------------ payouts
    public function payouts(Request $request): JsonResponse
    {
        $query = DeliveryPayout::query()->with('driver.user')->latest();
        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $page = $query->paginate(min(max($request->integer('per_page', 20), 1), 100));

        return response()->json([
            'success' => true,
            'data' => array_map(static fn (DeliveryPayout $payout): array => DeliveryEarningsController::payoutPayload($payout) + [
                'driver_id' => $payout->delivery_driver_id,
                'driver_name' => $payout->driver?->user?->name,
                'driver_phone' => $payout->driver?->user?->phone,
            ], $page->items()),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
                'pending_total' => round((float) DeliveryPayout::query()->where('status', 'pending')->sum('net_amount'), 2),
            ],
        ]);
    }

    public function reviewPayout(Request $request, DeliveryPayout $payout, DeliveryPayoutLedger $ledger): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'string', 'in:processing,paid,rejected'],
            'failure_reason' => ['required_if:status,rejected', 'nullable', 'string', 'max:500'],
        ]);

        $result = DB::transaction(function () use ($request, $payout, $data, $ledger): DeliveryPayout {
            // Match the request path's lock order: driver, payout, earnings.
            $driver = DeliveryDriver::query()->lockForUpdate()->findOrFail($payout->delivery_driver_id);
            $locked = DeliveryPayout::query()->where('delivery_driver_id', $driver->id)->lockForUpdate()->findOrFail($payout->id);

            // Idempotency: a payout can only move forward from pending/processing.
            $allowed = match ($locked->status) {
                'pending' => ['processing', 'paid', 'rejected'],
                'processing' => ['paid', 'rejected'],
                default => [],
            };

            if (!in_array($data['status'], $allowed, true)) {
                throw ValidationException::withMessages([
                    'status' => 'لا يمكن تغيير حالة طلب التحويل من ' . $locked->status . ' إلى ' . $data['status'] . '.',
                ]);
            }

            $snapshot = $ledger->inspect($driver, true);
            if ($snapshot['reconciliation_required']) {
                throw ValidationException::withMessages(['status' => 'توجد سجلات تحويل أو أرباح قديمة تحتاج مراجعة مالية قبل الإجراء.']);
            }

            $locked->update([
                'status' => $data['status'],
                'processed_at' => in_array($data['status'], ['paid', 'rejected'], true) ? now() : $locked->processed_at,
                'failure_reason' => $data['status'] === 'rejected' ? $data['failure_reason'] : null,
            ]);

            if ($data['status'] === 'paid') {
                // An earning becomes paid only when paid allocations cover its
                // entire net value; partial payouts remain explicitly linked.
                foreach ($locked->allocations as $allocation) {
                    $earning = $snapshot['earnings']->firstWhere('id', $allocation->delivery_earning_id);
                    if ($earning === null) {
                        throw new \LogicException('Payout allocation refers to an unknown earning.');
                    }
                    $paidCents = DeliveryPayoutLedger::cents(DB::table('delivery_payout_allocations as allocation')
                        ->join('delivery_payouts as payout', 'payout.id', '=', 'allocation.delivery_payout_id')
                        ->where('allocation.delivery_earning_id', $earning->id)
                        ->where('payout.delivery_driver_id', $driver->id)
                        ->whereIn('payout.status', ['paid', 'completed'])
                        ->sum('allocation.amount'));
                    if ($paidCents === DeliveryPayoutLedger::cents($earning->net_amount)) {
                        $earning->update(['status' => 'paid', 'paid_at' => now()]);
                    }
                }
            }

            $this->activityLogger->record($request, 'admin.delivery_payout.reviewed', $locked, 'تمت مراجعة طلب تحويل أرباح مندوب.', [
                'status' => $locked->status,
                'amount' => (float) $locked->amount,
            ]);

            return $locked->fresh();
        });

        if ($result->driver !== null) {
            $this->notifications->notifyDriver(
                $result->driver,
                'payout',
                match ($result->status) {
                    'paid' => 'تم تحويل أرباحك',
                    'rejected' => 'تم رفض طلب التحويل',
                    default => 'طلب التحويل قيد المعالجة',
                },
                match ($result->status) {
                    'paid' => 'تم تحويل مبلغ ' . number_format((float) $result->net_amount, 2) . ' إلى حسابك.',
                    'rejected' => 'سبب الرفض: ' . ($result->failure_reason ?? 'غير محدد'),
                    default => 'طلبك قيد المعالجة من فريق المالية.',
                },
                'delivery_payout',
                $result->id,
            );
        }

        return response()->json([
            'success' => true,
            'message' => 'تم تحديث طلب التحويل.',
            'data' => DeliveryEarningsController::payoutPayload($result),
        ]);
    }

    // ------------------------------------------------------------------ rewards
    public function rewards(Request $request): JsonResponse
    {
        $query = DeliveryReward::query()->with('driver.user')->latest();
        if ($request->filled('driver_id')) {
            $query->where('delivery_driver_id', $request->integer('driver_id'));
        }

        return response()->json([
            'success' => true,
            'data' => $query->limit(200)->get()->map(static fn (DeliveryReward $reward): array => [
                'id' => $reward->id,
                'driver_id' => $reward->delivery_driver_id,
                'driver_name' => $reward->driver?->user?->name,
                'title' => $reward->title,
                'type' => $reward->reward_type,
                'amount' => (float) $reward->amount,
                'progress' => (float) $reward->progress,
                'target' => (float) $reward->target,
                'status' => $reward->status,
                'awarded_at' => $reward->awarded_at?->toIso8601String(),
            ])->all(),
        ]);
    }

    public function storeReward(Request $request): JsonResponse
    {
        $data = $request->validate([
            'delivery_driver_id' => ['required', 'integer', 'exists:delivery_drivers,id'],
            'reward_type' => ['required', 'string', 'in:bonus,streak,referral,milestone'],
            'title' => ['required', 'string', 'max:180'],
            'amount' => ['required', 'numeric', 'min:0', 'max:100000'],
            'target' => ['nullable', 'numeric', 'min:0'],
            'starts_at' => ['nullable', 'date'],
            'ends_at' => ['nullable', 'date', 'after:starts_at'],
        ]);

        $reward = DeliveryReward::create([
            'delivery_driver_id' => $data['delivery_driver_id'],
            'reward_type' => $data['reward_type'],
            'title' => $data['title'],
            'amount' => $data['amount'],
            'target' => $data['target'] ?? 0,
            'progress' => 0,
            'status' => 'pending',
            'starts_at' => $data['starts_at'] ?? now(),
            'ends_at' => $data['ends_at'] ?? null,
        ]);

        $driver = DeliveryDriver::query()->with('user')->find($data['delivery_driver_id']);
        if ($driver !== null) {
            $this->notifications->notifyDriver($driver, 'reward', 'مكافأة جديدة', $reward->title, 'delivery_reward', $reward->id);
        }

        $this->activityLogger->record($request, 'admin.delivery_reward.created', $reward, 'تم إنشاء مكافأة لمندوب.');

        return response()->json([
            'success' => true,
            'message' => 'تم إنشاء المكافأة.',
            'data' => ['id' => $reward->id],
        ], Response::HTTP_CREATED);
    }
}
