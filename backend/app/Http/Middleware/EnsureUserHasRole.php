<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureUserHasRole
{
    public function handle(Request $request, Closure $next, string ...$roles): Response
    {
        $user = $request->user();

        if ($user === null || !in_array($user->role, $roles, true)) {
            return response()->json([
                'success' => false,
                'message' => 'You do not have permission to access this resource.',
            ], Response::HTTP_FORBIDDEN);
        }

        if (method_exists($user, 'isActive') && !$user->isActive()) {
            return response()->json([
                'success' => false,
                'message' => 'This account is currently inactive or suspended.',
                'account_status' => $user->status,
            ], Response::HTTP_FORBIDDEN);
        }

        return $next($request);
    }
}
