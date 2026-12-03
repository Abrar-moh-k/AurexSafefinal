<?php

return [

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    /**
     * Transactional SMS (phone ownership verification, OTP).
     *
     * `driver` is intentionally empty by default: the API must not claim an SMS
     * was delivered when no provider is wired. Use `log` for local testing and
     * `http` with endpoint/api_key in production.
     */
    'sms' => [
        'driver' => env('SMS_DRIVER', ''),
        'endpoint' => env('SMS_ENDPOINT', ''),
        'api_key' => env('SMS_API_KEY', ''),
        'sender' => env('SMS_SENDER', 'AurexSafe'),
        'timeout' => (int) env('SMS_TIMEOUT', 10),
    ],

    'chatbot_ai' => [
        'url' => env('PYTHON_CHATBOT_URL', 'http://127.0.0.1:8010'),
        'key' => env('PYTHON_CHATBOT_KEY'),
        'timeout' => (int) env('PYTHON_CHATBOT_TIMEOUT', 12),
        'allow_offline_fallback' => (bool) env('PYTHON_CHATBOT_ALLOW_OFFLINE_FALLBACK', false),
    ],

    'payment_gateway' => [
        'enabled' => (bool) env('PAYMENT_GATEWAY_ENABLED', false),
        'provider' => env('PAYMENT_GATEWAY_PROVIDER', ''),
        'base_url' => env('PAYMENT_GATEWAY_BASE_URL', ''),
        'secret_key' => env('PAYMENT_GATEWAY_SECRET_KEY', ''),
        'webhook_secret' => env('PAYMENT_GATEWAY_WEBHOOK_SECRET', ''),
        'callback_url' => env('PAYMENT_GATEWAY_CALLBACK_URL', ''),
        'timeout' => (int) env('PAYMENT_GATEWAY_TIMEOUT', 15),
    ],

];
