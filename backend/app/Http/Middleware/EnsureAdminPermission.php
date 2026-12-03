<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureAdminPermission
{
    public function handle(Request $request, Closure $next, string ...$permissions): Response
    {
        $user = $request->user();
        if ($user === null || !$user->isAdmin()) {
            return response()->json(['success' => false, 'message' => 'Admin access is required.'], Response::HTTP_FORBIDDEN);
        }

        foreach ($permissions as $permission) {
            if ($user->hasAdminPermission($permission)) return $next($request);
        }

        return response()->json(['success' => false, 'message' => 'You do not have the required admin permission.'], Response::HTTP_FORBIDDEN);
    }
}
