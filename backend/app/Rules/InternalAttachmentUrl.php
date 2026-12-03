<?php

declare(strict_types=1);

namespace App\Rules;

use Closure;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Support\Facades\Storage;

final class InternalAttachmentUrl implements ValidationRule
{
    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        if (!is_string($value) || trim($value) === '') {
            return;
        }

        $candidate = parse_url($value);
        $base = parse_url(Storage::disk('public')->url(''));
        $candidateHost = strtolower((string) ($candidate['host'] ?? ''));
        $configuredAppHost = strtolower((string) parse_url((string) config('app.url'), PHP_URL_HOST));
        $baseHost = strtolower((string) ($base['host'] ?? $configuredAppHost));
        $candidatePath = (string) ($candidate['path'] ?? '');
        $basePath = rtrim((string) ($base['path'] ?? '/storage'), '/');

        $hostMatches = $candidateHost !== '' && ($baseHost === '' || $candidateHost === $baseHost);
        $pathMatches = str_starts_with($candidatePath, $basePath . '/');

        if (!$hostMatches || !$pathMatches) {
            $fail('يجب أن يكون رابط المرفق من مساحة التخزين المعتمدة للتطبيق.');
        }
    }
}
