<?php

declare(strict_types=1);

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        // Application bindings are registered here when needed.
    }

    public function boot(): void
    {
        RateLimiter::for('auth', function (Request $request): Limit {
            return Limit::perMinute(10)->by($request->ip());
        });

        RateLimiter::for('admin-auth', function (Request $request): Limit {
            $email = strtolower((string) $request->input('email'));
            return Limit::perMinute(5)->by('admin:' . $request->ip() . ':' . $email);
        });

        RateLimiter::for('customer-api', function (Request $request): Limit {
            $key = $request->user()?->getAuthIdentifier() ?? $request->ip();
            return Limit::perMinute(120)->by('customer:' . $key);
        });

        RateLimiter::for('chatbot', function (Request $request): Limit {
            $key = $request->user()?->getAuthIdentifier() ?? $request->ip();
            return Limit::perMinute(30)->by('chatbot:' . $key);
        });
    }
}
