# AurexSafe Security Audit — Discover Findings

## Scope discovered

The repository contains one Laravel API under `backend/`, one Flutter project under `flutter/` with Customer, Vendor, and Admin entrypoints, and one FastAPI service under `python/chatbot_ai/`. The repository currently has no Git metadata and no Docker configuration. Flutter platform directories (`android`, `ios`, `web`, `windows`, `macos`, and `linux`) are absent in this sandbox copy, so native packaging and platform-specific security cannot be verified here.

The API contains approximately 193 route declarations and 23 migrations through the vendor chatbot scope migration. The system includes identity, marketplace, orders, service requests, support, chat, AI, notifications, finance, disputes, marketing, and admin RBAC tables.

## Trust boundaries

The primary trust boundary is the Laravel API. Flutter clients are untrusted presentation clients and must not be relied on for ownership or authorization. Python AI is an internal service boundary called by Laravel. File storage, mail, payment providers, and push-notification providers are external boundaries whose production configuration is not fully present in the repository.

## Initial observations requiring analysis

| Observation | Initial severity | Reason |
|---|---:|---|
| `backend/.env` exists in the working tree | High if committed or copied | Secrets may exist locally even though the archive exclusion policy removes `.env`; Git metadata is absent, so commit history cannot be verified |
| Flutter platform directories are absent | Medium | Android/iOS/Web release configuration and platform hardening cannot be verified in this copy |
| No Docker files or server manifests | Medium | Deployment hardening, container user, network policy, and production headers cannot be verified |
| Admin login screen contains a default password value in a controller | High for release hygiene | A development credential must never be prefilled or shipped in production UI |
| API has a large route surface | Medium | Requires systematic authentication, role, permission, ownership, rate-limit, and validation matrix |
| Vendor human-chat attachments accept URL fields | Medium | URL strings require controlled provenance; direct arbitrary external URLs can create content and privacy risks |
| Uploads use extension/MIME validation and public disk | Medium | Content validation, access control, malware scanning, and production storage policy need verification |
| AI context is server-generated | Positive control | Reduces direct AI access, but every tool and context field must remain role-scoped |
| Raw query usage is limited to aggregate `selectRaw` statements | Positive control | No direct user-controlled raw SQL was observed in the initial scan; dynamic filter audit remains required |
| Bearer token is added by the Flutter API client | Expected | Requires secure storage, HTTPS in production, logout invalidation, and no debug logging |

## Evidence files

- `/tmp/aurexsafe_security_inventory.txt`
- `/tmp/aurexsafe_security_boundaries.txt`
- `/tmp/aurexsafe_security_static.txt`
- `/home/ubuntu/upload/pasted_content_33.txt`

This document records discovery only. No issue is considered fixed until it is classified, changed, tested, retested, and verified.
