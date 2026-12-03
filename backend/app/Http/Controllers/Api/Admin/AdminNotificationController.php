<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Services\ActivityLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AdminNotificationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = DB::table('admin_notifications')->where(function ($builder) use ($request): void {
            $builder->whereNull('admin_id')->orWhere('admin_id', $request->user()->id);
        });
        $search = trim($request->string('search')->toString());
        if ($search !== '') $query->where(fn ($builder) => $builder->where('title', 'like', '%' . $search . '%')->orWhere('body', 'like', '%' . $search . '%'));
        if ($request->boolean('unread_only')) $query->whereNull('read_at');
        if ($request->filled('type')) $query->where('type', $request->string('type')->toString());
        $perPage = min(max($request->integer('per_page', 20), 1), 100);
        $paginator = $query->latest()->paginate($perPage)->withQueryString();

        return response()->json([
            'success' => true,
            'data' => collect($paginator->items())->map(fn (object $item): array => $this->map($item))->values()->all(),
            'meta' => $this->meta($paginator),
            'stats' => ['total' => $this->scopedQuery($request)->count(), 'unread' => $this->scopedQuery($request)->whereNull('read_at')->count()],
        ]);
    }

    public function read(Request $request, int $notification, ActivityLogger $activityLogger): JsonResponse
    {
        $updated = $this->scopedQuery($request)->where('id', $notification)->update(['read_at' => now(), 'updated_at' => now()]);
        abort_if($updated === 0, 404);
        $activityLogger->record($request, 'admin.notification.read', null, 'تم تعليم إشعار إداري كمقروء.', ['notification_id' => $notification]);
        return response()->json(['success' => true, 'message' => 'تم تعليم الإشعار كمقروء.']);
    }

    public function readAll(Request $request, ActivityLogger $activityLogger): JsonResponse
    {
        $updated = $this->scopedQuery($request)->whereNull('read_at')->update(['read_at' => now(), 'updated_at' => now()]);
        $activityLogger->record($request, 'admin.notifications.read_all', null, 'تم تعليم إشعارات الإدارة كمقروءة.', ['updated' => $updated]);
        return response()->json(['success' => true, 'message' => 'تم تعليم جميع الإشعارات كمقروءة.', 'updated' => $updated]);
    }

    private function scopedQuery(Request $request)
    {
        return DB::table('admin_notifications')->where(function ($builder) use ($request): void {
            $builder->whereNull('admin_id')->orWhere('admin_id', $request->user()->id);
        });
    }

    private function map(object $item): array
    {
        return ['id' => $item->id, 'title' => $item->title, 'body' => $item->body, 'type' => $item->type, 'is_read' => $item->read_at !== null, 'created_at' => $item->created_at, 'complaint_id' => $item->complaint_id, 'reference_type' => $item->complaint_id !== null ? 'complaint' : null, 'reference_id' => $item->complaint_id];
    }

    private function meta($paginator): array
    {
        return ['current_page' => $paginator->currentPage(), 'last_page' => $paginator->lastPage(), 'per_page' => $paginator->perPage(), 'total' => $paginator->total()];
    }
}
