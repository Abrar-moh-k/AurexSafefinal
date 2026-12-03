<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliveryLocationLog;
use App\Models\DeliverySafetyIncident;
use App\Services\Delivery\DeliveryNotificationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class DeliverySafetyController extends Controller
{
    public const INCIDENT_TYPES = ['accident', 'harassment', 'theft', 'unsafe_customer', 'unsafe_location', 'vehicle_breakdown', 'other'];

    public function __construct(private readonly DeliveryNotificationService $notifications) {}

    public function incidents(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $incidents = DeliverySafetyIncident::query()
            ->where('delivery_driver_id', $driver->id)
            ->latest()
            ->paginate(min(max($request->integer('per_page', 20), 1), 50));

        return response()->json([
            'success' => true,
            'data' => array_map(static fn (DeliverySafetyIncident $incident): array => self::payload($incident), $incidents->items()),
            'meta' => [
                'current_page' => $incidents->currentPage(),
                'last_page' => $incidents->lastPage(),
                'total' => $incidents->total(),
                'open' => DeliverySafetyIncident::query()
                    ->where('delivery_driver_id', $driver->id)
                    ->whereIn('status', ['open', 'investigating'])
                    ->count(),
            ],
        ]);
    }

    public function storeIncident(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $data = $request->validate([
            'incident_type' => ['required', 'string', 'in:' . implode(',', self::INCIDENT_TYPES)],
            'description' => ['nullable', 'string', 'max:2000'],
            'delivery_id' => ['nullable', 'integer', 'exists:deliveries,id'],
            'latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'longitude' => ['nullable', 'numeric', 'between:-180,180'],
            'file' => ['nullable', 'file', 'mimes:jpg,jpeg,png,pdf,webp', 'max:5120'],
        ]);

        if (!empty($data['delivery_id'])) {
            $owns = Delivery::query()
                ->whereKey($data['delivery_id'])
                ->where('delivery_driver_id', $driver->id)
                ->exists();
            abort_unless($owns, Response::HTTP_FORBIDDEN, 'لا يمكنك ربط بلاغ بتوصيلة ليست لك.');
        }

        $path = null;
        if ($request->hasFile('file')) {
            $path = $request->file('file')->store('delivery/incidents/' . $driver->id, 'public');
        }

        $incident = DeliverySafetyIncident::create([
            'delivery_driver_id' => $driver->id,
            'delivery_id' => $data['delivery_id'] ?? null,
            'incident_type' => $data['incident_type'],
            'description' => $data['description'] ?? null,
            'latitude' => $data['latitude'] ?? null,
            'longitude' => $data['longitude'] ?? null,
            'attachment_path' => $path,
            'status' => 'open',
        ]);

        $this->notifications->notifyAdmins(
            'delivery_safety',
            'بلاغ أمان عاجل من مندوب',
            "بلاغ {$incident->incident_type} من المندوب {$request->user()->name}.",
            'delivery_safety_incident',
            $incident->id,
        );

        $this->notifications->notifyDriver(
            $driver,
            'safety',
            'تم استلام بلاغك',
            'فريق الأمان سيتواصل معك في أسرع وقت. إن كنت في خطر مباشر اتصل بالجهات المحلية.',
            'delivery_safety_incident',
            $incident->id,
        );

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال البلاغ لفريق الأمان.',
            'data' => self::payload($incident),
        ], Response::HTTP_CREATED);
    }

    /**
     * Share the live position while on an active task. The row is written to
     * the audit log so an incident can be reconstructed later.
     */
    public function shareLocation(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $data = $request->validate([
            'latitude' => ['required', 'numeric', 'between:-90,90'],
            'longitude' => ['required', 'numeric', 'between:-180,180'],
            'delivery_id' => ['nullable', 'integer', 'exists:deliveries,id'],
        ]);

        if (!empty($data['delivery_id'])) {
            $owns = Delivery::query()
                ->whereKey($data['delivery_id'])
                ->where('delivery_driver_id', $driver->id)
                ->exists();
            abort_unless($owns, Response::HTTP_FORBIDDEN, 'لا يمكنك مشاركة موقعك لتوصيلة ليست لك.');
        }

        DeliveryLocationLog::create([
            'delivery_driver_id' => $driver->id,
            'delivery_id' => $data['delivery_id'] ?? null,
            'latitude' => $data['latitude'],
            'longitude' => $data['longitude'],
            'recorded_at' => now(),
        ]);

        return response()->json([
            'success' => true,
            'message' => 'تمت مشاركة موقعك مع فريق الأمان والدعم.',
            'data' => [
                'shared_at' => now()->toIso8601String(),
                'delivery_id' => $data['delivery_id'] ?? null,
            ],
        ]);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = $request->user()->deliveryDriver;
        abort_if($driver === null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير مكتمل.');

        return $driver;
    }

    public static function payload(DeliverySafetyIncident $incident): array
    {
        return [
            'id' => $incident->id,
            'incident_type' => $incident->incident_type,
            'incident_type_label' => match ($incident->incident_type) {
                'accident' => 'حادث مروري',
                'harassment' => 'تحرش أو تهديد',
                'theft' => 'سرقة',
                'unsafe_customer' => 'عميل غير آمن',
                'unsafe_location' => 'موقع غير آمن',
                'vehicle_breakdown' => 'عطل في المركبة',
                default => 'أخرى',
            },
            'description' => $incident->description,
            'latitude' => $incident->latitude !== null ? (float) $incident->latitude : null,
            'longitude' => $incident->longitude !== null ? (float) $incident->longitude : null,
            'delivery_id' => $incident->delivery_id,
            'has_attachment' => $incident->attachment_path !== null,
            'status' => $incident->status,
            'created_at' => $incident->created_at?->toIso8601String(),
        ];
    }
}
