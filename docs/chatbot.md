# AurexSafe AI Chatbot

The Python service is an internal AI boundary called by Laravel through `PythonChatbotClient`. The AI key is configured only on the server side. Flutter never calls the provider directly.

Laravel builds a role-scoped context. Customer context may include approved marketplace cards, the authenticated customer's own recent orders and service requests, and active FAQs. Vendor context is restricted to the authenticated vendor's products and services plus general FAQs. Conversations and messages are persisted in `chatbot_conversations` and `chatbot_messages` with customer or vendor scope.

The current safe tools are read-oriented: product search, service search, customer order status, service request status, vendor catalog context, and explicit human handoff. Tools must be implemented in Laravel, not as direct SQL or database access from Python. Each tool must re-check authentication, role, ownership, and permission.

The AI must not access passwords, tokens, API keys, other users' private data, admin secrets, wallet mutation, commission mutation, or sensitive financial execution. Creating a complaint or a support ticket must use an authenticated Laravel workflow and must not be performed merely because a model emitted text. Human chat remains separate from AI chat: Customer↔Vendor messages use `chat_threads` and `messages`, while Customer/Vendor↔AI messages use chatbot conversation tables.

When the provider is unavailable, Laravel and Python return a structured safe fallback. The fallback must not invent products, services, prices, or order states; it should say when no matching data exists or hand off to human support.
