<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

use App\Http\Controllers\Controller;
use App\Http\Requests\Delivery\DeliverySupportRequest;
use App\Http\Resources\DeliverySupportTicketResource;
use App\Models\Delivery;
use App\Models\DeliveryDriver;
use App\Models\DeliverySupportTicket;
use App\Services\Delivery\DeliveryNotificationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

class DeliverySupportController extends Controller
{
    public const CATEGORIES = DeliverySupportRequest::CATEGORIES;

    public function __construct(private readonly DeliveryNotificationService $notifications) {}

    public function index(Request $request): JsonResponse
    {
        $driver = $this->driver($request);

        $query = DeliverySupportTicket::query()
            ->where('delivery_driver_id', $driver->id)
            ->latest();

        if ($request->filled('status')) {
            $query->where('status', $request->string('status')->toString());
        }

        $page = $query->paginate(min(max($request->integer('per_page', 20), 1), 50));

        return response()->json([
            'success' => true,
            'data' => array_map(static fn (DeliverySupportTicket $ticket): array => self::payload($ticket), $page->items()),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
                'open' => DeliverySupportTicket::query()->where('delivery_driver_id', $driver->id)->whereIn('status', ['open', 'in_progress'])->count(),
            ],
        ]);
    }

    public function store(DeliverySupportRequest $request): JsonResponse
    {
        $driver = $this->driver($request);
        $data = $request->validated();

        if (!empty($data['delivery_id'])) {
            $owns = Delivery::query()
                ->whereKey($data['delivery_id'])
                ->where('delivery_driver_id', $driver->id)
                ->exists();
            abort_unless($owns, Response::HTTP_FORBIDDEN, 'لا يمكنك ربط تذكرة بتوصيلة ليست لك.');
        }

        $attachmentPath = $request->hasFile('attachment')
            ? $request->file('attachment')->store('delivery/support/' . $driver->id, 'public')
            : null;

        $ticket = DB::transaction(function () use ($driver, $data, $request, $attachmentPath): DeliverySupportTicket {
            $ticket = DeliverySupportTicket::create([
                'delivery_driver_id' => $driver->id,
                'delivery_id' => $data['delivery_id'] ?? null,
                'ticket_number' => 'DT-' . now()->format('Ymd') . '-' . Str::upper(Str::random(4)),
                'category' => $data['category'],
                'subject' => $data['subject'],
                'description' => $data['description'],
                'priority' => $data['priority'] ?? 'normal',
                'status' => 'open',
            ]);

            if ($attachmentPath !== null) {
                $ticket->messages()->create([
                    'sender_id' => $request->user()->id,
                    'sender_type' => 'driver',
                    'message' => 'مرفق البلاغ',
                    'attachment_path' => $attachmentPath,
                ]);
            }

            $this->notifications->notifyAdmins(
                'delivery_support',
                'تذكرة دعم من مندوب',
                "تذكرة {$ticket->ticket_number}: {$ticket->subject}",
                'delivery_support_ticket',
                $ticket->id,
            );

            return $ticket;
        });

        return response()->json([
            'success' => true,
            'message' => 'تم إنشاء التذكرة وسيتم الرد عليك من فريق الدعم.',
            'data' => self::payload($ticket->fresh()->load('messages'), true),
        ], Response::HTTP_CREATED);
    }

    public function show(Request $request, int $ticket): JsonResponse
    {
        $driver = $this->driver($request);
        $model = $this->findOwned($driver, $ticket);

        return response()->json([
            'success' => true,
            'data' => self::payload($model, true),
        ]);
    }

    public function storeMessage(Request $request, int $ticket): JsonResponse
    {
        $driver = $this->driver($request);
        $model = $this->findOwned($driver, $ticket);

        if ($model->status === 'closed') {
            return response()->json([
                'success' => false,
                'message' => 'التذكرة مغلقة. افتح تذكرة جديدة للمتابعة.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $data = $request->validate([
            'message' => ['required', 'string', 'min:1', 'max:4000'],
            'attachment' => ['nullable', 'file', 'mimes:jpg,jpeg,png,pdf,webp', 'max:5120'],
        ]);

        $attachmentPath = $request->hasFile('attachment')
            ? $request->file('attachment')->store('delivery/support/' . $driver->id, 'public')
            : null;

        $message = $model->messages()->create([
            'sender_id' => $request->user()->id,
            'sender_type' => 'driver',
            'message' => $data['message'],
            'attachment_path' => $attachmentPath,
        ]);

        if ($model->status === 'resolved') {
            $model->update(['status' => 'in_progress', 'resolved_at' => null]);
        }

        return response()->json([
            'success' => true,
            'message' => 'تم إرسال ردك.',
            'data' => [
                'id' => $message->id,
                'sender_type' => $message->sender_type,
                'message' => $message->message,
                'attachment_url' => $message->attachment_path !== null ? url('storage/' . ltrim((string) $message->attachment_path, '/')) : null,
                'created_at' => $message->created_at?->toIso8601String(),
            ],
        ], Response::HTTP_CREATED);
    }

    private function findOwned(DeliveryDriver $driver, int $id): DeliverySupportTicket
    {
        return DeliverySupportTicket::query()
            ->with('messages')
            ->where('delivery_driver_id', $driver->id)
            ->findOrFail($id);
    }

    private function driver(Request $request): DeliveryDriver
    {
        $driver = $request->user()->deliveryDriver;
        abort_if($driver === null, Response::HTTP_FORBIDDEN, 'حساب المندوب غير مكتمل.');

        return $driver;
    }

    public static function payload(DeliverySupportTicket $ticket, bool $withMessages = false): array
    {
        return (new DeliverySupportTicketResource($ticket, $withMessages))->resolve();
    }
}
