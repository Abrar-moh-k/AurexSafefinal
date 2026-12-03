<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Admin;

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

class AdminChatbotController extends Controller
{
    public function history(Request $request): JsonResponse
    {
        $conversation = ChatbotConversation::query()
            ->with('messages')
            ->whereNotNull('admin_id')
            ->where('admin_id', $request->user()->id)
            ->whereNull('customer_id')
            ->whereNull('vendor_id')
            ->whereNull('delivery_driver_id')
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
        $conversation = ChatbotConversation::query()->firstOrCreate(
            [
                'admin_id' => $request->user()->id,
                'customer_id' => null,
                'vendor_id' => null,
                'delivery_driver_id' => null,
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
            ->push(['sender' => 'admin', 'body' => $text])
            ->values()
            ->all();

        $analysis = $python->respond([
            'request_id' => (string) Str::uuid(),
            'scope' => 'admin',
            'locale' => 'ar',
            'message' => $text,
            'conversation' => $history,
            'context' => $tools->adminContext($text),
        ]);

        if ($analysis === null) {
            if (!app()->environment('testing') && !(bool) config('services.chatbot_ai.allow_offline_fallback', false)) {
                return response()->json([
                    'success' => false,
                    'message' => 'تعذر الاتصال بخادم المساعد الذكي حاليًا. يرجى التأكد من تشغيل خدمة الذكاء الاصطناعي على المنفذ 8010 والمحاولة مرة أخرى.',
                ], Response::HTTP_SERVICE_UNAVAILABLE);
            }
            $analysis = $this->fallbackAnswer();
        }

        [$userMessage, $botMessage] = DB::transaction(function () use ($conversation, $text, $analysis): array {
            $userMsg = $conversation->messages()->create([
                'sender' => 'admin',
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

    private function fallbackAnswer(): array
    {
        return [
            'reply' => 'أستطيع مساعدتك في قراءة مؤشرات المنصة والكتالوج والطلبات والدعم. لا أنفذ تغييرات حساسة مباشرة.',
            'intent' => 'general',
            'card_type' => 'text',
            'cards' => [],
            'handoff' => false,
            'confidence' => 0.3,
            'source' => 'deterministic_engine',
        ];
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
