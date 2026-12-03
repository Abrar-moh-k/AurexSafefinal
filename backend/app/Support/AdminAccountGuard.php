<?php

declare(strict_types=1);

namespace App\Support;

/**
 * Pure safety rules for the admin team management console.
 *
 * These rules protect the platform from being locked out of its own governance:
 *  - nobody may change their own roles (prevents privilege escalation),
 *  - the last active Super Admin can never be demoted, suspended or deleted,
 *  - only a Super Admin may grant or revoke the Super Admin role.
 *
 * Enforced in the service layer so hiding buttons in Flutter is never the
 * protection (see AdminTeamService).
 */
final class AdminAccountGuard
{
    public const SUPER_ADMIN = 'super-admin';

    public const CODE_OK = 'ok';
    public const CODE_SELF = 'self_modification';
    public const CODE_LAST_SUPER_ADMIN = 'last_super_admin';
    public const CODE_FORBIDDEN = 'forbidden';
    public const CODE_INVALID_ROLE = 'invalid_role';

    /**
     * @param  array<int, string>  $requestedRoles  role slugs the operator wants the target to have
     * @param  array<int, string>  $currentRoles  role slugs the target currently has
     * @param  array<int, string>  $knownRoles  all role slugs that exist
     * @return array{allowed: bool, code: string, message: string}
     */
    public static function evaluateRoleChange(
        int $actorId,
        int $targetId,
        array $requestedRoles,
        array $currentRoles,
        array $knownRoles,
        bool $actorIsSuperAdmin,
        int $activeSuperAdminCount,
    ): array {
        if ($requestedRoles === []) {
            return self::failure(self::CODE_INVALID_ROLE, 'يجب إسناد دور واحد على الأقل للحساب الإداري.');
        }

        foreach ($requestedRoles as $role) {
            if (!in_array($role, $knownRoles, true)) {
                return self::failure(self::CODE_INVALID_ROLE, "الدور {$role} غير معروف.");
            }
        }

        if ($actorId === $targetId) {
            return self::failure(self::CODE_SELF, 'لا يمكنك تعديل أدوار حسابك بنفسك. اطلب من مسؤول أعلى آخر.');
        }

        $grantsSuper = in_array(self::SUPER_ADMIN, $requestedRoles, true);
        $hasSuper = in_array(self::SUPER_ADMIN, $currentRoles, true);

        if (($grantsSuper || $hasSuper) && !$actorIsSuperAdmin) {
            return self::failure(self::CODE_FORBIDDEN, 'منح أو سحب دور Super Admin متاح لـ Super Admin فقط.');
        }

        if ($hasSuper && !$grantsSuper && $activeSuperAdminCount <= 1) {
            return self::failure(
                self::CODE_LAST_SUPER_ADMIN,
                'لا يمكن سحب دور Super Admin من آخر حساب نشط يملكه — قد تفقد المنصة القدرة على الإدارة.',
            );
        }

        return self::success('تعديل الأدوار مسموح.');
    }

    /**
     * @param  array<int, string>  $targetRoles
     * @return array{allowed: bool, code: string, message: string}
     */
    public static function evaluateStatusChange(
        int $actorId,
        int $targetId,
        array $targetRoles,
        int $activeSuperAdminCount,
        string $targetStatus,
    ): array {
        if ($actorId === $targetId) {
            return self::failure(self::CODE_SELF, 'لا يمكنك تعليق أو تعديل حالة حسابك الحالي.');
        }

        if ($targetStatus !== 'active'
            && in_array(self::SUPER_ADMIN, $targetRoles, true)
            && $activeSuperAdminCount <= 1) {
            return self::failure(self::CODE_LAST_SUPER_ADMIN, 'لا يمكن تعليق آخر حساب Super Admin نشط.');
        }

        return self::success('تغيير الحالة مسموح.');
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
