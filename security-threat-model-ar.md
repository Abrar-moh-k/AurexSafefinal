# AurexSafe Security Threat Model

## Security objective

AurexSafe must apply **Never Trust the Client** and **Least Privilege** across Customer, Vendor, Admin, Laravel, database, AI, human chat, notifications, and finance. The audit is scoped to local source code and test behavior; it is not a production penetration test against a deployed host.

## Assets and classification

| Asset | Classification | Main owner | Security requirement |
|---|---|---|---|
| Password hashes and reset codes | Highly sensitive | Backend | Hashing, expiration, one-time use, no logs |
| Sanctum tokens | Highly sensitive | Backend/client secure storage | HTTPS, secure storage, invalidation, no logs |
| Wallet balances and ledger | Highly sensitive | Finance backend | Atomic updates, idempotency, audit trail, no client mutation |
| Payment/provider identifiers | Highly sensitive | Backend/provider | Minimize storage and redact logs |
| Customer addresses and contact data | Sensitive | Customer/backend | Ownership scoping and data minimization |
| Vendor documents and complaints | Sensitive | Vendor/Admin | Scoped access, safe upload, retention policy |
| Product/service catalog | Public after approval | Vendor/Admin | Review workflow and output encoding |
| Human chat messages | Sensitive | Customer/Vendor/Admin | Thread ownership and notification minimization |
| AI conversations and context | Sensitive | Customer/Vendor | Role-scoped context and no direct DB/tool mutation |
| Audit logs | Sensitive/integrity critical | Admin/security | Append-only behavior, restricted read access |
| API keys and environment secrets | Highly sensitive | Deployment | Environment/secret manager only |

## Trust boundaries

1. **Client boundary:** Flutter Customer, Flutter Vendor, and Flutter Web Admin are untrusted clients. Request bodies, IDs, roles, prices, status values, and URLs can be modified by an attacker.
2. **API boundary:** Laravel is the primary policy enforcement point. It authenticates, authorizes, validates, scopes queries, performs financial transactions, and emits notifications.
3. **AI boundary:** Python receives only Laravel-generated context. A model response is untrusted output and cannot grant permissions.
4. **Persistence boundary:** Database and filesystem contain sensitive and financial data. Direct public exposure is prohibited.
5. **External-service boundary:** Mail, storage, payment providers, push notifications, and future realtime services require separate credentials, TLS, least privilege, and operational monitoring.

## Attack surfaces

The high-value surfaces are authentication and OTP, Sanctum tokens, admin RBAC, vendor ownership queries, order and wallet mutation endpoints, file uploads, human chat, AI prompt/context/tool handling, notification routing, reports/exports, search/filter parameters, logs, and deployment configuration.

## Threat register

| ID | Threat / vector | Asset | Impact | Likelihood | Initial risk | Primary mitigation |
|---|---|---|---|---|---|---|
| T-01 | Credential stuffing or brute-force login | Accounts/tokens | Account takeover | Medium | High | Named throttles, generic login errors, monitoring, optional lockout |
| T-02 | OTP guessing or replay | Vendor account | Account takeover | Medium | High | Hashed one-time code, expiration, attempt limit, rate limit |
| T-03 | BOLA/IDOR by changing resource IDs | Orders, products, chat, complaints | Data disclosure or mutation | Medium | Critical | Query ownership scopes and role/permission middleware |
| T-04 | Privilege escalation by changing role/status fields | Admin/Vendor identity | Full compromise | Low/Medium | Critical | Ignore client role fields; server-only role changes and audit logs |
| T-05 | Financial replay/double request | Wallet, refunds, withdrawals | Financial loss | Medium | Critical | Idempotency, transactions, ledger invariants, provider confirmation |
| T-06 | Price/quantity/payment tampering | Orders | Revenue/inventory loss | Medium | High | Recalculate totals and stock in backend transaction |
| T-07 | Malicious upload | Filesystem/users | Code execution, malware, disclosure | Medium | High | MIME/content validation, size limits, safe random names, non-executable storage |
| T-08 | Prompt injection/tool abuse | AI context and private data | Data disclosure or unauthorized action | Medium | High | Laravel-owned tools, identity-derived scope, no mutation tools, safe fallback |
| T-09 | Cross-user notification routing | Private notifications | Privacy breach | Low/Medium | High | Insert and query by authenticated recipient/vendor scope |
| T-10 | Stored/reflected XSS in web surfaces | Admin/Web users | Session compromise | Medium | High | Output encoding, safe rendering, sanitization for rich text |
| T-11 | Secret leakage in client/log/archive | Credentials | Service compromise | Medium | Critical | env-only secrets, secure storage, redaction, archive/secret scans |
| T-12 | Insecure production transport/config | All sensitive data | Interception/debug disclosure | Medium | Critical | HTTPS, secure headers, CORS allowlist, APP_DEBUG=false, production config |

## Abuse cases

Abuse protection must cover fake vendor registrations, chat spam, AI prompt flooding, repeated uploads, fake reviews, coupon abuse, repeated payment attempts, and report export abuse. Rate limiting alone is insufficient for production; telemetry, IP/device signals, email verification, moderation queues, and provider webhooks should be added before public launch.

## Audit method

The next audit phases will map each threat to source locations and feature tests. A finding is closed only after a code fix, focused test, regression suite, retest, and verification of the final artifact.
