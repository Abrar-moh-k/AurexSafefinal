# Troubleshooting

## 401 Unauthorized

Verify that the correct token was stored and that the API base URL points to the same backend. Log out and log in again after a backend reset. Vendor login also requires an approved account.

## 403 Forbidden

The account is authenticated but lacks the required role, permission, or ownership. Do not solve this by hiding the button in Flutter; inspect the backend policy and the resource relationship.

## 422 Validation error

Inspect the JSON `errors` object. Common causes are weak passwords, missing registration terms, invalid report dates, illegal status transitions, or an invalid upload MIME type.

## 429 Rate limit

Wait for the configured window and verify that the client is not retrying aggressively. Login and sensitive endpoints are intentionally rate limited.

## AI unavailable

Check that Python is running, `PYTHON_CHATBOT_URL` is correct, and the internal service key matches. The application should return a safe fallback without exposing provider errors.

## Android cannot connect

Do not use `localhost` from an Android Emulator. Use `10.0.2.2` for a backend running on the host. A physical device requires the host LAN IP and firewall access on the selected port.

## Flutter syntax passes but build fails

Tree-sitter checks syntax only. Run `flutter pub get`, `flutter analyze`, and `flutter test` on a machine with the Flutter SDK. Resolve dependency, platform, signing, and Gradle errors in that environment rather than changing versions blindly.
