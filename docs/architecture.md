# AurexSafe Architecture

AurexSafe is a multi-vendor marketplace with three client surfaces and one central backend. Customer, Vendor, and Admin do not own separate databases or business logic services. They authenticate against the Laravel API and receive role-scoped responses.

```text
Customer Flutter ─┐
Vendor Flutter ───┼── HTTPS/JSON ── Laravel API ── Database
Admin Flutter Web ┘                       │
                                          ├─ Sanctum/RBAC/ownership
                                          ├─ notifications/chat/finance
                                          └─ Python AI service
```

The Laravel API is the authorization boundary. Flutter controls presentation and state, but it does not decide ownership or financial permissions. Vendor records are resolved from the authenticated user relationship, and product orders are scoped through `order_items.vendor_id`.

The AI service is an internal provider boundary. It receives a restricted, role-specific context from Laravel. It never receives database credentials, password hashes, access tokens, or unrestricted customer records. Sensitive operations remain Laravel workflows and require explicit authorization.

## Flutter layering

The current project uses feature modules containing models, services, controllers, and screens. New Vendor features follow the same direction: the screen invokes a controller, the controller invokes a service, and the service uses `ApiClient`. This keeps the API contract outside the widget and makes the module testable.

## Storage and local environments

Development uses SQLite by default in the Laravel test environment and can use MySQL through XAMPP or Docker on Windows. Public uploads are stored through Laravel's filesystem abstraction. Production should use S3-compatible storage and HTTPS.
