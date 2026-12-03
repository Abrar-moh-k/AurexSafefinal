# AurexSafe Database

The project uses one Laravel database. Migrations are the source of truth and must be applied in timestamp order.

| Domain | Main tables | Important ownership |
|---|---|---|
| Identity | `users`, `vendors`, `personal_access_tokens` | `vendors.user_id` links a vendor account to `users` |
| Marketplace | `categories`, `products`, `services` | `products.vendor_id` and `services.vendor_id` |
| Commerce | `orders`, `order_items`, `payments` | vendor order scope is `order_items.vendor_id` |
| Services | `service_requests` | `service_requests.vendor_id` |
| Communication | `chat_threads`, `messages`, `vendor_notifications`, `customer_notifications` | `chat_threads.vendor_id` and `customer_id` |
| Support | `complaints`, `disputes`, `faqs` | complaints link customer, vendor, order, or service request |
| Finance | `commission_rules`, `commission_entries`, `vendor_wallets`, `wallet_transactions`, `withdrawal_requests`, `refund_requests` | every financial record is vendor-scoped where applicable |
| AI | `chatbot_conversations`, `chatbot_messages` | conversation has either customer scope or vendor scope |
| Admin | roles, permissions, activity logs, content tables | backend RBAC and audit trail |

Foreign keys and indexes are defined in migrations. Do not add a second `vendors` or `wallets` table for the same concept. Before a schema change, inspect existing migrations and models, add one forward migration, update the model, and add a feature test.

Financial balances are not moved when a withdrawal enters `approved_pending_provider`; provider confirmation is required. Reports read ledger and operational data but do not alter it.
