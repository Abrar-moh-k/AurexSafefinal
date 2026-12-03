<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureVendorOnboardingAccess
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if ($user === null || $user->role !== 'vendor' || $user->vendor === null) {
            return response()->json([
                'success' => false,
                'message' => 'صلاحية الوصول مقتصرة على حسابات التجار.',
            ], Response::HTTP_FORBIDDEN);
        }

        return $next($request);
    }
}
