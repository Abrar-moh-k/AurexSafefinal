<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\AdminChatResource;
use App\Models\ChatThread;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AdminChatController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = ChatThread::query()->with(['customer', 'vendor.user', 'order', 'serviceRequest'])->withCount('messages');
        $this->filter($request, $query);
        $perPage = min(max($request->integer('per_page', 15), 1), 100);
        $paginator = $query->latest('last_message_at')->latest('id')->paginate($perPage)->withQueryString();

        return response()->json([
            'success' => true,
            'data' => AdminChatResource::collection($paginator->items())->resolve(),
            'meta' => $this->meta($paginator),
            'stats' => $this->stats(),
        ]);
    }

    public function show(ChatThread $chatThread): JsonResponse
    {
        $thread = $chatThread->load(['customer', 'vendor.user', 'order', 'serviceRequest', 'messages']);
        $thread->setRelation('messages', $thread->messages->sortBy('sent_at')->values());
        return response()->json([
            'success' => true,
            'data' => (new AdminChatResource($thread))->resolve(),
        ]);
    }

    private function filter(Request $request, $query): void
    {
        $search = trim($request->string('search')->toString());
        if ($search !== '') {
            $query->where(static function ($builder) use ($search): void {
                $builder->where('last_message_preview', 'like', '%' . $search . '%')
                    ->orWhereHas('customer', static function ($customer) use ($search): void {
                        $customer->where('name', 'like', '%' . $search . '%')->orWhere('email', 'like', '%' . $search . '%')->orWhere('phone', 'like', '%' . $search . '%');
                    })
                    ->orWhereHas('vendor', static fn ($vendor) => $vendor->where('store_name', 'like', '%' . $search . '%'))
                    ->orWhereHas('order', static fn ($order) => $order->where('order_number', 'like', '%' . $search . '%'))
                    ->orWhereHas('serviceRequest', static fn ($service) => $service->where('request_number', 'like', '%' . $search . '%'));
            });
        }
        if ($request->boolean('unread_only')) $query->where('unread_count', '>', 0);
        if ($request->filled('vendor_id')) $query->where('vendor_id', $request->integer('vendor_id'));
    }

    private function stats(): array
    {
        return [
            'total' => ChatThread::query()->count(),
            'unread_threads' => ChatThread::query()->where('unread_count', '>', 0)->count(),
            'messages' => DB::table('messages')->count(),
            'messages_today' => DB::table('messages')->whereDate('sent_at', today())->count(),
        ];
    }

    private function meta($paginator): array
    {
        return ['current_page' => $paginator->currentPage(), 'last_page' => $paginator->lastPage(), 'per_page' => $paginator->perPage(), 'total' => $paginator->total()];
    }
}
