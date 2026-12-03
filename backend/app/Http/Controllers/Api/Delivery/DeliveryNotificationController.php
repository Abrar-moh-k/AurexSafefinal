<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Resources\DeliveryNotificationResource;
use App\Models\DeliveryDriver;
use App\Models\DeliveryNotification;
use App\Services\Delivery\DeliveryNotificationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class DeliveryNotificationController extends Controller
{
    public function __construct(private readonly DeliveryNotificationService $notifications) {}

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $query = DeliveryNotification::query()
            ->where('delivery_driver_id', $driver->id)
            ->latest();

        if ($request->boolean('unread_only')) {
            $query->whereNull('read_at');
        }

        if ($request->filled('type')) {
            $query->where('type', $request->string('type')->toString());
        }

        $page = $query->paginate(min(max($request->integer('per_page', 20), 1), 50));

        return response()->json([
            'success' => true,
            'data' => DeliveryNotificationResource::collection($page->items())->resolve(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
                'unread' => $this->notifications->unreadCount($driver),
            ],
        ]);
    }

    public function unreadCount(Request $request): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => ['unread' => $this->notifications->unreadCount($this->driver($request))],
        ]);
    }

    public function read(Request $request, int $notification): JsonResponse
    {
        $driver = $this->driver($request);
        $model = DeliveryNotification::query()
            ->where('delivery_driver_id', $driver->id)
            ->findOrFail($notification);

        if ($model->read_at === null) {
            $model->update(['read_at' => now()]);
        }

        return response()->json([
            'success' => true,
            'data' => self::payload($model->fresh()),
        ]);
    }

    public function readAll(Request $request): JsonResponse
    {
        $driver = $this->driver($request);
        $updated = DeliveryNotification::query()
            ->where('delivery_driver_id', $driver->id)
            ->whereNull('read_at')
            ->update(['read_at' => now()]);

        return response()->json([
            'success' => true,
            'message' => 'تم تعليم جميع الإشعارات كمقروءة.',
            'data' => ['updated' => $updated, 'unread' => 0],
        ]);
    }

    public function destroy(Request $request, int $notification): JsonResponse
    {
        $driver = $this->driver($request);
        $model = DeliveryNotification::query()
            ->where('delivery_driver_id', $driver->id)
            ->findOrFail($notification);
        $model->delete();

        return response()->json(['success' => true, 'message' => 'تم حذف الإشعار.']);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = $request->user()->deliveryDriver;
        abort_if($driver === null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير مكتمل.');

        return $driver;
    }

    public static function payload(DeliveryNotification $notification): array
    {
        return (new DeliveryNotificationResource($notification))->resolve();
    }
}
