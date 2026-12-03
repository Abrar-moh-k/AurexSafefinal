<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class MetaController extends Controller
{
    public function unreadNotifications(Request $request): JsonResponse
    {
        $count = DB::table('customer_notifications')
            ->where('customer_id', $request->user()->id)
            ->whereNull('read_at')
            ->count();

        return response()->json([
            'success' => true,
            'count' => (int) $count,
        ]);
    }

    public function unreadChats(Request $request): JsonResponse
    {
        $count = DB::table('chat_threads')
            ->where('customer_id', $request->user()->id)
            ->sum('unread_count');

        return response()->json([
            'success' => true,
            'count' => (int) $count,
        ]);
    }
}
