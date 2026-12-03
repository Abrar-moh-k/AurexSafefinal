# Phase 4 — API, Input, Upload, CORS, SQL, Secrets

## Findings

| ID | Finding | Severity | Result |
|---|---|---:|---|
| API-01 | Human-chat and complaint attachment fields accepted arbitrary external URLs | HIGH | Fixed with `App\Rules\InternalAttachmentUrl`; external URL regression test passes |
| API-02 | Public upload storage is readable through generated public URLs and there is no malware/antivirus scanning in the repository | HIGH / residual | Not fully fixable without an authenticated download design and operational scanning; extension/MIME/size rejection remains active and executable-content test passes |
| API-03 | CORS default was wildcard, which is unsafe for a production web deployment | HIGH | Fixed: configured allowlist is required in production; wildcard fallback remains only for `local` and `testing` |
| API-04 | Production transport/TLS and server CORS headers cannot be verified from this repository | HIGH residual | Requires deployed gateway/server verification; HSTS is now emitted only on secure production requests |
| API-05 | SQL injection review found no user-controlled raw SQL; aggregate `selectRaw` expressions are constant server-defined strings | INFO/positive | No local exploit reproduced; dynamic search sorting uses a fixed allowlist/memory sort |
| API-06 | `.env` exists in working tree; `.gitignore` excludes it, but repository history is unavailable because `.git` is absent | HIGH residual | Values were not disclosed; final archive must exclude `.env`, database files, logs, and storage artifacts |
| API-07 | Login rate limit exists and is tested; customer API has a broad 120/minute limit and AI has a dedicated 30/minute limit | MEDIUM residual | Login test passes; separate production abuse monitoring and per-operation limits are recommended |

## Controls verified

Laravel validation covers types, lengths, enums, numeric bounds, ownership IDs, and password confirmation across the reviewed controllers and FormRequests. Parameterized Eloquent/query-builder calls are used for user-controlled filters. Uploads are stored under random framework-generated names and are limited by size and allowed MIME/extension classes. Security headers include `nosniff`, `DENY`, `Referrer-Policy`, `Permissions-Policy`, `Cross-Origin-Resource-Policy`, request IDs, and conditional production HSTS.

## Retest evidence

- `SecurityAuthorizationApiTest`: **10 tests / 26 assertions passed** after the API hardening changes.
- The CORS bootstrap regression was detected during retest and corrected before finalizing the change.
- PHP lint passed for `config/cors.php`, `SecurityHeaders.php`, `InternalAttachmentUrl.php`, `CreateComplaintRequest.php`, Customer Chat, and Vendor Chat.
- `composer audit --no-interaction`: no security vulnerability advisories found for the installed Composer dependency set.

## Residual risk

The repository cannot prove that production uses HTTPS, a private object-storage policy, antivirus scanning, a secure database network boundary, a non-debug error handler, or a correctly provisioned CORS allowlist. These remain deployment acceptance gates.
