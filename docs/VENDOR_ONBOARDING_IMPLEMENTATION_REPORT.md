# AurexSafe Vendor KYB Onboarding & Compliance Implementation Report

**Date:** 2026-11-20  
**Module:** Progressive Merchant Onboarding, KYB Vault, Encrypted IBAN & Admin Compliance Review

---

## 1. Executive Summary

This implementation transforms the AurexSafe Vendor registration from a basic 4-field pending form into a **Saudi/GCC-grade Progressive KYB (Know Your Business) & Merchant Compliance Engine** spanning Laravel 11, Flutter Vendor (`flutter/Vendor`), and Flutter Admin Web (`flutter/Admin`), while preserving **100% backward compatibility** with all existing authentication, catalog, wallet, and admin PHPUnit test contracts.

---

## 2. Database Schema & Security Architecture (`000033`)

Migration `backend/database/migrations/2026_11_20_000033_create_vendor_onboarding_and_kyb_tables.php` introduces:

1. **Extended `vendors` KYB & Operational Columns**:
   - Legal & tax identity: `legal_business_name`, `commercial_registration_number`, `cr_issue_date`, `cr_expiry_date`, `tax_number`, `municipal_license_number`, `civil_defense_license_number`, `freelance_document_number`.
   - National address & coverage: `country`, `region`, `city`, `street_address`, `national_address_code`, `covered_cities`, `working_hours`.
   - Operational SLAs & Arabic customer policies: `offers_products`, `offers_services`, `order_preparation_hours`, `warehouse_address`, `return_policy_ar`, `warranty_policy_ar`, `cancellation_policy_ar`, `installation_terms_ar`, `service_sla_hours`.
   - Progressive state machine & compliance timestamps: `onboarding_status`, `onboarding_step`, `completion_percentage`, `submitted_at`, `under_review_at`, `additional_info_requested_at`, `additional_info_notes`, `additional_info_items`, `compliance_expired_at`, `terms_accepted_at`, `kyb_declaration_accepted_at`.
2. **`vendor_representatives`**: Signatory / legal representative identity, National ID/Iqama, expiry date, and authorization letter reference.
3. **`vendor_documents` (Private KYB Vault)**: Stored exclusively on the non-public `local` disk (`private/vendor-kyb/{vendor_id}`) with SHA-256 checksum, MIME/extension validation, expiry tracking, and authorized streaming download endpoints (`VendorOnboardingController::downloadDocument` & `AdminVendorController::downloadDocument`).
4. **`vendor_bank_accounts` (Encrypted IBAN Governance)**: Stores full IBAN encrypted via Laravel `Crypt::encryptString` (`iban_encrypted`), exposes only `iban_masked` (`SA44****************1234`) in API responses, and tracks `verification_status` (`pending` | `verified` | `rejected`).
5. **`vendor_contact_verifications`**: Hashed 6-digit OTP verification for official merchant email and phone channels.
6. **`vendor_onboarding_reviews`**: Immutable audit trail of every Admin KYB review transition, document decision, bank verification, and information request.
7. **`vendor_category_qualifications`**: Optional Civil Defense / safety-grade category authorization records.

---

## 3. Scoped Onboarding Authentication Strategy

To allow newly registered (`pending`) or returning (`resubmission_required` / `additional_information_required`) merchants to complete KYB steps without weakening `EnsureUserHasRole` (`role:vendor`) on active operational endpoints:

- `POST /api/vendor/register` (`201`), `POST /api/vendor/login` (`403` for non-active vendors), and `POST /api/vendor/onboarding/login` (`200`) issue a scoped Sanctum token with ability `['vendor:onboarding']`.
- `EnsureVendorOnboardingAccess` (`vendor.onboarding` middleware) authorizes `/api/vendor/me`, `/api/vendor/logout`, `/api/vendor/uploads`, and `/api/vendor/onboarding/*` for both `['*']` active vendor tokens and `['vendor:onboarding']` tokens, while blocking suspended/blocked accounts (`403`).
- Active operational routes (`/api/vendor/products`, `/api/vendor/orders`, `/api/vendor/wallet/withdrawals`, etc.) remain strictly protected by `role:vendor`.

---

## 4. Dynamic Entity Tiers & Eligibility Gating

| Entity Tier (`business_type`) | Mandatory Documents | Catalog & Payout Rules |
|---|---|---|
| `company` (شركة) | السجل التجاري، شهادة ضريبة القيمة المضافة، العنوان الوطني، هوية الممثل النظامي، شهادة الآيبان البنكي | Products + Services + B2B RFQs; Payouts require verified primary IBAN & non-expired mandatory docs |
| `establishment` (مؤسسة) | السجل التجاري، العنوان الوطني، الهوية الوطنية للمالك، شهادة الآيبان البنكي | Products + Services + B2B RFQs; Payouts require verified primary IBAN |
| `engineering_office` (مكتب هندسي) | ترخيص المزاولة الهندسية / السجل، هوية المدير المسؤول، العنوان الوطني، شهادة الآيبان البنكي | Technical Safety Services & Site Visit Reports (`offers_products = false`) |
| `individual_technician` (فني مستقل) | وثيقة العمل الحر سارية، الهوية الوطنية / الإقامة، شهادة الآيبان البنكي الشخصي | Field Inspection, Installation & Maintenance Services (`offers_products = false`) |

---

## 5. Automated Document Expiry Monitor

- **Artisan Command**: `php artisan vendors:check-document-expiry` (scheduled daily at `02:00` in `backend/routes/console.php`).
- Automatically transitions expired mandatory documents to `verification_status = 'expired'`, sets `vendors.onboarding_status = 'expired'` (`compliance_expired_at = now()`), restricts new withdrawals and catalog publishing via `VendorEligibilityService`, and dispatches proactive `30 / 15 / 7 / 3 / 1`-day renewal notifications to `vendor_notifications`.

---

## 6. End-to-End API Surface Added

### Vendor Onboarding Endpoints (`/api/vendor/onboarding/*`)
- `GET /requirements` — Dynamic requirements matrix per entity tier
- `POST /login` — Dedicated onboarding resume login
- `GET /status` — Complete KYB dossier, checklist & completion percentage
- `POST /contact/send-otp` & `POST /contact/verify-otp` — Email & phone OTP verification
- `PUT /business-type`, `PUT /business-info`, `PUT /representative`
- `GET /documents`, `POST /documents`, `GET /documents/{document}/download`, `DELETE /documents/{document}`
- `PUT /store-setup`, `PUT /operations`, `PUT /financial`
- `POST /category-qualifications`, `POST /submit`

### Admin KYB Compliance Endpoints (`/api/admin/vendors/*`)
- `GET /{vendor}` — Full KYB dossier (`representative`, `documents`, `bank_accounts`, `reviews`)
- `POST /{vendor}/under-review` — Transition to `under_review`
- `POST /{vendor}/request-info` — Transition to `additional_information_required` with structured notes & requested items
- `POST /{vendor}/documents/{document}/review` & `GET /{vendor}/documents/{document}/download`
- `POST /{vendor}/bank-accounts/{bankAccount}/review`
- `POST /{vendor}/qualifications/{qualification}/review`
- `POST /{vendor}/approve|reject|suspend|reactivate` — Synchronized with `onboarding_status` and `VendorOnboardingReview` audit logs
