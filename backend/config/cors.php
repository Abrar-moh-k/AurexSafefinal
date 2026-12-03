<?php

declare(strict_types=1);

$isLocalOrTesting = in_array((string) env('APP_ENV', 'production'), ['local', 'testing'], true);

$configuredOrigins = array_values(array_filter(array_map(
    'trim',
    explode(',', (string) env('CORS_ALLOWED_ORIGINS', '')),
)));

if ($configuredOrigins === [] && $isLocalOrTesting) {
    $configuredOrigins = ['*'];
}

$originPatterns = $isLocalOrTesting
    ? [
        '#^https?://(localhost|127\.0\.0\.1|10\.0\.2\.2)(:\d+)?$#',
        '#^https?://192\.168\.\d{1,3}\.\d{1,3}(:\d+)?$#',
        '#^https?://10\.\d{1,3}\.\d{1,3}\.\d{1,3}(:\d+)?$#',
    ]
    : [];

return [
    'paths' => ['api/*', 'sanctum/csrf-cookie'],
    'allowed_methods' => ['*'],
    'allowed_origins' => $configuredOrigins,
    'allowed_origins_patterns' => $originPatterns,
    'allowed_headers' => ['*'],
    'exposed_headers' => ['Authorization'],
    'max_age' => 0,
    'supports_credentials' => false,
];
