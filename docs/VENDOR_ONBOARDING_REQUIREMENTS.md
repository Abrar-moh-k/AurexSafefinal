# AurexSafe Vendor — Merchant Onboarding, KYB Verification & Dynamic Requirements Specification (`VENDOR_ONBOARDING_REQUIREMENTS.md`)

**Date:** 2026-11-20  
**Domain:** Specialized Industrial, Commercial & Residential Safety Marketplace (Fire Fighting, Fire Alarm, Early Warning, CCTV & Access Control, PPE, Emergency Systems, Safety Installation/Maintenance/Inspection Services)

---

## 1. Progressive Onboarding Philosophy & 4-Tier Data Classification

Because AurexSafe merchants sell and maintain life-critical safety equipment and field engineering services, onboarding must balance **frictionless initial account creation** with **strict regulatory KYB/technical verification** before marketplace activation or financial payouts.

### Tier 1 — Mandatory Registration Fields (Step 1: Account Creation)
Collected on `VendorRegisterScreen` to create the `users` (`role=vendor`) and `vendors` (`onboarding_status=email_pending` / `status=pending`) records transactionally:
- `owner_name` (Full name of account creator, 2–120 chars)
- `email` (Unique RFC-compliant email, normalized lowercase)
- `phone` (Unique mobile phone in international/local format)
- `password` & `password_confirmation` (Min 8 chars, mixed case, numbers, symbols)
- `terms_accepted` (`true`, persisted as `terms_accepted_at`)
- *Backward-Compatible Optional Fields at Step 1*: `store_name`, `store_description`, `business_type`, `city`, `address` (if omitted during Step 1 progressive registration, initialized safely and completed in Steps 3–7; if supplied by legacy callers, saved immediately).

### Tier 2 — Mandatory Before Admin Approval (Steps 2–7: Submission Gate)
Required before `POST /api/vendor/onboarding/submit` transitions the account to `submitted`:
1. **Step 2 — Contact Verification (`VendorContactVerificationScreen`)**:
   - Verified Email (`vendors.email_verified_at != null`) via 6-digit hashed OTP.
   - Verified Phone (`vendors.phone_verified_at != null`) via 6-digit hashed OTP.
2. **Step 3 — Business Entity Type (`VendorBusinessTypeScreen`)**:
   - `business_type` selected from canonical safety merchant types (see Section 2), plus `offers_products` and/or `offers_services` (at least one `true`).
3. **Step 4 — Legal Business Information (`VendorBusinessInformationScreen`)**:
   - `legal_business_name`, `trade_name_ar`, `commercial_registration_number` (except `individual_technician` where practitioner/freelance license applies), `commercial_registration_expiry_date` (must be future date), `country`, `region`, `city`, `street_address`.
   - `tax_number` (mandatory for `company`, `authorized_distributor`, `service_company`; optional if VAT-exempt declaration for small establishments/technicians).
4. **Step 5 — Authorized Representative (`VendorRepresentativeScreen`)**:
   - `full_name`, `job_title`, `national_id_type` (`national_id`, `iqama`, `passport`), `national_id_number` (stored hashed + masked), `national_id_expiry_date` (future date), `phone`, `email`, `is_owner`.
   - If `is_owner == false`: Official Authorization Letter (`authorization_letter`) document is mandatory.
5. **Step 6 — Dynamic KYB & Safety Compliance Documents (`VendorDocumentsScreen`)**:
   - Dynamically computed per `business_type`, `is_owner`, `offers_products`, and `offers_services` (see Section 2). Every mandatory document must be uploaded (`verification_status != rejected/expired`) with valid `expiry_date` where applicable.
6. **Step 7 — Store Identity & Coverage (`VendorStoreSetupScreen`)**:
   - `store_name` (`trade_name_ar`), `store_description` (min 20 chars), `logo_url`, `covered_cities` (non-empty array), `support_phone`, `working_hours`.

### Tier 3 — Mandatory Before Selling / Receiving Payouts (Steps 8–9 & Category Gates)
1. **Step 8 — Operational Readiness (`VendorOperationsSetupScreen`)** *(Required before publishing products/services or accepting orders)*:
   - If `offers_products`: `order_preparation_hours`, `warehouse_address`, `return_policy_ar`, `warranty_policy_ar`.
   - If `offers_services`: `service_sla_hours`, `installation_terms_ar`, `cancellation_policy_ar`.
2. **Step 9 — Financial & Bank Verification (`VendorFinancialSetupScreen`)** *(Required before `POST /api/vendor/wallet/withdrawals`)*:
   - Primary `VendorBankAccount` with `bank_name`, `beneficiary_name`, valid IBAN/Account Number (encrypted at rest, masked in API responses), `bank_certificate` document, and Admin `verification_status == 'verified'`.
   - *Important Rule*: A vendor can submit KYB for approval or even browse their dashboard while bank verification is `pending`, **but withdrawals/payouts are strictly blocked until `verification_status == 'verified'`**.
3. **Category-Specific Safety Qualification (`VendorCategoryQualification`)** *(Required before publishing in regulated high-risk categories)*:
   - High-risk safety categories require category compliance evidence (see Section 3).

### Tier 4 — Optional Enhancements
- `trade_name_en`, `banner_url`, `website_url`, `whatsapp_phone`, `postal_code`, `national_address`, `latitude`/`longitude`, `secondary_warehouses` (`inventory_locations`), `emergency_service_supported`.

---

## 2. Business Type Requirements Matrix

`VendorOnboardingRequirementsService` dynamically resolves required fields and documents for each `business_type`:

| `business_type` Code | Arabic Label | Allowed Scopes | Mandatory Documents (`vendor_documents.document_type`) | Expiry Tracked |
|---|---|---|---|---|
| `company` | شركة تجارية (ذ.م.م / مساهمة) | Products & Services | `commercial_registration`, `tax_certificate`, `representative_id`, `national_address_proof`, (+ `authorization_letter` if `!is_owner`, + `civil_defense_license` if `offers_services`) | CR, ID, Civil Defense |
| `establishment` | مؤسسة تجارية | Products & Services | `commercial_registration`, `representative_id`, `municipality_license` (+ `authorization_letter` if `!is_owner`, + `civil_defense_license` if `offers_services`) | CR, ID, Municipality, Civil Defense |
| `authorized_distributor` | موزع / وكيل معتمد لأنظمة السلامة | Products & Services | `commercial_registration`, `tax_certificate`, `representative_id`, `authorized_agency_certificate`, `quality_iso_certificate` (+ `authorization_letter` if `!is_owner`) | CR, ID, Agency Cert, ISO |
| `service_company` | شركة تركيب وصيانة وفحص أنظمة سلامة | Services (& Spare Parts) | `commercial_registration`, `tax_certificate`, `representative_id`, `civil_defense_license`, `technician_accreditation` (+ `authorization_letter` if `!is_owner`) | CR, ID, Civil Defense, Technician Cert |
| `engineering_office` | مكتب استشارات وهندسة سلامة | Services (Inspection, Consultation, Design) | `commercial_registration`, `engineering_council_license`, `representative_id`, `civil_defense_license` (+ `authorization_letter` if `!is_owner`) | CR, Engineering License, ID, Civil Defense |
| `individual_technician` | فني سلامة معتمد / ممارس مستقل | Services Only (`offers_products = false` enforced) | `practitioner_license`, `representative_id`, `technician_accreditation`, `safety_training_certificate` | Practitioner License, ID, Accreditation |

*Legacy Compatibility Mapping*: Existing values `security_devices`, `security`, and `networking` map seamlessly to the `establishment` / `company` baseline profile without breaking seeded records or legacy tests.

---

## 3. Category-Based Safety Qualification Rules

| Safety Category Domain | Scope | Required Qualification / Evidence |
|---|---|---|
| **Fire Fighting Systems & Extinguishers** (`مكافحة الحريق` / `طفايات`) | Product | Product conformity/certification (`UL` / `FM` / `SASO` / `CE` / `LPCB`), `inspection_validity_months`, `country_of_origin`. |
| **Fire Alarm & Early Warning** (`الإنذار المبكر` / `كواشف الدخان`) | Product | Technical datasheet PDF (`catalog_pdf_url` or specifications), model number, warranty months >= 12. |
| **CCTV, Access Control & Smart Security** (`كاميرات المراقبة` / `التحكم بالدخول`) | Product | Brand, model number, technical specifications, warranty terms. |
| **Personal Protective Equipment (PPE)** (`معدات الوقاية الشخصية`) | Product | Standard compliance (`EN` / `ANSI` / `OSHA` / `ISO` in `safety_certifications`), sizing/variant support where applicable. |
| **Installation, Annual Maintenance & Civil Defense Inspection** (`التركيب والصيانة والفحص`) | Service | Approved `service_company`, `engineering_office`, `company`, `establishment`, or `individual_technician` with active `civil_defense_license` / `technician_accreditation`. |

---

## 4. 14-State Onboarding State Machine & Legacy Synchronization

### 4.1 Canonical Onboarding States (`vendors.onboarding_status`)
1. `draft` — Initial record created, contact verification not yet triggered.
2. `email_pending` — Waiting for 6-digit email OTP verification.
3. `phone_pending` — Email verified; waiting for 6-digit phone OTP verification.
4. `profile_incomplete` — Both contacts verified; business/representative/store/operations fields incomplete.
5. `documents_pending` — Profile fields complete; one or more mandatory KYB documents missing.
6. `submitted` — Vendor completed all Tier 1 & Tier 2 steps and submitted application (`submitted_at` set).
7. `under_review` — Admin opened/claimed the KYB dossier for compliance review (`under_review_at` set).
8. `additional_information_required` — Admin requested clarifications or field corrections (`additional_info_notes` + `requested_items` set); vendor can edit and resubmit.
9. `resubmission_required` — Admin rejected one or more uploaded documents (`verification_status = rejected/resubmission_required`); vendor must replace rejected documents and resubmit.
10. `approved` — Admin approved KYB dossier; transitions immediately to `active` once operational prerequisites are satisfied.
11. `active` — Full marketplace merchant access enabled (`vendors.status = 'active'`, `users.status = 'active'`).
12. `rejected` — Application rejected by Admin with logged reason (`vendors.status = 'rejected'`).
13. `suspended` — Active store suspended by Admin due to policy/safety breach (`vendors.status = 'suspended'`, active tokens revoked).
14. `expired` — One or more mandatory compliance documents (e.g., CR or Civil Defense license) passed `expiry_date`; high-risk publishing & payouts restricted until renewed document is uploaded and approved.

### 4.2 Allowed State Transitions
- `draft` -> `email_pending` -> `phone_pending` -> `profile_incomplete` -> `documents_pending` -> `submitted`
- `submitted` -> `under_review` | `approved` | `active` | `additional_information_required` | `resubmission_required` | `rejected`
- `under_review` -> `approved` | `active` | `additional_information_required` | `resubmission_required` | `rejected`
- `additional_information_required` -> `submitted` (via vendor resubmit) | `rejected`
- `resubmission_required` -> `submitted` (once rejected documents are replaced) | `rejected`
- `approved` -> `active` | `suspended`
- `active` -> `suspended` | `expired`
- `expired` -> `submitted` | `under_review` | `active` (upon document renewal approval)
- `suspended` -> `active` (Admin reactivate)

---

## 5. Security, Storage, OTP & Audit Controls

1. **Contact Verification OTPs (`vendor_contact_verifications`)**:
   - 6-digit CSPRNG code (`random_int(100000, 999999)`), stored **only as bcrypt/Argon2 hash** (`Hash::make`).
   - 10-minute expiration, max 5 verification attempts per code, 60-second resend cooldown, max 5 resends per hour.
2. **Private KYB Document Storage (`vendor_documents`)**:
   - Stored on Laravel `'local'` private disk (`storage/app/private/vendor-kyb/{vendor_id}/{uuid}.{ext}`), **never** publicly web-accessible.
   - Strict server-side validation: allowed extensions (`pdf`, `jpg`, `jpeg`, `png`), real MIME inspection (`application/pdf`, `image/jpeg`, `image/png`), max file size `10 MB`, SHA-256 checksum recorded for tamper evidence.
3. **Bank Account Encryption & Masking (`vendor_bank_accounts`)**:
   - Full IBAN and Account Number encrypted at rest via `Crypt::encryptString()`.
   - API responses to Vendor return masked IBAN (`SA**************1234`); Admin financial reviewers with `approve-vendors` / `view-wallets` see masked + decrypted verification details over TLS with audit logging.
4. **Immutable Audit Trail (`vendor_onboarding_reviews` + `activity_logs`)**:
   - Every submission, Admin status change, document approval/rejection, bank verification, and automated expiry event records actor ID, timestamp, previous state, new state, and structured notes.
