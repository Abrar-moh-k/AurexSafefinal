# Authentication and Authorization

AurexSafe uses Laravel Sanctum bearer tokens. The token is stored separately for each Flutter surface where required, while Laravel remains the authority for identity and authorization.

## Roles

`customer` accesses marketplace and own orders. `vendor` accesses the approved vendor workspace and only owned catalog, operations, finance summaries, conversations, notifications, complaints, and AI context. `admin` access is further restricted through RBAC permissions such as finance, content, support, audit, and moderation permissions.

A newly registered vendor is `pending`. Login is refused until the account is approved. Rejected, suspended, and blocked states produce distinct safe responses. Password reset uses one-time hashed codes with expiration and attempt limits. Password changes invalidate existing tokens where the workflow requires it.

## Required backend checks

Every protected controller must check the authenticated principal, role, resource ownership, and operation permission. UI hiding is only a usability feature; it is not a security control. Vendor ownership must be derived from the authenticated user's vendor relationship and not trusted from a request body field.

## Security rules

Never place AI keys, bearer tokens, passwords, or production secrets in Flutter, Git, or archives. Use `backend/.env.example` and `python/chatbot_ai/.env.example` as templates. Production must use HTTPS, secure storage, rate limiting, security headers, validated file uploads, and centralized error logging without exposing stack traces.
