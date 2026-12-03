<?php

declare(strict_types=1);

namespace App\Services;

use App\Models\Payment;
use App\Models\RefundRequest;
use App\Models\VendorWallet;
use App\Models\WalletTransaction;
use App\Models\WithdrawalRequest;
use App\Support\FinancialApprovalPolicy;
use Illuminate\Database\QueryException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * Finance approval workflow (request -> independent decision -> settlement).
 *
 * Invariants enforced here (not in the UI):
 *  - idempotent creation (a retried request returns the original record),
 *  - maker != checker and maker != settler,
 *  - a decision can be recorded only once,
 *  - local ledger changes are recorded once in a transaction with row locks,
 *  - every state change is written to the audit log.
 * The provider reference is supplied by an administrator; this service does
 * not initiate or independently verify a bank transfer or refund.
 */
class FinanceWorkflowService
{
    public function __construct(private readonly ActivityLogger $logger)
    {
    }

    /**
     * @return array{status: int, message: string, data: array<string, mixed>}
     */
    public function requestRefund(Request $request, Payment $payment, array $payload): array
    {
        $existing = RefundRequest::query()->where('idempotency_key', $payload['idempotency_key'])->first();
        if ($existing !== null) return $this->replayRefund($existing, $request, $payment, $payload);

        try {
            // The callback has database effects only; retry it as a whole on
            // a database-confirmed concurrency rollback (including MariaDB 1020).
            return \App\Support\InventoryTransaction::run(function () use ($request, $payment, $payload): array {
                $locked = Payment::query()->whereKey($payment->getKey())->lockForUpdate()->firstOrFail();
                $existing = RefundRequest::query()->where('idempotency_key', $payload['idempotency_key'])->lockForUpdate()->first();
                if ($existing !== null) return $this->replayRefund($existing, $request, $locked, $payload);
                abort_unless($locked->status === 'paid', 422, 'لا يمكن طلب استرداد لدفعة غير ناجحة.');

                $committed = (float) RefundRequest::query()
                    ->where('payment_id', $locked->getKey())
                    ->whereIn('status', [
                        FinancialApprovalPolicy::STATUS_PENDING,
                        FinancialApprovalPolicy::DECISION_APPROVE,
                        FinancialApprovalPolicy::STATUS_COMPLETED,
                    ])
                    ->orderBy('id')->lockForUpdate()->get(['amount'])->sum('amount');

                $policy = FinancialApprovalPolicy::evaluateAmount((float) $locked->amount - $committed, (float) $payload['amount']);
                abort_unless($policy['allowed'], 422, $policy['message']);

                $refund = RefundRequest::query()->create([
                    'payment_id' => $locked->getKey(),
                    'requested_by' => (int) $request->user()->id,
                    'idempotency_key' => $payload['idempotency_key'],
                    'amount' => $payload['amount'],
                    'reason' => $payload['reason'],
                    'status' => FinancialApprovalPolicy::STATUS_PENDING,
                ]);

                $this->logger->record($request, 'refund_requested', $refund, 'تم إنشاء طلب استرداد بانتظار موافقة مستقلة', [
                    'payment_id' => $locked->getKey(),
                    'amount' => $refund->amount,
                    'refundable_remaining' => round((float) $locked->amount - $committed - (float) $payload['amount'], 2),
                ]);

                return ['status' => 201, 'message' => 'تم إنشاء طلب الاسترداد بانتظار موافقة مستقلة.', 'data' => $this->refundPayload($refund)];
            });
        } catch (QueryException $exception) {
            if ($this->isUniqueViolation($exception)) {
                $existing = RefundRequest::query()->where('idempotency_key', $payload['idempotency_key'])->first();
                if ($existing !== null) {
                    return $this->replayRefund($existing, $request, $payment, $payload);
                }
            }

            throw $exception;
        }
    }

    private function replayRefund(RefundRequest $existing, Request $request, Payment $payment, array $payload): array
    {
        abort_unless((int) $existing->payment_id === (int) $payment->id
            && (int) $existing->requested_by === (int) $request->user()->id
            && round((float) $existing->amount, 2) === round((float) $payload['amount'], 2)
            && (string) $existing->reason === (string) $payload['reason'],
            409, 'مفتاح الاسترداد مستخدم لطلب مختلف.');
        return ['status' => 200, 'message' => 'تمت إعادة نتيجة الطلب السابق.', 'data' => $this->refundPayload($existing)];
    }

    /**
     * @return array{status: int, message: string, data: array<string, mixed>}
     */
    public function decideRefund(Request $request, RefundRequest $refund, array $payload): array
    {
        return DB::transaction(function () use ($request, $refund, $payload): array {
            $locked = RefundRequest::query()->whereKey($refund->getKey())->lockForUpdate()->firstOrFail();
            $policy = FinancialApprovalPolicy::evaluateDecision(
                (int) $locked->requested_by,
                (int) $request->user()->id,
                (string) $locked->status,
                (string) $payload['status'],
            );
            abort_unless($policy['allowed'], $policy['code'] === FinancialApprovalPolicy::CODE_SEGREGATION ? 403 : 422, $policy['message']);

            $before = (string) $locked->status;
            $locked->update([
                'status' => $payload['status'],
                'review_note' => $payload['review_note'],
                'reviewed_by' => (int) $request->user()->id,
                'reviewed_at' => now(),
            ]);

            $this->logger->record($request, 'refund_reviewed', $locked, 'تمت مراجعة طلب الاسترداد', [
                'from' => $before,
                'to' => $payload['status'],
                'review_note' => $payload['review_note'],
                'maker_id' => (int) $locked->requested_by,
                'checker_id' => (int) $request->user()->id,
            ]);

            return ['status' => 200, 'message' => 'تم تسجيل قرار الاسترداد.', 'data' => $this->refundPayload($locked->fresh() ?? $locked)];
        });
    }

    /**
     * Records an approved refund settlement reference locally once.
     * No external refund is initiated or verified by this method.
     *
     * @return array{status: int, message: string, data: array<string, mixed>}
     */
    public function settleRefund(Request $request, RefundRequest $refund, array $payload): array
    {
        return DB::transaction(function () use ($request, $refund, $payload): array {
            // Match refund creation's payment -> refund lock order. A route
            // model may be stale, so verify its payment after locking both rows.
            $payment = Payment::query()->whereKey($refund->payment_id)->lockForUpdate()->first();
            abort_if($payment === null, 422, 'الدفعة المرتبطة بالطلب غير موجودة.');
            $locked = RefundRequest::query()->whereKey($refund->getKey())->lockForUpdate()->firstOrFail();
            abort_unless((int) $locked->payment_id === (int) $payment->id, 409, 'تغير مرجع الدفعة ويتطلب مراجعة.');
            $policy = FinancialApprovalPolicy::evaluateSettlement(
                (int) $locked->requested_by,
                (int) $request->user()->id,
                (string) $locked->status,
                (string) $payload['provider_reference'],
                (float) $locked->amount,
            );
            abort_unless($policy['allowed'], $policy['code'] === FinancialApprovalPolicy::CODE_SEGREGATION ? 403 : 422, $policy['message']);

            $locked->update([
                'status' => FinancialApprovalPolicy::STATUS_COMPLETED,
                'provider_reference' => $payload['provider_reference'],
                'settled_by' => (int) $request->user()->id,
                'settled_at' => now(),
            ]);

            $refundedTotal = (float) RefundRequest::query()
                ->where('payment_id', $payment->getKey())
                ->where('status', FinancialApprovalPolicy::STATUS_COMPLETED)
                ->orderBy('id')->lockForUpdate()->get(['amount'])->sum('amount');

            if ($refundedTotal + 0.00001 >= (float) $payment->amount) {
                $payment->update(['status' => 'refunded']);
            }

            $this->logger->record($request, 'refund_settled', $locked, 'تم تسجيل تسوية الاسترداد بالمرجع المقدم دون تحقق آلي من المزود', [
                'payment_id' => $payment->getKey(),
                'amount' => (float) $locked->amount,
                'provider_reference' => $payload['provider_reference'],
                'payment_status' => $payment->fresh()?->status,
            ]);

            return ['status' => 200, 'message' => 'تم تسجيل تسوية الاسترداد بالمرجع المقدم؛ لم يتحقق النظام من المزود آلياً.', 'data' => $this->refundPayload($locked->fresh() ?? $locked)];
        });
    }

    /**
     * @return array{status: int, message: string, data: array<string, mixed>}
     */
    public function requestWithdrawal(Request $request, VendorWallet $wallet, array $payload, string $initialStatus = FinancialApprovalPolicy::STATUS_PENDING): array
    {
        if (!in_array($initialStatus, FinancialApprovalPolicy::pendingStatuses(), true)) {
            throw new \InvalidArgumentException('Invalid initial withdrawal status.');
        }
        $existing = WithdrawalRequest::query()->where('idempotency_key', $payload['idempotency_key'])->first();
        if ($existing !== null) return $this->replayWithdrawal($existing, $request, $wallet, $payload);

        try {
            return \App\Support\InventoryTransaction::run(function () use ($request, $wallet, $payload, $initialStatus): array {
                // Match settlement's wallet -> withdrawal order, and recheck
                // the key after waiting for the wallet lock. A retry must not
                // reserve funds a second time or report a different request.
                $locked = VendorWallet::query()->whereKey($wallet->getKey())->lockForUpdate()->firstOrFail();
                $existing = WithdrawalRequest::query()->where('idempotency_key', $payload['idempotency_key'])->lockForUpdate()->first();
                if ($existing !== null) return $this->replayWithdrawal($existing, $request, $locked, $payload);
                abort_unless($locked->status === 'active', 422, 'المحفظة غير نشطة.');

                $pending = (float) WithdrawalRequest::query()
                    ->where('wallet_id', $locked->getKey())
                    ->whereIn('status', [
                        FinancialApprovalPolicy::STATUS_PENDING,
                        FinancialApprovalPolicy::STATUS_REQUESTED,
                        FinancialApprovalPolicy::DECISION_APPROVE,
                    ])
                    ->orderBy('id')->lockForUpdate()->get(['amount'])->sum('amount');

                $available = (float) $locked->balance - $pending;
                $policy = FinancialApprovalPolicy::evaluateAmount($available, (float) $payload['amount']);
                abort_unless($policy['allowed'], 422, $policy['message']);

                $withdrawal = WithdrawalRequest::query()->create([
                    'wallet_id' => $locked->getKey(),
                    'vendor_id' => $locked->vendor_id,
                    'requested_by' => (int) $request->user()->id,
                    'idempotency_key' => $payload['idempotency_key'],
                    'amount' => $payload['amount'],
                    'reason' => $payload['reason'],
                    'status' => $initialStatus,
                ]);

                $this->logger->record($request, 'withdrawal_requested', $withdrawal, 'تم إنشاء طلب سحب بانتظار الموافقة', [
                    'wallet_id' => $locked->getKey(),
                    'amount' => $withdrawal->amount,
                    'reserved_after' => round($pending + (float) $payload['amount'], 2),
                ]);

                return ['status' => 201, 'message' => 'تم إنشاء طلب السحب بانتظار موافقة مستقلة.', 'data' => $this->withdrawalPayload($withdrawal)];
            });
        } catch (QueryException $exception) {
            if ($this->isUniqueViolation($exception)) {
                $existing = WithdrawalRequest::query()->where('idempotency_key', $payload['idempotency_key'])->first();
                if ($existing !== null) return $this->replayWithdrawal($existing, $request, $wallet, $payload);
            }

            throw $exception;
        }
    }

    private function replayWithdrawal(WithdrawalRequest $existing, Request $request, VendorWallet $wallet, array $payload): array
    {
        abort_unless((int) $existing->wallet_id === (int) $wallet->id
            && (int) $existing->vendor_id === (int) $wallet->vendor_id
            && (int) $existing->requested_by === (int) $request->user()->id
            && round((float) $existing->amount, 2) === round((float) $payload['amount'], 2)
            && (string) $existing->reason === (string) $payload['reason'],
            409, 'مفتاح السحب مستخدم لطلب مختلف.');
        return ['status' => 200, 'message' => 'تمت إعادة نتيجة الطلب السابق.', 'data' => $this->withdrawalPayload($existing)];
    }

    /**
     * @return array{status: int, message: string, data: array<string, mixed>}
     */
    public function decideWithdrawal(Request $request, WithdrawalRequest $withdrawal, array $payload): array
    {
        return DB::transaction(function () use ($request, $withdrawal, $payload): array {
            $locked = WithdrawalRequest::query()->whereKey($withdrawal->getKey())->lockForUpdate()->firstOrFail();
            $policy = FinancialApprovalPolicy::evaluateDecision(
                (int) $locked->requested_by,
                (int) $request->user()->id,
                (string) $locked->status,
                (string) $payload['status'],
            );
            abort_unless($policy['allowed'], $policy['code'] === FinancialApprovalPolicy::CODE_SEGREGATION ? 403 : 422, $policy['message']);

            $before = (string) $locked->status;
            $locked->update([
                'status' => $payload['status'],
                'review_note' => $payload['review_note'],
                'reviewed_by' => (int) $request->user()->id,
                'reviewed_at' => now(),
            ]);

            $this->logger->record($request, 'withdrawal_reviewed', $locked, 'تمت مراجعة طلب السحب', [
                'from' => $before,
                'to' => $payload['status'],
                'maker_id' => (int) $locked->requested_by,
                'checker_id' => (int) $request->user()->id,
            ]);

            return ['status' => 200, 'message' => 'تم تسجيل قرار السحب.', 'data' => $this->withdrawalPayload($locked->fresh() ?? $locked)];
        });
    }

    /**
     * Records an approved withdrawal once in the local wallet ledger.
     * The supplied provider reference is not independently verified and this
     * method does not initiate an external transfer.
     *
     * @return array{status: int, message: string, data: array<string, mixed>}
     */
    public function settleWithdrawal(Request $request, WithdrawalRequest $withdrawal, array $payload): array
    {
        return \App\Support\InventoryTransaction::run(function () use ($request, $withdrawal, $payload): array {
            // Same lock order as creation: wallet first, then withdrawal. The
            // route model may be stale, so compare the locked reference again.
            $wallet = VendorWallet::query()->whereKey($withdrawal->wallet_id)->lockForUpdate()->first();
            abort_if($wallet === null, 422, 'المحفظة المرتبطة بالطلب غير موجودة.');
            $locked = WithdrawalRequest::query()->whereKey($withdrawal->getKey())->lockForUpdate()->firstOrFail();
            abort_unless((int) $locked->wallet_id === (int) $wallet->id, 409, 'تغير مرجع المحفظة ويتطلب مراجعة.');
            $policy = FinancialApprovalPolicy::evaluateSettlement(
                (int) $locked->requested_by,
                (int) $request->user()->id,
                (string) $locked->status,
                (string) $payload['provider_reference'],
                (float) $locked->amount,
            );
            abort_unless($policy['allowed'], $policy['code'] === FinancialApprovalPolicy::CODE_SEGREGATION ? 403 : 422, $policy['message']);

            $amount = (float) $locked->amount;
            $balanceBefore = (float) $wallet->balance;
            abort_if($balanceBefore + 0.00001 < $amount, 422, 'رصيد المحفظة لا يكفي لتنفيذ السحب.');

            $balanceAfter = round($balanceBefore - $amount, 2);
            $wallet->update([
                'balance' => $balanceAfter,
                'total_withdrawn' => round((float) $wallet->total_withdrawn + $amount, 2),
            ]);

            WalletTransaction::query()->create([
                'wallet_id' => $wallet->getKey(),
                'vendor_id' => $wallet->vendor_id,
                'type' => 'withdrawal',
                'amount' => -1 * $amount,
                'balance_after' => $balanceAfter,
                'reference_type' => $locked->getMorphClass(),
                'reference_id' => $locked->getKey(),
                'status' => 'completed',
                'description' => 'تسجيل تسوية طلب سحب معتمد رقم ' . $locked->getKey(),
                'metadata' => ['provider_reference' => $payload['provider_reference'], 'settled_by' => (int) $request->user()->id],
            ]);

            $locked->update([
                'status' => FinancialApprovalPolicy::STATUS_COMPLETED,
                'provider_reference' => $payload['provider_reference'],
                'settled_by' => (int) $request->user()->id,
                'settled_at' => now(),
            ]);

            DB::table('vendor_notifications')->insert([
                'vendor_id' => $wallet->vendor_id,
                'title' => 'تسجيل تسوية طلب السحب',
                'body' => 'سجلت الإدارة تسوية مبلغ ' . number_format($amount, 2) . ' بالمرجع ' . $payload['provider_reference'] . '؛ لم يتحقق النظام آلياً من التحويل البنكي.',
                'type' => 'wallet',
                'created_at' => now(),
                'updated_at' => now(),
            ]);

            $this->logger->record($request, 'withdrawal_settled', $locked, 'تم تسجيل تسوية السحب وخصم الرصيد دون تحقق آلي من المزود', [
                'wallet_id' => $wallet->getKey(),
                'amount' => $amount,
                'balance_before' => $balanceBefore,
                'balance_after' => $balanceAfter,
                'provider_reference' => $payload['provider_reference'],
            ]);

            return ['status' => 200, 'message' => 'تم تسجيل تسوية السحب بالمرجع المقدم؛ لم يتحقق النظام من التحويل آلياً.', 'data' => $this->withdrawalPayload($locked->fresh() ?? $locked)];
        });
    }

    /**
     * @return array{data: array<string, mixed>, stats: array<string, int|float>}
     */
    public function refundQueue(Request $request): array
    {
        $query = RefundRequest::query()
            ->with(['payment:id,order_id,customer_id,amount,currency,status', 'requester:id,name', 'reviewer:id,name'])
            ->when($request->filled('status'), fn ($builder) => $builder->where('status', $request->string('status')->toString()))
            ->when($request->filled('search'), function ($builder) use ($request): void {
                $search = trim($request->string('search')->toString());
                $builder->where(function ($inner) use ($search): void {
                    $inner->where('id', is_numeric($search) ? (int) $search : -1)
                        ->orWhere('reason', 'like', '%' . $search . '%');
                });
            })
            ->latest();

        $perPage = min(max($request->integer('per_page', 20), 1), 100);
        $page = $query->paginate($perPage)->withQueryString();

        return [
            'data' => [
                'items' => collect($page->items())->map(fn (RefundRequest $refund): array => $this->refundPayload($refund))->values()->all(),
                'meta' => [
                    'current_page' => $page->currentPage(),
                    'last_page' => $page->lastPage(),
                    'per_page' => $page->perPage(),
                    'total' => $page->total(),
                ],
            ],
            'stats' => [
                'pending' => RefundRequest::query()->where('status', FinancialApprovalPolicy::STATUS_PENDING)->count(),
                'approved_awaiting_settlement' => RefundRequest::query()->where('status', FinancialApprovalPolicy::DECISION_APPROVE)->count(),
                'completed' => RefundRequest::query()->where('status', FinancialApprovalPolicy::STATUS_COMPLETED)->count(),
                'rejected' => RefundRequest::query()->where('status', FinancialApprovalPolicy::DECISION_REJECT)->count(),
                'pending_amount' => (float) RefundRequest::query()->where('status', FinancialApprovalPolicy::STATUS_PENDING)->sum('amount'),
            ],
        ];
    }

    /**
     * @return array{data: array<string, mixed>, stats: array<string, int|float>}
     */
    public function withdrawalQueue(Request $request): array
    {
        $query = WithdrawalRequest::query()
            ->with(['wallet:id,balance,currency,status', 'vendor:id,store_name', 'requester:id,name', 'reviewer:id,name'])
            ->when($request->filled('status'), fn ($builder) => $builder->where('status', $request->string('status')->toString()))
            ->latest();

        $perPage = min(max($request->integer('per_page', 20), 1), 100);
        $page = $query->paginate($perPage)->withQueryString();

        return [
            'data' => [
                'items' => collect($page->items())->map(fn (WithdrawalRequest $withdrawal): array => $this->withdrawalPayload($withdrawal))->values()->all(),
                'meta' => [
                    'current_page' => $page->currentPage(),
                    'last_page' => $page->lastPage(),
                    'per_page' => $page->perPage(),
                    'total' => $page->total(),
                ],
            ],
            'stats' => [
                'pending' => WithdrawalRequest::query()->whereIn('status', FinancialApprovalPolicy::pendingStatuses())->count(),
                'approved_awaiting_settlement' => WithdrawalRequest::query()->where('status', FinancialApprovalPolicy::DECISION_APPROVE)->count(),
                'completed' => WithdrawalRequest::query()->where('status', FinancialApprovalPolicy::STATUS_COMPLETED)->count(),
                'rejected' => WithdrawalRequest::query()->where('status', FinancialApprovalPolicy::DECISION_REJECT)->count(),
                'pending_amount' => (float) WithdrawalRequest::query()->whereIn('status', FinancialApprovalPolicy::pendingStatuses())->sum('amount'),
            ],
        ];
    }

    /** @return array<string, mixed> */
    private function refundPayload(RefundRequest $refund): array
    {
        return [
            'id' => $refund->id,
            'payment_id' => $refund->payment_id,
            'amount' => (float) $refund->amount,
            'reason' => $refund->reason,
            'status' => $refund->status,
            'idempotency_key' => $refund->idempotency_key,
            'provider_reference' => $refund->provider_reference,
            'review_note' => $refund->review_note,
            'requested_by' => $refund->requested_by,
            'requester_name' => $refund->relationLoaded('requester') ? $refund->requester?->name : null,
            'reviewed_by' => $refund->reviewed_by,
            'reviewer_name' => $refund->relationLoaded('reviewer') ? $refund->reviewer?->name : null,
            'reviewed_at' => $refund->reviewed_at?->toIso8601String(),
            'settled_by' => $refund->getAttribute('settled_by'),
            'settled_at' => $refund->getAttribute('settled_at'),
            'created_at' => $refund->created_at?->toIso8601String(),
        ];
    }

    /** @return array<string, mixed> */
    private function withdrawalPayload(WithdrawalRequest $withdrawal): array
    {
        return [
            'id' => $withdrawal->id,
            'wallet_id' => $withdrawal->wallet_id,
            'vendor_id' => $withdrawal->vendor_id,
            'vendor_name' => $withdrawal->relationLoaded('vendor') ? $withdrawal->vendor?->store_name : null,
            'amount' => (float) $withdrawal->amount,
            'reason' => $withdrawal->reason,
            'status' => $withdrawal->status,
            'provider_reference' => $withdrawal->provider_reference,
            'review_note' => $withdrawal->review_note,
            'requested_by' => $withdrawal->requested_by,
            'requester_name' => $withdrawal->relationLoaded('requester') ? $withdrawal->requester?->name : null,
            'reviewed_by' => $withdrawal->reviewed_by,
            'reviewer_name' => $withdrawal->relationLoaded('reviewer') ? $withdrawal->reviewer?->name : null,
            'reviewed_at' => $withdrawal->reviewed_at?->toIso8601String(),
            'settled_by' => $withdrawal->getAttribute('settled_by'),
            'settled_at' => $withdrawal->getAttribute('settled_at'),
            'created_at' => $withdrawal->created_at?->toIso8601String(),
        ];
    }

    private function isUniqueViolation(QueryException $exception): bool
    {
        return in_array((string) $exception->getCode(), ['23000', '23505'], true)
            || str_contains(strtolower($exception->getMessage()), 'unique');
    }
}
