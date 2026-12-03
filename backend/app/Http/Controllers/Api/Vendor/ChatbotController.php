<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Vendor;

use App\Http\Controllers\Controller;
use App\Models\ChatbotConversation;
use App\Models\ChatbotMessage;
use App\Services\ChatbotTools;
use App\Services\PythonChatbotClient;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

class ChatbotController extends Controller
{
    public function history(Request $request): JsonResponse
    {
        $vendor = $request->user()->vendor;
        if ($vendor === null) {
            return response()->json([
                'success' => false,
                'message' => 'لا يوجد متجر مرتبط بالحساب.',
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $conversation = ChatbotConversation::query()
            ->with('messages')
            ->whereNotNull('vendor_id')
            ->where('vendor_id', $vendor->id)
            ->whereNull('customer_id')
            ->whereNull('admin_id')
            ->whereNull('delivery_driver_id')
            ->latest('updated_at')
            ->first();

        return response()->json([
            'success' => true,
            'data' => [
                'conversation_id' => $conversation?->id,
                'messages' => $conversation?->messages
                    ->map(fn (ChatbotMessage $m): array => $this->message($m))
                    ->values()
                    ->all() ?? [],
            ],
        ]);
    }

    public function store(Request $request, PythonChatbotClient $python, ChatbotTools $tools): JsonResponse
    {
        $data = $request->validate(['message' => ['required', 'string', 'max:4000']]);
        $vendor = $request->user()->vendor;
        abort_unless($vendor !== null, Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يوجد متجر مرتبط بالحساب.');

        $conversation = ChatbotConversation::query()->firstOrCreate(
            [
                'vendor_id' => $vendor->id,
                'customer_id' => null,
                'admin_id' => null,
                'delivery_driver_id' => null,
            ],
        );

        $text = trim($data['message']);
        $history = $conversation->messages()
            ->latest('id')
            ->limit(19)
            ->get()
            ->reverse()
            ->map(fn (ChatbotMessage $m): array => ['sender' => $m->sender, 'body' => $m->body])
            ->push(['sender' => 'vendor', 'body' => $text])
            ->values()
            ->all();

        $analysis = $python->respond([
            'request_id' => (string) Str::uuid(),
            'scope' => 'vendor',
            'locale' => 'ar',
            'message' => $text,
            'conversation' => $history,
            'context' => $tools->vendorContext($vendor->id, $text),
        ]);

        if ($analysis === null) {
            if (!app()->environment('testing') && !(bool) config('services.chatbot_ai.allow_offline_fallback', false)) {
                return response()->json([
                    'success' => false,
                    'message' => 'تعذر الاتصال بخادم المساعد الذكي حاليًا. يرجى التأكد من تشغيل خدمة الذكاء الاصطناعي على المنفذ 8010 والمحاولة مرة أخرى.',
                ], Response::HTTP_SERVICE_UNAVAILABLE);
            }
            $analysis = [
                'reply' => 'يمكنني مساعدتك في إدارة المنتجات والخدمات والطلبات ومتابعة حالتها.',
                'intent' => 'general',
                'cards' => [],
                'card_type' => 'text',
                'handoff' => false,
                'confidence' => 0.3,
                'source' => 'deterministic_engine',
            ];
        }

        [$user, $bot] = DB::transaction(function () use ($conversation, $text, $analysis): array {
            $userMsg = $conversation->messages()->create([
                'sender' => 'vendor',
                'body' => $text,
                'message_type' => 'text',
            ]);
            $cards = is_array($analysis['cards'] ?? null) ? array_values($analysis['cards']) : [];
            $first = $cards[0] ?? null;

            $botMsg = $conversation->messages()->create([
                'sender' => 'bot',
                'body' => (string) ($analysis['reply'] ?? ''),
                'message_type' => (string) ($analysis['card_type'] ?? 'text'),
                'intent' => $analysis['intent'] ?? null,
                'confidence' => $analysis['confidence'] ?? null,
                'handoff' => (bool) ($analysis['handoff'] ?? false),
                'metadata' => ['cards' => $cards],
                'reference_type' => is_array($first) ? ($first['type'] ?? null) : null,
                'reference_id' => is_array($first) && isset($first['id']) ? (int) $first['id'] : null,
            ]);
            $conversation->touch();
            return [$userMsg, $botMsg];
        });

        return response()->json([
            'success' => true,
            'data' => [
                'conversation_id' => $conversation->id,
                'user_message' => $this->message($user),
                'bot_message' => $this->message($bot),
                'reply' => $analysis['reply'] ?? '',
                'cards' => $analysis['cards'] ?? [],
                'card_type' => $analysis['card_type'] ?? 'text',
                'intent' => $analysis['intent'] ?? 'general',
                'handoff' => (bool) ($analysis['handoff'] ?? false),
                'confidence' => (float) ($analysis['confidence'] ?? 0),
                'source' => $analysis['source'] ?? 'deterministic_engine',
            ],
        ], Response::HTTP_CREATED);
    }

    private function message(ChatbotMessage $m): array
    {
        $metadata = is_array($m->metadata) ? $m->metadata : [];

        return [
            'id' => $m->id,
            'sender' => $m->sender,
            'body' => $m->body,
            'message_type' => $m->message_type,
            'intent' => $m->intent,
            'confidence' => $m->confidence,
            'handoff' => (bool) $m->handoff,
            'cards' => $metadata['cards'] ?? [],
            'reference_type' => $m->reference_type,
            'reference_id' => $m->reference_id,
            'created_at' => $m->created_at?->toIso8601String(),
        ];
    }
}
