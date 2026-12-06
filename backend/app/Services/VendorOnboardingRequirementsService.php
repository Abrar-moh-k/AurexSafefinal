<?php

declare(strict_types=1);

namespace App\Services;

use App\Models\Vendor;
use App\Models\VendorDocument;

class VendorOnboardingRequirementsService
{
    public const BUSINESS_TYPES = [
        'company' => [
            'code' => 'company',
            'label_ar' => 'شركة تجارية (ذ.م.م / مساهمة)',
            'description_ar' => 'شركات توريد وتوزيع أنظمة ومعدات الأمن والسلامة والوقاية.',
            'allows_products' => true,
            'allows_services' => true,
            'requires_cr' => true,
            'requires_tax' => true,
            'requires_municipality' => false,
            'requires_practitioner_license' => false,
        ],
        'establishment' => [
            'code' => 'establishment',
            'label_ar' => 'مؤسسة تجارية',
            'description_ar' => 'مؤسسات بيع وتجهيز مستلزمات السلامة المهنية والمنزلية.',
            'allows_products' => true,
            'allows_services' => true,
            'requires_cr' => true,
            'requires_tax' => false,
            'requires_municipality' => true,
            'requires_practitioner_license' => false,
        ],
        'authorized_distributor' => [
            'code' => 'authorized_distributor',
            'label_ar' => 'موزع / وكيل معتمد لأنظمة السلامة',
            'description_ar' => 'وكلاء العلامات العالمية لأنظمة الإطفاء والإنذار المبكر والمراقبة.',
            'allows_products' => true,
            'allows_services' => true,
            'requires_cr' => true,
            'requires_tax' => true,
            'requires_municipality' => false,
            'requires_practitioner_license' => false,
        ],
        'service_company' => [
            'code' => 'service_company',
            'label_ar' => 'شركة تركيب وصيانة وفحص أنظمة سلامة',
            'description_ar' => 'مقاولو الدفاع المدني وشركات العقود السنوية للتركيب والصيانة والفحص.',
            'allows_products' => true,
            'allows_services' => true,
            'requires_cr' => true,
            'requires_tax' => true,
            'requires_municipality' => false,
            'requires_practitioner_license' => false,
        ],
        'engineering_office' => [
            'code' => 'engineering_office',
            'label_ar' => 'مكتب استشارات وهندسة سلامة',
            'description_ar' => 'مكاتب التصميم الهندسي ومخططات السلامة واعتماد الكود.',
            'allows_products' => false,
            'allows_services' => true,
            'requires_cr' => true,
            'requires_tax' => false,
            'requires_municipality' => false,
            'requires_practitioner_license' => false,
        ],
        'individual_technician' => [
            'code' => 'individual_technician',
            'label_ar' => 'فني سلامة معتمد / ممارس مستقل',
            'description_ar' => 'فنيون معتمدون لخدمات الفحص الميداني والصيانة والتركيب فقط.',
            'allows_products' => false,
            'allows_services' => true,
            'requires_cr' => false,
            'requires_tax' => false,
            'requires_municipality' => false,
            'requires_practitioner_license' => true,
        ],
    ];

    public const DOCUMENT_CATALOG = [
        'commercial_registration' => [
            'type' => 'commercial_registration',
            'title_ar' => 'السجل التجاري ساري المفعول',
            'requires_expiry' => true,
            'requires_number' => true,
        ],
        'tax_certificate' => [
            'type' => 'tax_certificate',
            'title_ar' => 'شهادة التسجيل الضريبي / ضريبة القيمة المضافة',
            'requires_expiry' => false,
            'requires_number' => true,
        ],
        'representative_id' => [
            'type' => 'representative_id',
            'title_ar' => 'الهوية الوطنية / الإقامة للمفوض أو المالك',
            'requires_expiry' => true,
            'requires_number' => true,
        ],
        'national_address_proof' => [
            'type' => 'national_address_proof',
            'title_ar' => 'إثبات العنوان الوطني / عقد مقر المنشأة',
            'requires_expiry' => false,
            'requires_number' => false,
        ],
        'municipality_license' => [
            'type' => 'municipality_license',
            'title_ar' => 'رخصة البلدية / مزاولة النشاط التجاري',
            'requires_expiry' => true,
            'requires_number' => true,
        ],
        'authorized_agency_certificate' => [
            'type' => 'authorized_agency_certificate',
            'title_ar' => 'شهادة الوكالة أو التوزيع المعتمد من المصنّع',
            'requires_expiry' => true,
            'requires_number' => false,
        ],
        'quality_iso_certificate' => [
            'type' => 'quality_iso_certificate',
            'title_ar' => 'شهادة الجودة والمطابقة (ISO / SASO / UL / CE)',
            'requires_expiry' => true,
            'requires_number' => false,
        ],
        'civil_defense_license' => [
            'type' => 'civil_defense_license',
            'title_ar' => 'ترخيص الدفاع المدني / مزاولة نشاط السلامة',
            'requires_expiry' => true,
            'requires_number' => true,
        ],
        'technician_accreditation' => [
            'type' => 'technician_accreditation',
            'title_ar' => 'شهادة اعتماد الفنيين المهنية في أنظمة السلامة',
            'requires_expiry' => true,
            'requires_number' => false,
        ],
        'engineering_council_license' => [
            'type' => 'engineering_council_license',
            'title_ar' => 'ترخيص الهيئة الهندسية للاستشارات الهندسية',
            'requires_expiry' => true,
            'requires_number' => true,
        ],
        'practitioner_license' => [
            'type' => 'practitioner_license',
            'title_ar' => 'وثيقة العمل الحر / ترخيص الممارس المهني',
            'requires_expiry' => true,
            'requires_number' => true,
        ],
        'safety_training_certificate' => [
            'type' => 'safety_training_certificate',
            'title_ar' => 'شهادة التدريب والسلامة المهنية المعتمدة',
            'requires_expiry' => false,
            'requires_number' => false,
        ],
        'authorization_letter' => [
            'type' => 'authorization_letter',
            'title_ar' => 'خطاب تفويض رسمي مصدق للمفوض بالتوقيع',
            'requires_expiry' => true,
            'requires_number' => false,
        ],
        'bank_certificate' => [
            'type' => 'bank_certificate',
            'title_ar' => 'شهادة الحساب البنكي (IBAN) المختومة',
            'requires_expiry' => false,
            'requires_number' => false,
        ],
    ];

    public function normalizeBusinessType(?string $raw): string
    {
        $clean = strtolower(trim((string) $raw));
        if (isset(self::BUSINESS_TYPES[$clean])) {
            return $clean;
        }
        return match ($clean) {
            'security_devices', 'security', 'networking', 'safety_equipment' => 'establishment',
            'maintenance', 'services' => 'service_company',
            default => 'company',
        };
    }

    public function requirementsFor(
        ?string $businessType,
        bool $offersProducts = true,
        bool $offersServices = false,
        bool $isOwner = true
    ): array {
        $normalizedType = $this->normalizeBusinessType($businessType);
        $profile = self::BUSINESS_TYPES[$normalizedType];

        if (!$profile['allows_products']) {
            $offersProducts = false;
            $offersServices = true;
        }

        $docTypes = match ($normalizedType) {
            'company' => ['commercial_registration', 'tax_certificate', 'representative_id', 'national_address_proof'],
            'establishment' => ['commercial_registration', 'representative_id', 'municipality_license'],
            'authorized_distributor' => [
                'commercial_registration',
                'tax_certificate',
                'representative_id',
                'authorized_agency_certificate',
                'quality_iso_certificate',
            ],
            'service_company' => [
                'commercial_registration',
                'tax_certificate',
                'representative_id',
                'civil_defense_license',
                'technician_accreditation',
            ],
            'engineering_office' => [
                'commercial_registration',
                'engineering_council_license',
                'representative_id',
                'civil_defense_license',
            ],
            'individual_technician' => [
                'practitioner_license',
                'representative_id',
                'technician_accreditation',
                'safety_training_certificate',
            ],
        };

        if ($offersServices && !in_array('civil_defense_license', $docTypes, true) && $normalizedType !== 'individual_technician') {
            $docTypes[] = 'civil_defense_license';
        }

        if (!$isOwner && !in_array('authorization_letter', $docTypes, true)) {
            $docTypes[] = 'authorization_letter';
        }

        $mandatoryDocuments = array_values(array_map(
            fn (string $key): array => self::DOCUMENT_CATALOG[$key] + ['mandatory_stage' => 'before_approval'],
            $docTypes
        ));

        $payoutDocuments = [
            self::DOCUMENT_CATALOG['bank_certificate'] + ['mandatory_stage' => 'before_payouts'],
        ];

        return [
            'business_type' => $profile,
            'all_business_types' => array_values(self::BUSINESS_TYPES),
            'effective_scopes' => [
                'offers_products' => $offersProducts,
                'offers_services' => $offersServices,
            ],
            'tiers' => [
                'mandatory_registration' => [
                    'owner_name',
                    'email',
                    'phone',
                    'password',
                    'terms_accepted',
                ],
                'mandatory_before_approval' => array_values(array_filter([
                    'email_verified',
                    'phone_verified',
                    'business_type',
                    'legal_business_name',
                    'trade_name_ar',
                    $profile['requires_cr'] ? 'commercial_registration_number' : null,
                    $profile['requires_cr'] ? 'commercial_registration_expiry_date' : null,
                    $profile['requires_tax'] ? 'tax_number' : null,
                    $profile['requires_municipality'] ? 'municipality_license_number' : null,
                    $profile['requires_practitioner_license'] ? 'practitioner_license_number' : null,
                    'city',
                    'street_address',
                    'representative',
                    'mandatory_documents',
                    'store_name',
                    'store_description',
                    'covered_cities',
                    'support_phone',
                ])),
                'mandatory_before_selling' => array_values(array_filter([
                    $offersProducts ? 'warehouse_address' : null,
                    $offersProducts ? 'return_policy_ar' : null,
                    $offersProducts ? 'warranty_policy_ar' : null,
                    $offersServices ? 'service_sla_hours' : null,
                    $offersServices ? 'installation_terms_ar' : null,
                ])),
                'mandatory_before_payouts' => [
                    'primary_bank_account',
                    'bank_certificate',
                    'bank_account_verified',
                ],
                'optional_enhancements' => [
                    'trade_name_en',
                    'logo_url',
                    'banner_url',
                    'website_url',
                    'whatsapp_phone',
                    'postal_code',
                    'national_address',
                    'working_hours',
                ],
            ],
            'required_documents' => $mandatoryDocuments,
            'payout_documents' => $payoutDocuments,
            'category_qualification_rules' => $this->categoryQualificationMatrix(),
        ];
    }

    public function evaluateVendor(Vendor $vendor): array
    {
        $vendor->loadMissing(['user', 'representative', 'documents', 'primaryBankAccount', 'categoryQualifications.category']);
        $isOwner = $vendor->representative === null ? true : (bool) $vendor->representative->is_owner;
        $spec = $this->requirementsFor(
            $vendor->business_type,
            (bool) ($vendor->offers_products ?? true),
            (bool) ($vendor->offers_services ?? false),
            $isOwner
        );
        $profile = $spec['business_type'];
        $offersProducts = (bool) $spec['effective_scopes']['offers_products'];
        $offersServices = (bool) $spec['effective_scopes']['offers_services'];

        $step1Done = $vendor->user !== null && $vendor->terms_accepted_at !== null;
        $emailVerified = $vendor->email_verified_at !== null || $vendor->status === 'active';
        $phoneVerified = $vendor->phone_verified_at !== null || $vendor->status === 'active';
        $step2Done = $emailVerified && $phoneVerified;

        $step3Done = trim((string) $vendor->business_type) !== '' && ($offersProducts || $offersServices);

        $step4Missing = [];
        if (trim((string) ($vendor->legal_business_name ?: $vendor->store_name)) === '') {
            $step4Missing[] = 'الاسم القانوني للمنشأة';
        }
        if ($profile['requires_cr']) {
            if (trim((string) $vendor->commercial_registration_number) === '') {
                $step4Missing[] = 'رقم السجل التجاري';
            }
            if ($vendor->commercial_registration_expiry_date === null || $vendor->commercial_registration_expiry_date->isPast()) {
                $step4Missing[] = 'تاريخ انتهاء سجل تجاري ساري';
            }
        }
        if ($profile['requires_tax'] && trim((string) $vendor->tax_number) === '') {
            $step4Missing[] = 'الرقم الضريبي';
        }
        if ($profile['requires_municipality'] && trim((string) $vendor->municipality_license_number) === '') {
            $step4Missing[] = 'رقم رخصة البلدية';
        }
        if ($profile['requires_practitioner_license'] && trim((string) $vendor->practitioner_license_number) === '') {
            $step4Missing[] = 'رقم ترخيص الممارس المهني';
        }
        if (trim((string) ($vendor->city ?: $vendor->user?->address_city)) === '') {
            $step4Missing[] = 'المدينة';
        }
        if (trim((string) ($vendor->street_address ?: $vendor->user?->address_details)) === '') {
            $step4Missing[] = 'العنوان التفصيلي';
        }
        $step4Done = $step4Missing === [];

        $rep = $vendor->representative;
        $step5Missing = [];
        if ($rep === null) {
            $step5Missing[] = 'بيانات المالك أو المفوض الرسمي';
        } elseif ($rep->national_id_expiry_date !== null && $rep->national_id_expiry_date->isPast()) {
            $step5Missing[] = 'هوية سارية للمفوض الرسمي';
        }
        $step5Done = $step5Missing === [];

        $docsByType = $vendor->documents->groupBy('document_type');
        $documentChecklist = [];
        $step6Missing = [];
        $hasRejectedDoc = false;
        $hasExpiredDoc = false;

        foreach ($spec['required_documents'] as $docReq) {
            $type = $docReq['type'];
            /** @var VendorDocument|null $latestDoc */
            $latestDoc = $docsByType->get($type)?->sortByDesc('id')->first();
            $docStatus = $latestDoc?->verification_status ?? 'missing';
            if ($latestDoc !== null && $latestDoc->isExpired()) {
                $docStatus = 'expired';
            }
            if (in_array($docStatus, ['rejected', 'resubmission_required'], true)) {
                $hasRejectedDoc = true;
                $step6Missing[] = 'إعادة رفع: ' . $docReq['title_ar'];
            } elseif ($docStatus === 'expired') {
                $hasExpiredDoc = true;
                $step6Missing[] = 'تجديد وثيقة منتهية: ' . $docReq['title_ar'];
            } elseif ($latestDoc === null) {
                $step6Missing[] = $docReq['title_ar'];
            }

            $documentChecklist[] = [
                'document_type' => $type,
                'title_ar' => $docReq['title_ar'],
                'mandatory_stage' => $docReq['mandatory_stage'],
                'requires_expiry' => $docReq['requires_expiry'],
                'requires_number' => $docReq['requires_number'],
                'status' => $docStatus,
                'uploaded_document' => $latestDoc ? $this->formatDocument($latestDoc) : null,
            ];
        }
        $step6Done = $step6Missing === [];

        $coveredCities = is_array($vendor->covered_cities) ? array_filter($vendor->covered_cities) : [];
        $step7Missing = [];
        if (trim((string) $vendor->store_name) === '') {
            $step7Missing[] = 'اسم المتجر';
        }
        if (mb_strlen(trim((string) $vendor->store_description)) < 10) {
            $step7Missing[] = 'وصف المتجر';
        }
        if ($coveredCities === []) {
            $step7Missing[] = 'مدن التغطية';
        }
        if (trim((string) ($vendor->support_phone ?: $vendor->user?->phone)) === '') {
            $step7Missing[] = 'هاتف خدمة العملاء';
        }
        $step7Done = $step7Missing === [];

        $step8Missing = [];
        if ($offersProducts) {
            if (trim((string) $vendor->warehouse_address) === '') {
                $step8Missing[] = 'عنوان المستودع أو نقطة التسليم';
            }
            if (trim((string) $vendor->return_policy_ar) === '') {
                $step8Missing[] = 'سياسة الاسترجاع والاستبدال';
            }
            if (trim((string) $vendor->warranty_policy_ar) === '') {
                $step8Missing[] = 'سياسة الضمان';
            }
        }
        if ($offersServices) {
            if (($vendor->service_sla_hours ?? 0) <= 0) {
                $step8Missing[] = 'زمن الاستجابة لطلبات الخدمة (SLA)';
            }
            if (trim((string) $vendor->installation_terms_ar) === '') {
                $step8Missing[] = 'شروط الزيارة الميدانية والتركيب';
            }
        }
        $step8Done = $step8Missing === [];

        $bank = $vendor->primaryBankAccount;
        $step9Missing = [];
        if ($bank === null) {
            $step9Missing[] = 'إضافة الحساب البنكي الأساسي (IBAN)';
        } elseif ($bank->verification_status === 'rejected') {
            $step9Missing[] = 'تحديث الحساب البنكي المرفوض';
        }
        $step9Done = $bank !== null && $bank->verification_status !== 'rejected';

        $approvalMissing = array_merge(
            !$emailVerified ? ['توثيق البريد الإلكتروني برمز التحقق'] : [],
            !$phoneVerified ? ['توثيق رقم الجوال برمز التحقق'] : [],
            !$step3Done ? ['تحديد نوع الكيان التجاري'] : [],
            $step4Missing,
            $step5Missing,
            $step6Missing,
            $step7Missing
        );

        $canSubmitForApproval = $step1Done
            && $step2Done
            && $step3Done
            && $step4Done
            && $step5Done
            && $step6Done
            && $step7Done
            && in_array($vendor->onboarding_status, [
                'draft',
                'email_pending',
                'phone_pending',
                'profile_incomplete',
                'documents_pending',
                'additional_information_required',
                'resubmission_required',
                'expired',
            ], true);

        $steps = [
            ['step' => 1, 'key' => 'account', 'title_ar' => 'إنشاء الحساب', 'completed' => $step1Done, 'tier' => 'registration', 'missing' => []],
            ['step' => 2, 'key' => 'contact_verification', 'title_ar' => 'توثيق البريد والجوال', 'completed' => $step2Done, 'tier' => 'before_approval', 'missing' => array_values(array_filter([!$emailVerified ? 'البريد الإلكتروني' : null, !$phoneVerified ? 'رقم الجوال' : null]))],
            ['step' => 3, 'key' => 'business_type', 'title_ar' => 'نوع النشاط التجاري', 'completed' => $step3Done, 'tier' => 'before_approval', 'missing' => $step3Done ? [] : ['اختيار نوع الكيان']],
            ['step' => 4, 'key' => 'business_info', 'title_ar' => 'البيانات القانونية والتجارية', 'completed' => $step4Done, 'tier' => 'before_approval', 'missing' => $step4Missing],
            ['step' => 5, 'key' => 'representative', 'title_ar' => 'المفوض الرسمي / المالك', 'completed' => $step5Done, 'tier' => 'before_approval', 'missing' => $step5Missing],
            ['step' => 6, 'key' => 'documents', 'title_ar' => 'الوثائق والتراخيص', 'completed' => $step6Done, 'tier' => 'before_approval', 'missing' => $step6Missing],
            ['step' => 7, 'key' => 'store_setup', 'title_ar' => 'هوية المتجر والتغطية', 'completed' => $step7Done, 'tier' => 'before_approval', 'missing' => $step7Missing],
            ['step' => 8, 'key' => 'operations', 'title_ar' => 'التشغيل والسياسات', 'completed' => $step8Done, 'tier' => 'before_selling', 'missing' => $step8Missing],
            ['step' => 9, 'key' => 'financial', 'title_ar' => 'الحساب البنكي والتحويلات', 'completed' => $step9Done, 'tier' => 'before_payouts', 'missing' => $step9Missing],
            ['step' => 10, 'key' => 'review_submit', 'title_ar' => 'المراجعة والإرسال للاعتماد', 'completed' => in_array($vendor->onboarding_status, ['submitted', 'under_review', 'approved', 'active'], true), 'tier' => 'before_approval', 'missing' => $approvalMissing],
        ];

        $completedCount = count(array_filter($steps, static fn (array $s): bool => (bool) $s['completed']));
        $completionPercentage = $vendor->status === 'active' && $vendor->submitted_at === null
            ? 100
            : (int) round(($completedCount / count($steps)) * 100);

        return [
            'onboarding_status' => $vendor->onboarding_status ?: ($vendor->status === 'active' ? 'active' : 'draft'),
            'onboarding_status_label_ar' => $this->statusLabel((string) ($vendor->onboarding_status ?: $vendor->status)),
            'legacy_status' => $vendor->status,
            'completion_percentage' => $completionPercentage,
            'can_submit' => $canSubmitForApproval,
            'has_rejected_documents' => $hasRejectedDoc,
            'has_expired_documents' => $hasExpiredDoc,
            'approval_missing_items' => array_values($approvalMissing),
            'selling_missing_items' => array_values($step8Missing),
            'payout_missing_items' => array_values($step9Missing),
            'steps' => $steps,
            'document_checklist' => $documentChecklist,
            'requirements' => $spec,
        ];
    }

    /**
     * Return blockers for the administrative approval decision. Submission
     * proves that records were supplied; approval additionally requires every
     * pre-approval document to be reviewed and approved.
     *
     * @return array<int, string>
     */
    public function approvalBlockers(Vendor $vendor): array
    {
        $evaluation = $this->evaluateVendor($vendor);
        $blockers = $evaluation['approval_missing_items'];

        foreach ($evaluation['document_checklist'] as $document) {
            if (($document['mandatory_stage'] ?? null) !== 'before_approval') {
                continue;
            }

            if (($document['status'] ?? 'missing') !== 'approved') {
                $blockers[] = match ($document['status'] ?? 'missing') {
                    'pending' => 'بانتظار مراجعة وثيقة: ' . $document['title_ar'],
                    'rejected', 'resubmission_required' => 'إعادة رفع وثيقة: ' . $document['title_ar'],
                    'expired' => 'تجديد وثيقة منتهية: ' . $document['title_ar'],
                    default => 'وثيقة مفقودة: ' . $document['title_ar'],
                };
            }
        }

        return array_values(array_unique($blockers));
    }

    public function syncAutoProgressState(Vendor $vendor): Vendor
    {
        $eval = $this->evaluateVendor($vendor);
        $current = (string) ($vendor->onboarding_status ?: 'draft');

        // Do not overwrite terminal or admin-controlled review states automatically
        if (in_array($current, [
            'submitted',
            'under_review',
            'additional_information_required',
            'resubmission_required',
            'approved',
            'active',
            'rejected',
            'suspended',
            'expired',
        ], true)) {
            $vendor->forceFill(['completion_percentage' => $eval['completion_percentage']])->save();
            return $vendor->refresh();
        }

        $next = 'draft';
        if ($vendor->email_verified_at === null) {
            $next = 'email_pending';
        } elseif ($vendor->phone_verified_at === null) {
            $next = 'phone_pending';
        } else {
            $stepsByKey = collect($eval['steps'])->keyBy('key');
            $profileReady = ($stepsByKey['business_type']['completed'] ?? false)
                && ($stepsByKey['business_info']['completed'] ?? false)
                && ($stepsByKey['representative']['completed'] ?? false)
                && ($stepsByKey['store_setup']['completed'] ?? false);
            $next = $profileReady ? 'documents_pending' : 'profile_incomplete';
        }

        $firstIncompleteStep = collect($eval['steps'])->first(static fn (array $s): bool => !$s['completed'])['step'] ?? 10;

        $vendor->forceFill([
            'onboarding_status' => $next,
            'onboarding_step' => (int) $firstIncompleteStep,
            'completion_percentage' => (int) $eval['completion_percentage'],
        ])->save();

        return $vendor->refresh();
    }

    public function canTransition(string $from, string $to): bool
    {
        if ($from === $to) {
            return true;
        }
        $allowed = match ($from) {
            'draft', 'email_pending', 'phone_pending', 'profile_incomplete', 'documents_pending' => [
                'email_pending',
                'phone_pending',
                'profile_incomplete',
                'documents_pending',
                'submitted',
                'approved',
                'active',
                'rejected',
                'suspended',
            ],
            'submitted' => [
                'under_review',
                'additional_information_required',
                'resubmission_required',
                'approved',
                'active',
                'rejected',
                'suspended',
            ],
            'under_review' => [
                'additional_information_required',
                'resubmission_required',
                'approved',
                'active',
                'rejected',
                'suspended',
            ],
            'additional_information_required', 'resubmission_required' => [
                'submitted',
                'under_review',
                'approved',
                'active',
                'rejected',
                'suspended',
            ],
            'approved' => ['active', 'suspended'],
            'active' => ['suspended', 'expired'],
            'expired' => ['submitted', 'under_review', 'active', 'suspended'],
            'suspended' => ['active', 'rejected'],
            'rejected' => ['additional_information_required', 'resubmission_required', 'active'],
            default => ['active', 'rejected', 'suspended'],
        };

        return in_array($to, $allowed, true);
    }

    public function statusLabel(string $status): string
    {
        return match ($status) {
            'draft' => 'مسودة تسجيل جديدة',
            'email_pending' => 'بانتظار توثيق البريد الإلكتروني',
            'phone_pending' => 'بانتظار توثيق رقم الجوال',
            'profile_incomplete' => 'استكمال ملف المنشأة والمتجر',
            'documents_pending' => 'بانتظار رفع الوثائق الإلزامية',
            'submitted' => 'تم إرسال الطلب للمراجعة',
            'under_review' => 'قيد المراجعة من فريق الاعتماد',
            'additional_information_required' => 'مطلوب استكمال معلومات إضافية',
            'resubmission_required' => 'مطلوب إعادة رفع وثائق مرفوضة',
            'approved' => 'تمت الموافقة المبدئية',
            'active' => 'الحساب معتمد ونشط',
            'rejected' => 'تم رفض طلب الاعتماد',
            'suspended' => 'الحساب موقوف مؤقتًا',
            'expired' => 'تراخيص منتهية تحتاج للتجديد',
            default => 'قيد المراجعة',
        };
    }

    public function formatDocument(VendorDocument $doc): array
    {
        return [
            'id' => $doc->id,
            'document_type' => $doc->document_type,
            'category_scope' => $doc->category_scope,
            'title' => $doc->title,
            'document_number' => $doc->document_number,
            'original_name' => $doc->original_name,
            'mime_type' => $doc->mime_type,
            'file_size' => (int) $doc->file_size,
            'issue_date' => $doc->issue_date?->toDateString(),
            'expiry_date' => $doc->expiry_date?->toDateString(),
            'days_until_expiry' => $doc->daysUntilExpiry(),
            'is_expired' => $doc->isExpired(),
            'is_mandatory' => (bool) $doc->is_mandatory,
            'verification_status' => $doc->isExpired() ? 'expired' : $doc->verification_status,
            'rejection_reason' => $doc->rejection_reason,
            'reviewed_at' => $doc->reviewed_at?->toIso8601String(),
            'created_at' => $doc->created_at?->toIso8601String(),
        ];
    }

    public function categoryQualificationMatrix(): array
    {
        return [
            [
                'domain' => 'fire_fighting',
                'label_ar' => 'أنظمة ومعدات مكافحة الحريق والطفايات',
                'scope' => 'product',
                'required_fields' => ['safety_certifications', 'country_of_origin', 'inspection_validity_months'],
                'accepted_standards' => ['UL', 'FM', 'SASO', 'CE', 'LPCB', 'NFPA'],
            ],
            [
                'domain' => 'fire_alarm',
                'label_ar' => 'أنظمة الإنذار المبكر وكواشف الدخان والغاز',
                'scope' => 'product',
                'required_fields' => ['model_number', 'warranty_months'],
                'accepted_standards' => ['UL', 'EN54', 'FM', 'CE', 'SASO'],
            ],
            [
                'domain' => 'cctv_access',
                'label_ar' => 'كاميرات المراقبة والتحكم بالدخول',
                'scope' => 'product',
                'required_fields' => ['brand', 'model_number', 'warranty_months'],
                'accepted_standards' => ['CE', 'FCC', 'ONVIF', 'ISO'],
            ],
            [
                'domain' => 'ppe',
                'label_ar' => 'معدات الوقاية الشخصية والسلامة المهنية (PPE)',
                'scope' => 'product',
                'required_fields' => ['safety_certifications'],
                'accepted_standards' => ['ANSI', 'OSHA', 'EN', 'ISO', 'CE'],
            ],
            [
                'domain' => 'safety_services',
                'label_ar' => 'خدمات التركيب والصيانة والفحص الهندسي',
                'scope' => 'service',
                'required_documents' => ['civil_defense_license', 'technician_accreditation'],
                'accepted_standards' => ['Civil Defense', 'NFPA', 'ISO'],
            ],
        ];
    }
}
