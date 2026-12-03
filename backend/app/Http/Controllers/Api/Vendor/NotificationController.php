<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class NotificationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $vendorId = (int) $request->user()->vendor?->id;
        abort_unless($vendorId > 0, 422, 'لا يوجد متجر مرتبط بالحساب.');
        $query = DB::table('vendor_notifications')->where('vendor_id', $vendorId)->latest('created_at');
        if ($request->boolean('unread_only')) $query->whereNull('read_at');
        $page = $query->paginate(min($request->integer('per_page', 20), 50));
        return response()->json(['success' => true, 'data' => $page->items(), 'meta' => ['current_page' => $page->currentPage(), 'last_page' => $page->lastPage(), 'per_page' => $page->perPage(), 'total' => $page->total()], 'stats' => ['unread' => DB::table('vendor_notifications')->where('vendor_id', $vendorId)->whereNull('read_at')->count()]]);
    }

    public function unreadCount(Request $request): JsonResponse
    {
        $vendorId = (int) $request->user()->vendor?->id;
        abort_unless($vendorId > 0, 422, 'لا يوجد متجر مرتبط بالحساب.');
        return response()->json(['success' => true, 'data' => ['unread' => DB::table('vendor_notifications')->where('vendor_id', $vendorId)->whereNull('read_at')->count()]]);
    }

    public function read(Request $request, int $notification): JsonResponse
    {
        $vendorId = (int) $request->user()->vendor?->id;
        $updated = DB::table('vendor_notifications')->where('id', $notification)->where('vendor_id', $vendorId)->update(['read_at' => now(), 'updated_at' => now()]);
        abort_unless($updated > 0, 404, 'الإشعار غير موجود.');
        return response()->json(['success' => true, 'message' => 'تم تحديد الإشعار كمقروء.']);
    }

    public function readAll(Request $request): JsonResponse
    {
        $vendorId = (int) $request->user()->vendor?->id;
        abort_unless($vendorId > 0, 422, 'لا يوجد متجر مرتبط بالحساب.');
        DB::table('vendor_notifications')->where('vendor_id', $vendorId)->whereNull('read_at')->update(['read_at' => now(), 'updated_at' => now()]);
        return response()->json(['success' => true, 'message' => 'تم تحديد الإشعارات كمقروءة.']);
    }
}
