<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class NotificationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $customerId = (int) $request->user()->id;
        $onlyUnread = $request->boolean('unread');

        $query = DB::table('customer_notifications')->where('customer_id', $customerId);
        if ($onlyUnread) {
            $query->whereNull('read_at');
        }

        $items = $query->latest()->paginate(min(max($request->integer('per_page', 30), 1), 60));

        return response()->json([
            'success' => true,
            'data' => collect($items->items())->map(fn (object $item): array => $this->map($item))->values()->all(),
            'meta' => [
                'current_page' => $items->currentPage(),
                'last_page' => $items->lastPage(),
                'per_page' => $items->perPage(),
                'total' => $items->total(),
                'filter' => $onlyUnread ? 'unread' : 'all',
                'unread_count' => DB::table('customer_notifications')
                    ->where('customer_id', $customerId)
                    ->whereNull('read_at')
                    ->count(),
            ],
        ]);
    }

    public function read(Request $request, int $notification): JsonResponse
    {
        $updated = DB::table('customer_notifications')->where('id', $notification)->where('customer_id', $request->user()->id)->update(['read_at' => now(), 'updated_at' => now()]);
        abort_if($updated === 0, 404);
        return response()->json(['success' => true, 'message' => 'Notification marked as read.']);
    }

    public function readAll(Request $request): JsonResponse
    {
        DB::table('customer_notifications')->where('customer_id', $request->user()->id)->whereNull('read_at')->update(['read_at' => now(), 'updated_at' => now()]);
        return response()->json(['success' => true, 'message' => 'All notifications marked as read.']);
    }

    public function destroy(Request $request, int $notification): JsonResponse
    {
        $deleted = DB::table('customer_notifications')->where('id', $notification)->where('customer_id', $request->user()->id)->delete();
        abort_if($deleted === 0, 404);
        return response()->json(['success' => true, 'message' => 'Notification deleted.']);
    }

    public function destroyAll(Request $request): JsonResponse
    {
        DB::table('customer_notifications')->where('customer_id', $request->user()->id)->delete();
        return response()->json(['success' => true, 'message' => 'All notifications deleted.']);
    }

    private function map(object $item): array
    {
        $referenceType = $item->reference_type;
        $referenceId = $item->reference_id;
        if ($referenceType === null && $item->order_id !== null) {
            $referenceType = 'order';
            $referenceId = $item->order_id;
        } elseif ($referenceType === null && $item->service_request_id !== null) {
            $referenceType = 'service_request';
            $referenceId = $item->service_request_id;
        }
        return [
            'id' => $item->id,
            'title' => $item->title,
            'body' => $item->body,
            'type' => $item->type,
            'is_read' => $item->read_at !== null,
            'created_at' => $item->created_at,
            'reference_type' => $referenceType,
            'reference_id' => $referenceId,
        ];
    }
}
