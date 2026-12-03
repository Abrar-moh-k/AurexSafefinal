<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Delivery;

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

class DeliveryChatbotController extends Controller
{
    public function history(Request $request): JsonResponse
    {
        $driver = $request->user()?->deliveryDriver;
        if ($driver === null) {
            return response()->json([
                'success' => true,
                'data' => [
                    'conversation_id' => null,
                    'messages' => [],
                ],
            ]);
        }

        $conversation = ChatbotConversation::query()
            ->with('messages')
            ->whereNotNull('delivery_driver_id')
            ->where('delivery_driver_id', $driver->id)
            ->whereNull('customer_id')
            ->whereNull('vendor_id')
            ->whereNull('admin_id')
            ->latest('updated_at')
            ->first();

        return response()->json([
            'success' => true,
            'data' => [
                'conversation_id' => $conversation?->id,
                'messages' => $conversation?->messages
                    ->map(fn (ChatbotMessage $message): array => $this->messageArray($message))
                    ->values()
                    ->all() ?? [],
            ],
        ]);
    }

    public function store(Request $request, PythonChatbotClient $python, ChatbotTools $tools): JsonResponse
    {
        $payload = $request->validate(['message' => ['required', 'string', 'max:4000']]);
        $driver = $request->user()?->deliveryDriver;
        abort_unless($driver !== null, Response::HTTP_UNPROCESSABLE_ENTITY, 'لا يوجد ملف مندوب مرتبط بالحساب.');

        $conversation = ChatbotConversation::query()->firstOrCreate(
            [
                'delivery_driver_id' => $driver->id,
                'customer_id' => null,
                'vendor_id' => null,
                'admin_id' => null,
            ],
        );

        $text = trim($payload['message']);
        $history = $conversation->messages()
            ->latest('id')
            ->limit(19)
            ->get()
            ->reverse()
            ->map(fn (ChatbotMessage $message): array => [
                'sender' => $message->sender,
                'body' => $message->body,
            ])
            ->push(['sender' => 'delivery', 'body' => $text])
            ->values()
            ->all();

        $analysis = $python->respond([
            'request_id' => (string) Str::uuid(),
            'scope' => 'delivery',
            'locale' => 'ar',
            'message' => $text,
            'conversation' => $history,
            'context' => $tools->deliveryContext($driver->id),
        ]);

        if ($analysis === null) {
            if (!app()->environment('testing') && !(bool) config('services.chatbot_ai.allow_offline_fallback', false)) {
                return response()->json([
                    'success' => false,
                    'message' => 'تعذر الاتصال بخادم المساعد الذكي حاليًا. يرجى التأكد من تشغيل خدمة الذكاء الاصطناعي على المنفذ 8010 والمحاولة مرة أخرى.',
                ], Response::HTTP_SERVICE_UNAVAILABLE);
            }
            $analysis = [
                'reply' => 'أهلًا بك في المساعد الميداني لمندوبي AurexSafe. يمكنني مساعدتك في مهام التوصيل المسندة لك وخطوات تأكيد رمز OTP ومستحقاتك.',
                'intent' => 'general',
                'card_type' => 'text',
                'cards' => [],
                'handoff' => false,
                'confidence' => 0.4,
                'source' => 'deterministic_engine',
            ];
        }

        [$userMessage, $botMessage] = DB::transaction(function () use ($conversation, $text, $analysis): array {
            $userMsg = $conversation->messages()->create([
                'sender' => 'delivery',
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
                'user_message' => $this->messageArray($userMessage),
                'bot_message' => $this->messageArray($botMessage),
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

    private function messageArray(ChatbotMessage $message): array
    {
        $metadata = is_array($message->metadata) ? $message->metadata : [];
        return [
            'id' => $message->id,
            'sender' => $message->sender,
            'body' => $message->body,
            'message_type' => $message->message_type,
            'intent' => $message->intent,
            'confidence' => $message->confidence,
            'handoff' => (bool) $message->handoff,
            'cards' => $metadata['cards'] ?? [],
            'reference_type' => $message->reference_type,
            'reference_id' => $message->reference_id,
            'created_at' => $message->created_at?->toIso8601String(),
        ];
    }
}
