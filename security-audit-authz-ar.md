# Phase 3 — Authentication, Authorization, RBAC, BOLA

## Confirmed findings and actions

| ID | Finding | Location | Severity | Fix status | Retest status |
|---|---|---|---:|---|---|
| AUTHZ-01 | Public registration trusted client-supplied `role=vendor`, allowing vendor account creation through the generic registration endpoint | `backend/app/Http/Controllers/Api/AuthController.php:24-36` | HIGH | Fixed: endpoint now forces `customer`; vendor onboarding remains in the dedicated approved flow | Verified by `SecurityAuthorizationApiTest::test_public_registration_cannot_select_vendor_role` |
| AUTHZ-02 | Admin role-permission mutation was gated by a permission but not explicitly restricted to Super Admin | `backend/app/Http/Controllers/Api/Admin/AdminRoleController.php:25-33` | MEDIUM/HIGH | Fixed: server checks explicit `super-admin` membership before mutation | Verified by existing RBAC tests plus `test_admin_with_manage_roles_but_without_super_admin_cannot_mutate_role_permissions` |
| AUTHZ-03 | Customer could open a chat with an active vendor while attaching an order owned by the customer but belonging to a different vendor | `backend/app/Http/Controllers/Api/Customer/ChatController.php:28-45` | MEDIUM | Fixed: order must contain the selected vendor; service request must match selected vendor | Verified by `test_customer_cannot_open_a_chat_for_an_order_belonging_to_another_vendor` |
| AUTHZ-04 | Device registration keyed only by push token could reassign another customer's token and redirect notification ownership | `backend/app/Http/Controllers/Api/Customer/DeviceController.php:14-20` | HIGH | Fixed: cross-customer token claim returns 409 and preserves owner | Verified by `test_customer_cannot_claim_another_customers_push_token` |

## Existing controls confirmed

The Laravel routes place customer endpoints behind `auth:sanctum`, `role:customer`, and a customer throttle; vendor endpoints behind `auth:sanctum` and `role:vendor`; admin endpoints behind `auth:sanctum`, `role:admin`, and per-permission middleware. Customer orders, service requests, chats, complaints, addresses, reviews, devices, and notifications use authenticated-owner scopes. Vendor products, services, orders, service requests, human chat, complaints, notifications, reports, and wallet endpoints use current-vendor ownership scopes. Existing tests cover vendor product read isolation, vendor chat isolation, vendor complaint isolation, vendor reports isolation, and admin role boundaries.

## Retest evidence

- Pre-fix tests intentionally reproduced AUTHZ-01, AUTHZ-03, and AUTHZ-04: 3 failures proved the unsafe behavior.
- After fixes: `SecurityAuthorizationApiTest` passed **7 tests / 13 assertions**.
- `AdminSystemApiTest` passed **4 tests / 28 assertions**.
- PHP lint passed for all changed controllers.

## Remaining limitations in this phase

Native Android/iOS authorization behavior cannot be assessed from the repository because Flutter platform directories are absent. Production identity-provider, TLS, device attestation, and deployed API gateway policies require deployment access and remain open verification items.
