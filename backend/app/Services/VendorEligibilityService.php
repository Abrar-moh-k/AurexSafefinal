<?php

declare(strict_types=1);

namespace App\Services;

use App\Models\Category;
use App\Models\Vendor;

class VendorEligibilityService
{
    public function __construct(
        private readonly VendorOnboardingRequirementsService $requirementsService
    ) {
    }

    public function isAccountActive(Vendor $vendor): bool
    {
        return $vendor->status === 'active'
            && ($vendor->user === null || $vendor->user->status === 'active')
            && !in_array($vendor->onboarding_status, ['suspended', 'rejected', 'expired'], true);
    }

    public function canCreateProducts(Vendor $vendor): array
    {
        if (!$this->isAccountActive($vendor)) {
            return [false, 'يجب اعتماد متجر التاجر وأن تكون التراخيص سارية قبل إضافة المنتجات.'];
        }

        $normalizedType = $this->requirementsService->normalizeBusinessType($vendor->business_type);
        $typeSpec = VendorOnboardingRequirementsService::BUSINESS_TYPES[$normalizedType];
        if (!$typeSpec['allows_products'] || $vendor->offers_products === false) {
            return [false, 'نوع الكيان المسجل مخصص لتقديم خدمات السلامة فقط ولا يتيح بيع المنتجات المادية.'];
        }

        return [true, null];
    }

    public function canCreateServices(Vendor $vendor): array
    {
        if (!$this->isAccountActive($vendor)) {
            return [false, 'يجب اعتماد متجر التاجر وأن تكون التراخيص سارية قبل إضافة الخدمات.'];
        }

        return [true, null];
    }

    public function canPublishInCategory(Vendor $vendor, Category $category, string $scopeType = 'product'): array
    {
        [$allowed, $reason] = $scopeType === 'service'
            ? $this->canCreateServices($vendor)
            : $this->canCreateProducts($vendor);

        if (!$allowed) {
            return [false, $reason];
        }

        // If an explicit qualification record exists for this vendor+category+scope and was rejected/expired, block it
        $qualification = $vendor->categoryQualifications()
            ->where('category_id', $category->id)
            ->where('scope_type', $scopeType)
            ->first();

        if ($qualification !== null && in_array($qualification->status, ['rejected', 'expired'], true)) {
            return [false, 'تم رفض أو انتهاء تأهيل المتجر لهذه الفئة المتخصصة: ' . ($qualification->rejection_reason ?: 'يرجى تحديث شهادة التأهيل الفني.')];
        }

        return [true, null];
    }

    public function canSubmitQuotations(Vendor $vendor): array
    {
        if (!$this->isAccountActive($vendor)) {
            return [false, 'لا يمكن تقديم عروض أسعار قبل تفعيل حساب المتجر وسريان وثائق الامتثال.'];
        }

        return [true, null];
    }

    public function canRequestWithdrawal(Vendor $vendor): array
    {
        if ($vendor->status !== 'active') {
            return [false, 'لا يمكن طلب سحب الأرباح قبل اعتماد حساب المتجر.'];
        }

        if ($vendor->onboarding_status === 'expired') {
            return [false, 'تم تقييد طلبات السحب مؤقتًا لوجود وثائق رسمية منتهية الصلاحية تحتاج للتجديد.'];
        }

        $primaryBank = $vendor->primaryBankAccount()->first();

        // Enforce verified bank account for onboarded merchants or whenever a bank account record exists
        if ($vendor->submitted_at !== null || $primaryBank !== null) {
            if ($primaryBank === null) {
                return [false, 'يرجى إضافة بيانات الحساب البنكي (IBAN) وشهادة البنك قبل طلب سحب الأرباح.'];
            }
            if ($primaryBank->verification_status !== 'verified') {
                return [false, 'يجب اعتماد وتوثيق الحساب البنكي من الإدارة قبل طلب سحب الأرباح.'];
            }
        }

        return [true, null];
    }

    public function summary(Vendor $vendor): array
    {
        [$canProducts, $productsReason] = $this->canCreateProducts($vendor);
        [$canServices, $servicesReason] = $this->canCreateServices($vendor);
        [$canQuotes, $quotesReason] = $this->canSubmitQuotations($vendor);
        [$canWithdraw, $withdrawReason] = $this->canRequestWithdrawal($vendor);

        return [
            'is_active' => $this->isAccountActive($vendor),
            'can_create_products' => $canProducts,
            'products_restriction_reason' => $productsReason,
            'can_create_services' => $canServices,
            'services_restriction_reason' => $servicesReason,
            'can_submit_quotations' => $canQuotes,
            'quotations_restriction_reason' => $quotesReason,
            'can_request_withdrawal' => $canWithdraw,
            'withdrawal_restriction_reason' => $withdrawReason,
        ];
    }
}
