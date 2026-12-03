# AurexSafe API Reference

Base URL in local development: `http://127.0.0.1:8000/api`.

All protected routes use `Authorization: Bearer <sanctum-token>`. The backend returns a common envelope: `{ success, data, message }`. Paginated responses also include `meta`.

| Area | Method | Endpoint | Auth / scope |
|---|---|---|---|
| Auth | POST | `/auth/login` | Public customer login |
| Vendor Auth | POST | `/vendor/auth/register` | Public; creates pending vendor |
| Vendor Auth | POST | `/vendor/auth/login` | Public; approved vendor required |
| Vendor Auth | POST | `/vendor/auth/forgot-password` | Public |
| Vendor Auth | POST | `/vendor/auth/verify-reset-code` | Public |
| Vendor Auth | POST | `/vendor/auth/reset-password` | Public |
| Vendor Catalog | GET/POST | `/vendor/products` | Vendor-owned catalog |
| Vendor Catalog | GET/PUT/DELETE | `/vendor/products/{id}` | Owner only |
| Vendor Services | GET/POST | `/vendor/services` | Vendor-owned catalog |
| Vendor Operations | GET | `/vendor/orders` | Orders containing vendor items |
| Vendor Operations | PUT | `/vendor/orders/{id}/status` | Allowed workflow transitions |
| Vendor Reports | GET | `/vendor/reports?period=30d` | Vendor-scoped |
| Vendor Export | GET | `/vendor/reports/export?format=csv&period=30d` | Vendor-scoped |
| Vendor Chat | GET | `/vendor/chat` | Vendor-owned threads |
| Vendor Chat | GET/POST | `/vendor/chat/{thread}` and `/vendor/chat/{thread}/messages` | Thread ownership |
| Vendor Notifications | GET | `/vendor/notifications` | Vendor-scoped |
| Vendor Support | GET | `/vendor/complaints` | Vendor-scoped complaints |
| Vendor Upload | POST multipart | `/vendor/uploads` | Vendor auth; MIME and size validation |
| Vendor AI | GET/POST | `/vendor/chatbot/history` and `/vendor/chatbot` | Vendor context only |
| Customer AI | GET/POST | `/customer/chatbot/history` and `/customer/chatbot` | Customer context only |

The backend must validate role, authentication, ownership, and permission independently of Flutter. A `403` means the identity is authenticated but not authorized; `422` means validation or business-rule failure; `429` means rate limiting; and `500` must be converted to a safe user-facing message without exposing a stack trace.

## Reports

`period` supports `7d`, `30d`, `90d`, `year`, and `custom`. Custom reports require `from=YYYY-MM-DD` and `to=YYYY-MM-DD`, with a maximum range of one year. Reports are analytical and never mutate wallet balances.
