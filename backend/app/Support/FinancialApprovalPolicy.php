<?php

declare(strict_types=1);

namespace App\Support;

/**
 * Pure decision logic for the finance approval workflow (maker / checker).
 *
 * AurexSafe separates duties: the administrator who *creates* a refund or a
 * withdrawal request may never *decide* or *settle* it. The independent
 * reviewer may settle an approved request. The rule is enforced here (framework-free, fully unit
 * tested) and applied by FinanceWorkflowService inside a DB transaction, so it
 * cannot be bypassed by calling the API directly.
 */
final class FinancialApprovalPolicy
{
    public const STATUS_PENDING = 'pending_approval';

    /** A legacy state used by withdrawals created before the current workflow. */
    public const STATUS_REQUESTED = 'requested';

    public const DECISION_APPROVE = 'approved_pending_provider';
    public const DECISION_REJECT = 'rejected';
    public const STATUS_COMPLETED = 'completed';

    public const CODE_OK = 'ok';
    public const CODE_STATE = 'invalid_state';
    public const CODE_SEGREGATION = 'segregation_of_duties';
    public const CODE_DECISION = 'invalid_decision';
    public const CODE_REFERENCE = 'missing_provider_reference';
    public const CODE_AMOUNT = 'invalid_amount';

    /** @return array<int, string> */
    public static function decisions(): array
    {
        return [self::DECISION_APPROVE, self::DECISION_REJECT];
    }

    /** @return array<int, string> */
    public static function pendingStatuses(): array
    {
        return [self::STATUS_PENDING, self::STATUS_REQUESTED];
    }

    public static function isPending(string $status): bool
    {
        return in_array($status, self::pendingStatuses(), true);
    }

    public static function isSettleable(string $status): bool
    {
        return $status === self::DECISION_APPROVE;
    }

    /**
     * Decide whether the current administrator may record a decision.
     *
     * @return array{allowed: bool, code: string, message: string}
     */
    public static function evaluateDecision(int $makerId, int $reviewerId, string $currentStatus, string $decision): array
    {
        if (!in_array($decision, self::decisions(), true)) {
            return self::failure(self::CODE_DECISION, 'قرار غير معروف. القيم المسموحة: approve / reject.');
        }

        if (!self::isPending($currentStatus)) {
            return self::failure(self::CODE_STATE, 'لا يمكن اتخاذ قرار على طلب تمت مراجعته مسبقاً أو ملغى.');
        }

        if ($makerId === $reviewerId) {
            return self::failure(
                self::CODE_SEGREGATION,
                'فصل المهام: لا يجوز للمسؤول الذي أنشأ الطلب أن يعتمده أو يرفضه. يلزم مراجع مستقل.',
            );
        }

        return self::success('يمكن تسجيل القرار.');
    }

    /**
     * Decide whether the current administrator may settle (move the money).
     *
     * @return array{allowed: bool, code: string, message: string}
     */
    public static function evaluateSettlement(
        int $makerId,
        int $settlerId,
        string $status,
        string $providerReference,
        float $amount,
    ): array {
        if (!self::isSettleable($status)) {
            return self::failure(self::CODE_STATE, 'لا يمكن تسوية طلب لم يُعتمد بعد، أو تمت تسويته سابقاً.');
        }

        if ($makerId === $settlerId) {
            return self::failure(
                self::CODE_SEGREGATION,
                'فصل المهام: مَن أنشأ الطلب لا يجوز أن ينفّذ التسوية المالية.',
            );
        }

        if (trim($providerReference) === '') {
            return self::failure(self::CODE_REFERENCE, 'رقم مرجع مزود الدفع/التحويل إلزامي قبل التسوية.');
        }

        if ($amount <= 0) {
            return self::failure(self::CODE_AMOUNT, 'المبلغ يجب أن يكون أكبر من صفر.');
        }

        return self::success('يمكن تنفيذ التسوية.');
    }

    /**
     * Validate a new request against the available (spendable) balance.
     *
     * @return array{allowed: bool, code: string, message: string}
     */
    public static function evaluateAmount(float $available, float $amount): array
    {
        if ($amount <= 0) {
            return self::failure(self::CODE_AMOUNT, 'المبلغ يجب أن يكون أكبر من صفر.');
        }

        if ($amount > $available + 0.00001) {
            return self::failure(self::CODE_AMOUNT, 'المبلغ يتجاوز الرصيد المتاح.');
        }

        return self::success('المبلغ صالح.');
    }

    /** @return array{allowed: bool, code: string, message: string} */
    private static function success(string $message): array
    {
        return ['allowed' => true, 'code' => self::CODE_OK, 'message' => $message];
    }

    /** @return array{allowed: bool, code: string, message: string} */
    private static function failure(string $code, string $message): array
    {
        return ['allowed' => false, 'code' => $code, 'message' => $message];
    }
}
