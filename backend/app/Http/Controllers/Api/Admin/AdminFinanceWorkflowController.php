<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Models\RefundRequest;
use App\Models\VendorWallet;
use App\Models\WithdrawalRequest;
use App\Services\FinanceWorkflowService;
use App\Support\FinancialApprovalPolicy;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Financial approval workflow endpoints.
 *
 * All business rules live in FinanceWorkflowService (transactional, maker/checker
 * enforced). This controller only validates input and shapes the response.
 */
class AdminFinanceWorkflowController extends Controller
{
    public function __construct(private readonly FinanceWorkflowService $workflow)
    {
    }

    public function requestRefund(Request $request, Payment $payment): JsonResponse
    {
        $data = $request->validate([
            'amount' => ['required', 'numeric', 'decimal:0,2', 'min:0.01', 'max:9999999999.99'],
            'reason' => ['required', 'string', 'max:500'],
            'idempotency_key' => ['required', 'string', 'max:100'],
        ]);

        $result = $this->workflow->requestRefund($request, $payment, $data);

        return response()->json(['success' => true, 'message' => $result['message'], 'data' => $result['data']], $result['status']);
    }

    public function reviewRefund(Request $request, RefundRequest $refund): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'in:' . implode(',', FinancialApprovalPolicy::decisions())],
            'review_note' => ['required', 'string', 'max:1000'],
        ]);

        $result = $this->workflow->decideRefund($request, $refund, $data);

        return response()->json(['success' => true, 'message' => $result['message'], 'data' => $result['data']], $result['status']);
    }

    public function settleRefund(Request $request, RefundRequest $refund): JsonResponse
    {
        $data = $request->validate([
            'provider_reference' => ['required', 'string', 'max:180'],
        ]);

        $result = $this->workflow->settleRefund($request, $refund, $data);

        return response()->json(['success' => true, 'message' => $result['message'], 'data' => $result['data']], $result['status']);
    }

    public function requestWithdrawal(Request $request, VendorWallet $wallet): JsonResponse
    {
        $data = $request->validate([
            'amount' => ['required', 'numeric', 'decimal:0,2', 'min:0.01', 'max:9999999999.99'],
            'reason' => ['required', 'string', 'max:500'],
            'idempotency_key' => ['required', 'string', 'max:100'],
        ]);

        $result = $this->workflow->requestWithdrawal($request, $wallet, $data);

        return response()->json(['success' => true, 'message' => $result['message'], 'data' => $result['data']], $result['status']);
    }

    public function reviewWithdrawal(Request $request, WithdrawalRequest $withdrawal): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'in:' . implode(',', FinancialApprovalPolicy::decisions())],
            'review_note' => ['required', 'string', 'max:1000'],
        ]);

        $result = $this->workflow->decideWithdrawal($request, $withdrawal, $data);

        return response()->json(['success' => true, 'message' => $result['message'], 'data' => $result['data']], $result['status']);
    }

    public function settleWithdrawal(Request $request, WithdrawalRequest $withdrawal): JsonResponse
    {
        $data = $request->validate([
            'provider_reference' => ['required', 'string', 'max:180'],
        ]);

        $result = $this->workflow->settleWithdrawal($request, $withdrawal, $data);

        return response()->json(['success' => true, 'message' => $result['message'], 'data' => $result['data']], $result['status']);
    }

    /**
     * Pending refund approvals. Visible to whoever may approve refunds so the
     * checker has a real queue instead of guessing ids.
     */
    public function refundQueue(Request $request): JsonResponse
    {
        $result = $this->workflow->refundQueue($request);

        return response()->json([
            'success' => true,
            'data' => $result['data']['items'],
            'meta' => $result['data']['meta'],
            'stats' => $result['stats'],
        ]);
    }

    public function withdrawalQueue(Request $request): JsonResponse
    {
        $result = $this->workflow->withdrawalQueue($request);

        return response()->json([
            'success' => true,
            'data' => $result['data']['items'],
            'meta' => $result['data']['meta'],
            'stats' => $result['stats'],
        ]);
    }

    /**
     * Static description of the workflow, consumed by the Flutter finance screen
     * so it renders exactly the states the backend accepts.
     */
    public function policy(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => [
                'decisions' => FinancialApprovalPolicy::decisions(),
                'pending_statuses' => FinancialApprovalPolicy::pendingStatuses(),
                'settleable_status' => FinancialApprovalPolicy::DECISION_APPROVE,
                'completed_status' => FinancialApprovalPolicy::STATUS_COMPLETED,
                'segregation_of_duties' => true,
                'note' => 'مَن ينشئ الطلب لا يعتمده ولا ينفّذ تسويته. يجوز للمراجع المستقل تنفيذ التسوية بعد الاعتماد. القاعدة مفروضة في الباك إند.',
            ],
        ], Response::HTTP_OK);
    }
}
