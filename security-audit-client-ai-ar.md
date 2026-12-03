# Phase 5 — Flutter, AI, Chat, Notifications, Payments

## Confirmed controls

Flutter stores access tokens through `flutter_secure_storage`; the shared API client adds Bearer tokens centrally and does not log them. Customer, Vendor, and Admin clients use the same backend boundary rather than direct database access. Laravel `ChatbotTools` derives customer order/service context from the authenticated customer ID and vendor catalog context from the authenticated vendor ID. The Python AI service uses bounded Pydantic models, a fixed response schema, no direct database access, and fallback responses that explicitly refuse direct financial or sensitive mutations.

## Findings

| ID | Finding | Severity | Status |
|---|---|---:|---|
| CLIENT-01 | Flutter default API URL is plain HTTP for emulator development and the client has no Release-mode HTTPS guard | HIGH residual | Fix planned: reject non-HTTPS base URL in Release while retaining Debug localhost support |
| AI-01 | Python service-key check is optional: if `PYTHON_SERVICE_KEY` is empty, the AI endpoint accepts unauthenticated requests | CRITICAL/HIGH | Fix planned: require non-empty configured key and use constant-time comparison |
| AI-02 | AI endpoint has no direct HTTP regression tests for missing/wrong service keys and prompt-injection attempts | HIGH | Fix planned: add negative tests and prompt-injection regression coverage |
| AI-03 | The AI model can be configured externally and its response is untrusted; no mutation tools are exposed, but production prompt injection/data leakage still require provider monitoring and red-team testing | MEDIUM/HIGH residual | No direct mutation path found; retain as residual risk |
| FIN-01 | Customer payment idempotency is database-unique, but reusing a key on a different order by the same customer returns the original payment instead of rejecting a context mismatch | MEDIUM | Fix planned |
| FIN-02 | Vendor-originated withdrawal requests generate a fresh UUID server-side on every call and do not accept a client retry key, allowing duplicate pending withdrawal requests on repeated submissions | HIGH | Fix planned with optional client-provided idempotency key and uniqueness handling |
| FIN-03 | Admin refund/withdrawal flows have unique idempotency keys and independent review states; existing tests cover replay and no immediate wallet deduction | Positive control | Retested by existing finance hardening tests |
| MOBILE-01 | Android/iOS directories, manifests, backup policy, exported components, TLS config, and deep-link settings are absent | MEDIUM/HIGH residual | Cannot verify in this repository copy |
| LOG-01 | No token/API-key logging was found in the initial Flutter/PHP/Python scan; Python logs request IDs and exception text only | INFO/positive | Requires production log sink review |

No payment provider charge or irreversible external transaction is executed by the current local workflow; therefore provider webhook signature verification and settlement reconciliation remain deployment gates.
