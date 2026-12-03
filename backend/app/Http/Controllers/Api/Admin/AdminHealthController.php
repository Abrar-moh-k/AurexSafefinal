<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use Throwable;

/**
 * Platform health for the admin "Platform Health" screen.
 *
 * Every value is measured live; nothing is estimated. Secrets (DB password, API
 * keys, DSNs) are never included in the response.
 */
class AdminHealthController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $checks = [
            'application' => $this->applicationCheck(),
            'database' => $this->databaseCheck(),
            'cache' => $this->cacheCheck(),
            'storage' => $this->storageCheck(),
            'queue' => $this->queueCheck(),
            'chatbot_ai' => $this->chatbotCheck(),
            'security' => $this->securityCheck(),
        ];

        $warnings = [];
        foreach ($checks as $key => $check) {
            if ($check['status'] !== 'ok') {
                $warnings[] = ['check' => $key, 'status' => $check['status'], 'message' => $check['message']];
            }
        }

        $overall = 'ok';
        foreach ($checks as $check) {
            if ($check['status'] === 'down') {
                $overall = 'down';
                break;
            }
            if ($check['status'] === 'degraded') {
                $overall = 'degraded';
            }
        }

        return response()->json([
            'success' => true,
            'data' => [
                'status' => $overall,
                'checked_at' => now()->toIso8601String(),
                'checks' => $checks,
                'warnings' => $warnings,
            ],
        ]);
    }

    /** @return array<string, mixed> */
    private function applicationCheck(): array
    {
        return [
            'status' => 'ok',
            'label' => 'خدمة الإدارة (Laravel API)',
            'message' => 'الخدمة تعمل وتستجيب.',
            'details' => [
                'laravel' => app()->version(),
                'php' => PHP_VERSION,
                'environment' => app()->environment(),
                'timezone' => config('app.timezone'),
                'memory_mb' => round(memory_get_usage(true) / 1048576, 1),
            ],
        ];
    }

    /** @return array<string, mixed> */
    private function databaseCheck(): array
    {
        $driver = (string) config('database.default');
        $started = microtime(true);

        try {
            DB::select('select 1');
            $latency = round((microtime(true) - $started) * 1000, 2);
            $status = $latency > 750 ? 'degraded' : 'ok';
            $pendingMigrations = $this->pendingMigrations();

            return [
                'status' => $status,
                'label' => 'قاعدة البيانات',
                'message' => $status === 'ok' ? 'الاتصال سليم.' : 'زمن استجابة قاعدة البيانات مرتفع.',
                'details' => [
                    'driver' => $driver,
                    'latency_ms' => $latency,
                    'pending_migrations' => $pendingMigrations,
                ],
            ];
        } catch (Throwable $exception) {
            return [
                'status' => 'down',
                'label' => 'قاعدة البيانات',
                'message' => 'تعذر الاتصال بقاعدة البيانات: ' . $this->safeMessage($exception),
                'details' => ['driver' => $driver],
            ];
        }
    }

    /** @return array<string, mixed> */
    private function cacheCheck(): array
    {
        $store = (string) config('cache.default');
        $key = 'admin-health:' . now()->timestamp;

        try {
            Cache::put($key, 'ok', 10);
            $value = Cache::get($key);
            Cache::forget($key);

            return [
                'status' => $value === 'ok' ? 'ok' : 'degraded',
                'label' => 'الكاش',
                'message' => $value === 'ok' ? 'الكاش يعمل.' : 'تعذر قراءة القيمة المخزنة.',
                'details' => ['store' => $store],
            ];
        } catch (Throwable $exception) {
            return [
                'status' => 'down',
                'label' => 'الكاش',
                'message' => 'خلل في الكاش: ' . $this->safeMessage($exception),
                'details' => ['store' => $store],
            ];
        }
    }

    /** @return array<string, mixed> */
    private function storageCheck(): array
    {
        $disk = (string) config('filesystems.default', 'local');
        $path = 'health/probe-' . now()->timestamp . '.txt';

        try {
            Storage::disk($disk)->put($path, 'ok');
            $exists = Storage::disk($disk)->exists($path);
            Storage::disk($disk)->delete($path);

            return [
                'status' => $exists ? 'ok' : 'degraded',
                'label' => 'تخزين الملفات',
                'message' => $exists ? 'القراءة والكتابة تعملان.' : 'تمت الكتابة لكن تعذر التحقق من الملف.',
                'details' => ['disk' => $disk],
            ];
        } catch (Throwable $exception) {
            return [
                'status' => 'down',
                'label' => 'تخزين الملفات',
                'message' => 'خلل في التخزين: ' . $this->safeMessage($exception),
                'details' => ['disk' => $disk],
            ];
        }
    }

    /** @return array<string, mixed> */
    private function queueCheck(): array
    {
        $driver = (string) config('queue.default');
        $failed = 0;
        $pending = 0;

        try {
            if (Schema::hasTable('failed_jobs')) {
                $failed = (int) DB::table('failed_jobs')->count();
            }
            if (Schema::hasTable('jobs')) {
                $pending = (int) DB::table('jobs')->count();
            }
        } catch (Throwable) {
            // Tables are optional on some deployments; counts stay at zero.
        }

        $status = 'ok';
        if ($failed > 0) {
            $status = 'degraded';
        }
        if ($driver === 'sync') {
            $status = $status === 'ok' ? 'degraded' : $status;
        }

        return [
            'status' => $status,
            'label' => 'المهام الخلفية (Queue)',
            'message' => $failed > 0
                ? "يوجد {$failed} مهمة فاشلة تحتاج مراجعة."
                : ($driver === 'sync' ? 'الطابور يعمل تزامنياً (sync) — غير مناسب للإنتاج.' : 'لا مهام فاشلة.'),
            'details' => ['driver' => $driver, 'failed_jobs' => $failed, 'pending_jobs' => $pending],
        ];
    }

    /** @return array<string, mixed> */
    private function chatbotCheck(): array
    {
        $baseUrl = (string) config('services.chatbot.url', env('CHATBOT_API_URL', 'http://127.0.0.1:8010'));
        $healthUrl = rtrim($baseUrl, '/') . '/health';
        $started = microtime(true);

        try {
            $response = Http::timeout(2)->acceptJson()->get($healthUrl);
            $latency = round((microtime(true) - $started) * 1000, 2);

            return [
                'status' => $response->successful() ? 'ok' : 'degraded',
                'label' => 'محرك الذكاء الاصطناعي (FastAPI)',
                'message' => $response->successful() ? 'المحرك يستجيب.' : 'المحرك استجاب بحالة ' . $response->status() . '.',
                'details' => ['url' => $baseUrl, 'latency_ms' => $latency, 'http_status' => $response->status()],
            ];
        } catch (Throwable $exception) {
            return [
                'status' => 'degraded',
                'label' => 'محرك الذكاء الاصطناعي (FastAPI)',
                'message' => 'تعذر الوصول إلى المحرك — المساعد الذكي سيكون غير متاح: ' . $this->safeMessage($exception),
                'details' => ['url' => $baseUrl],
            ];
        }
    }

    /** @return array<string, mixed> */
    private function securityCheck(): array
    {
        $issues = [];
        if (app()->environment('production') && config('app.debug') === true) {
            $issues[] = 'وضع التصحيح (debug) مفعّل في الإنتاج.';
        }
        if (blank(config('app.key'))) {
            $issues[] = 'مفتاح التطبيق (APP_KEY) غير مضبوط.';
        }
        if (app()->environment('production') && parse_url((string) config('app.url'), PHP_URL_SCHEME) !== 'https') {
            $issues[] = 'رابط التطبيق في الإنتاج ليس HTTPS.';
        }

        return [
            'status' => $issues === [] ? 'ok' : 'degraded',
            'label' => 'إعدادات الأمان',
            'message' => $issues === [] ? 'الإعدادات الأساسية سليمة.' : implode(' ', $issues),
            'details' => ['issues' => $issues],
        ];
    }

    private function pendingMigrations(): int
    {
        try {
            if (!Schema::hasTable('migrations')) {
                return 0;
            }
            $ran = DB::table('migrations')->pluck('migration')->all();
            $files = glob(database_path('migrations/*.php')) ?: [];
            $names = array_map(static fn (string $file): string => basename($file, '.php'), $files);

            return count(array_diff($names, $ran));
        } catch (Throwable) {
            return 0;
        }
    }

    private function safeMessage(Throwable $exception): string
    {
        $message = $exception->getMessage();
        // Never echo credentials if a DSN sneaks into the driver message.
        $message = preg_replace('/password=[^;\s]+/i', 'password=***', $message) ?? $message;

        return mb_substr($message, 0, 200);
    }
}
