# AurexSafe Vendor — Comprehensive Implementation Audit (`VENDOR_IMPLEMENTATION_AUDIT.md`)

**Date:** 2026-11-20  
**Target Scope:** `flutter/Vendor/`, `backend/` (`/api/vendor/*` & `/api/admin/vendors/*`), `python/chatbot_ai/` (`scope=vendor`), and `flutter/Admin/` Vendor Review Integration  
**Architecture Stack:** Flutter 3 (`ChangeNotifier` + Feature-First Architecture), Laravel 11 + Sanctum + RBAC, MySQL (`decimal` financial precision + `DB::transaction`), FastAPI `:8010` AI Microservice

---

## 1. Executive Summary

An exhaustive code-level inspection was conducted across all **46 Dart files** in `flutter/Vendor/lib/`, **13 Vendor API Controllers** in `backend/app/Http/Controllers/Api/Vendor/`, **`AdminVendorController`**, **35 MySQL migrations**, **28 PHPUnit Feature Test suites**, and **`python/chatbot_ai/app.py`**.

While the existing AurexSafe Vendor codebase provides a functional baseline for basic vendor login, single-form registration, basic product/service CRUD, basic order/service status updates, basic wallet viewing, reports CSV export, customer chat, and FastAPI chatbot connectivity, **critical enterprise gaps exist** across Merchant KYB Onboarding, Safety Technical Compliance, Multi-Location Inventory Management, B2B RFQ & Quotations, Returns & Refunds, Service Visit Reports, Store Policies/Settings, Responsive Mobile Layout (`320dp–480dp+`), and Automated Test Coverage (`flutter/Vendor/test/widget_test.dart` is currently empty).

---

## 2. File-Level Audit of `flutter/Vendor/`

### 2.1 Active Files (29 `.dart` files)
| Path | Size | Current Role | Audit Verdict |
|---|---:|---|---|
| `lib/main.dart` / `lib/vendor_main.dart` | 6.7 KB | App bootstrap, RTL `Directionality`, auth state routing | **Refactor**: Route pending/onboarding vendors into the 10-step Onboarding & Compliance Dashboard; route active vendors into the 5-tab `VendorShellScreen`. |
| `lib/core/theme/app_theme.dart` | 6.8 KB | Material 3 theme (`#5B2EFF`, `#141146`, `Poppins`) | **Refactor**: Align exact brand tokens (`#5B2EFF` Primary Purple, `#141146` Deep Navy, `#0E3C5F` Industrial Safety Blue, `#FAF8F5` Background), add local `Cairo` Arabic typography, and enforce accessible contrast & touch targets. |
| `lib/core/constants/app_constants.dart` | 7.3 KB | API paths & legacy customer constants | **Refactor**: Add typed endpoints for Onboarding, Inventory, RFQs/Quotations, Returns, Service Visit Reports, Store Settings, and Packing Slips while preserving existing constants. |
| `lib/core/network/api_client.dart` | 5.6 KB | HTTP client (`GET`, `POST`, `PUT`, `DELETE`, `postMultipart`) | **Enhance**: Add raw text/bytes download support for CSV exports and private document downloads, plus structured `403`/`422` payload preservation (e.g., `onboarding_token`, `onboarding_status`, `missing_requirements`). |
| `lib/features/vendor_auth/*` (4 files) | 29.7 KB | Splash, Login, single-step Register, Forgot/OTP/Reset Password, basic Status screen | **Upgrade**: Support progressive Step-1 registration + legacy compatibility, onboarding session token handoff on `403` pending login, and rich `VendorAccountStatusScreen` (`06`) with admin review notes and direct navigation to `VendorOnboardingDashboardScreen`. |
| `lib/features/vendor_catalog/*` (4 files) | 61.6 KB | Monolithic file holding Dashboard, Products list, Services list, and basic Catalog Editor | **Major Refactor**: Split cleanly into `vendor_shell`, `vendor_dashboard` (`07`), `vendor_catalog` (`08` Products, `09` Multi-Section Safety Product Editor, `10` Product Details, `12` Services & Service Editor), and `vendor_inventory` (`11`). |
| `lib/features/vendor_operations/vendor_operations.dart` | 15.4 KB | Combined basic list for Orders & Service Requests | **Major Upgrade**: Expand into full 4-pillar Operations Hub covering `14` Orders & Packing Slip (respecting Delivery OTP), `13` Service Requests + Scheduling + Quotes + Execution Visit Reports, `15` B2B RFQs & Quotations, and `16` Returns & Refunds. |
| `lib/features/vendor_account/vendor_account.dart` | 27.8 KB | Combined Profile, Password, Wallet & Summary | **Refactor & Split**: Dedicated Finance & Wallet module (`17`) with bank verification status, ledger history & idempotent withdrawals, plus dedicated Store Profile & Settings module (`21`). |
| `lib/features/vendor_reports/vendor_reports.dart` | 14.7 KB | 4-period KPI report (`7d`, `30d`, `90d`, `year`) | **Upgrade (`18`)**: Add all 6 periods (`today`, `7d`, `30d`, `90d`, `year`, `custom` date range), returns & net earnings metrics, inventory valuation, UTF-8 BOM CSV export, and printable report summary. |
| `lib/features/vendor_communication/vendor_communication.dart` | 13.9 KB | Notifications & basic text chat | **Upgrade (`19`)**: Unified Communication Center with Notifications, Customer Chats (with file/image attachments and linked Order/Service Request context), and Complaints/Disputes tracking. |
| `lib/features/vendor_chatbot/vendor_chatbot.dart` | 14.7 KB | AI Assistant UI connected to `/api/vendor/chatbot` | **Upgrade (`20`)**: Enrich with data-aware safety merchant prompts (low-stock SKUs, open RFQs, pending returns, expiring KYB documents, revenue & commissions) and interactive action cards. |

### 2.2 Unused Legacy / Duplicate Files Identified (18 files)
- **17 Empty 1-Byte Placeholders** (verified `0` imports across the entire codebase):
  - `lib/features/auth/screens/{forgot_password,login,register,reset_password,splash}_screen.dart`
  - `lib/features/chat/screens/chat_screen.dart`
  - `lib/features/notifications/screens/notifications_screen.dart`
  - `lib/features/orders/screens/product_orders_screen.dart`
  - `lib/features/products/screens/{add_product,products}_screen.dart`
  - `lib/features/profile/screens/profile_screen.dart`
  - `lib/features/service_requests/screens/service_requests_screen.dart`
  - `lib/features/services/screens/{add_service,services}_screen.dart`
  - `lib/features/services_management/screens/{add_service,services}_screen.dart`
  - `lib/features/settings/screens/settings_screen.dart`
- **1 Unreferenced Legacy Duplicate**:
  - `lib/features/dashboard/screens/dashboard_screen.dart` (24 KB, unreferenced by `vendor_main.dart` or any other file; uses outdated burgundy colors).
- **Cleanup Action**: Safely remove the 17 1-byte empty files and the unreferenced legacy `dashboard_screen.dart` to eliminate dead-code confusion.

---

## 3. Screen-by-Screen & Module Gap Matrix (Screens `01`–`21` + Onboarding)

| Screen ID & Name | Current Status | Backend / DB Gaps | UI / UX & Responsive Gaps |
|---|---|---|---|
| **01–05 Auth Suite** (`Splash`, `Login`, `Register`, `Forgot/OTP/Reset`) | Partial | `POST /vendor/login` blocks `pending` vendors with `403` and no onboarding token to resume KYB. | Single-screen registration asks minimal fields without KYB, OTP verification, or save-and-resume. |
| **06 Account Status + 10-Step Merchant Onboarding** | **Missing (10% stub)** | `vendors` table only has 10 columns (`store_name`, `business_type`, `status`, etc.). Missing KYB tables: `vendor_representatives`, `vendor_documents`, `vendor_bank_accounts`, `vendor_contact_verifications`, `vendor_onboarding_reviews`, `vendor_category_qualifications`, dynamic requirements API, private document storage, and document expiry job. | Only a static status card exists; missing all 10 progressive onboarding screens, Onboarding Dashboard, completion progress, per-document upload/rejection view, and IBAN masking. |
| **07 Vendor Dashboard** | Partial | Missing `low_stock_count`, `out_of_stock_count`, `open_rfqs_count`, `pending_returns_count`, `expiring_documents_count`, and `eligibility` summary. | Embedded inside `vendor_catalog_screens.dart`; lacks compliance/alert banners, 5-tab navigation shell, and 320dp-safe KPI grid. |
| **08 Products Management** | Partial | Missing filter by category, stock state (`low_stock`, `out_of_stock`), sorting, and product duplication endpoint. | Lacks stock badges, reserved stock indicator, quick stock adjustment, and category filter bar. |
| **09 Add / Edit Product** | Partial | `products` lacks `brand`, `model_number`, `barcode`, `unit`, `min_order_quantity`, `low_stock_threshold`, `reserved_quantity`, `safety_certifications`, `country_of_origin`, `inspection_validity_months`, `catalog_pdf_url`, `certification_pdf_url`, `warranty_months`, `warranty_terms`, and category qualification enforcement. | Single flat form instead of structured 7-section safety product editor with dynamic technical specification templates per safety category. |
| **10 Product Details** | **Missing** | `GET /vendor/products/{id}` exists, needs inventory location breakdown & movement summary. | Tapping a product currently opens edit or nothing; no dedicated merchant Product Details screen showing moderation status, rejection reason, variants, 3D/PDF links, and stock breakdown. |
| **11 Inventory Management** | **Missing** | Missing `inventory_locations`, `inventory_stocks`, `inventory_movements` tables, stock adjustment API, reservation tracking, and inventory CSV import/export. | Completely missing screen; stock is only edited as a raw integer inside the product form without audit history or movement reasons. |
| **12 Services Management & Editor** | Partial | `services` lacks `service_type`, `pricing_mode`, `emergency_supported`, `site_visit_required`, `requirements`, `sla_response_hours`, `max_daily_bookings`. | Basic form; lacks structured service type (`installation`, `maintenance`, `inspection`, `consultation`, `training`, `emergency`), pricing mode, and SLA configuration. |
| **13 Service Requests & Execution Reports** | Partial | Missing custom service quotation fields (`quoted_price`, `quote_status`) and `service_visit_reports` table/endpoints for safety inspection & maintenance reports. | Only basic status dropdown; lacks technician assignment sheet, scheduling picker, quote builder, and field execution/inspection report form. |
| **14 Orders Management & Details** | Partial | `Vendor\OrderController` returns full `AdminOrderResource` without isolating vendor-specific line items/subtotals in multi-vendor orders or providing a packing slip endpoint. | No dedicated Order Details screen, packing slip view, or explicit UI guard explaining Delivery OTP handoff (`ready_for_pickup` -> Delivery Driver OTP). |
| **15 Quotations / B2B RFQ** | **Missing** | Missing `quote_requests`, `vendor_quotations`, `vendor_quotation_items` tables and `/api/vendor/rfqs` & `/api/vendor/quotations` endpoints. | Completely missing screen & workflow for institutional safety RFQs. |
| **16 Returns & Refunds** | **Missing** | `refund_requests` and `disputes` exist for Admin, but Vendor has no `product_returns` / `product_return_items` workflow, inspection/restock integration, or `/api/vendor/returns` API. | Completely missing screen in Vendor App. |
| **17 Wallet, Ledger & Withdrawals** | Partial | `AccountController@wallet` & `requestWithdrawal` exist with `idempotency_key`, but lack bank verification gating for onboarded vendors and commission entry breakdown endpoint. | Combined into `VendorAccountScreen`; needs dedicated Finance tab with masked bank badge, commission breakdown, ledger filters, and automatic UUID idempotency key per withdrawal request. |
| **18 Reports & Analytics** | Partial | `ReportsController` supports `7d`, `30d`, `90d`, `year`, `custom` — missing `today`, returns metrics, inventory valuation, UTF-8 BOM prefix on CSV, and printable summary endpoint. | Missing `today` & `custom` date-picker UI in Flutter, plus export action feedback. |
| **19 Communication Center** | Partial | Backend has `/vendor/notifications`, `/vendor/chat`, `/vendor/complaints`, `/vendor/uploads`; Chat UI only sends plain text without attachments or complaints tab. | Needs unified 3-tab Communication Center (`الإشعارات`, `المحادثات` with attachments, `الشكاوى والنزاعات`). |
| **20 AI Business Assistant** | Partial | `ChatbotTools::vendorContext` only passes basic products/services/orders/service_requests; lacks low-stock alerts, wallet balances, open RFQs, pending returns, and onboarding compliance context. | Needs richer operational quick prompts and structured business insight cards. |
| **21 Store Profile & Settings** | Partial | Missing store operational settings endpoints (`banner_url`, `working_hours`, `covered_cities`, `return_policy_ar`, `warranty_policy_ar`, `installation_terms_ar`, KYB document & bank overview). | Currently only 4 fields (`name`, `phone`, `store_name`, `store_description`); needs full Store Profile, Policies, Coverage, Compliance Documents & Security Settings screen. |

---

## 4. Security, Financial Integrity & Cross-App Contract Findings

1. **Backward Compatibility Preservation**:
   - Existing PHPUnit suites (`VendorAuthApiTest`, `VendorAccountApiTest`, `VendorReportsApiTest`, `VendorSupportApiTest`, `AdminUsersVendorsApiTest`) assert specific HTTP status codes and JSON paths (e.g., `POST /api/vendor/login` returning `403` with `account_status: "pending"` for inactive vendors, and `POST /api/admin/vendors/{id}/approve` setting `status: "active"`).
   - **Resolution**: Keep `vendors.status` (`pending`, `active`, `rejected`, `suspended`) synchronized with the new 14-state `vendors.onboarding_status`, preserve `403` on `/api/vendor/login` for non-active vendors while attaching `onboarding_token` + `onboarding_status`, and expose dedicated `/api/vendor/onboarding/*` endpoints guarded by `vendor.onboarding` middleware.
2. **Sensitive KYB Document Storage**:
   - Currently `Vendor\UploadController` stores all files on the `'public'` disk.
   - **Resolution**: Store all KYB legal/identity/bank documents (`vendor_documents`) on the **private `'local'` disk** (`storage/app/private/vendor-kyb/{vendor_id}/`), validate real MIME type + magic header + size + SHA-256 hash, and serve them exclusively via authenticated, ownership/RBAC-checked streaming endpoints (`/api/vendor/onboarding/documents/{document}/download` and `/api/admin/vendors/{vendor}/documents/{document}/download`).
3. **Delivery OTP Non-Bypass**:
   - Customer delivery completion (`delivered`) is governed by `DeliveryController@confirmDelivery` with 4-digit hashed OTP verification and atomic wallet settlement. `Vendor\OrderController` must strictly forbid transitioning an order directly to `delivered`.
4. **Financial Precision & Idempotency**:
   - All new monetary columns (`quote_requests`, `vendor_quotations`, `product_returns`, `service_requests.quoted_price`) use `DECIMAL(12,2)` (never `FLOAT`/`DOUBLE`), all balance/stock mutations run inside `DB::transaction()` with row locking (`lockForUpdate()`), and withdrawals remain gated by `idempotency_key` + verified bank eligibility.
