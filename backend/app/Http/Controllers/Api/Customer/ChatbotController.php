<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Customer;

use App\Http\Controllers\Controller;
use App\Models\ChatbotConversation;
use App\Models\ChatbotMessage;
use App\Models\Faq;
use App\Models\Product;
use App\Models\Service;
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
        $conversation = ChatbotConversation::query()
            ->with('messages')
            ->whereNotNull('customer_id')
            ->where('customer_id', $request->user()->id)
            ->whereNull('vendor_id')
            ->whereNull('admin_id')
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
                'customer_id' => $request->user()->id,
                'vendor_id' => null,
                'admin_id' => null,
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
            ->push(['sender' => 'customer', 'body' => $text])
            ->values()
            ->all();

        $requestId = (string) Str::uuid();
        $analysis = $python->respond([
            'request_id' => $requestId,
            'scope' => 'customer',
            'locale' => 'ar',
            'message' => $text,
            'conversation' => $history,
            'context' => $tools->customerContext($request->user()->id, $text),
        ]);

        if ($analysis === null) {
            if (!app()->environment('testing') && !(bool) config('services.chatbot_ai.allow_offline_fallback', false)) {
                return response()->json([
                    'success' => false,
                    'message' => 'تعذر الاتصال بخادم المساعد الذكي حاليًا. يرجى التأكد من تشغيل خدمة الذكاء الاصطناعي على المنفذ 8010 والمحاولة مرة أخرى.',
                ], Response::HTTP_SERVICE_UNAVAILABLE);
            }
            $analysis = $this->fallbackAnswer($text);
        }

        $analysis = $tools->applyCustomerReadTool($request->user()->id, $text, $analysis);

        [$userMessage, $botMessage] = DB::transaction(function () use ($conversation, $text, $analysis): array {
            $userMsg = $conversation->messages()->create([
                'sender' => 'customer',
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
                'reply' => $analysis['reply'],
                'cards' => $analysis['cards'] ?? [],
                'card_type' => $analysis['card_type'] ?? 'text',
                'intent' => $analysis['intent'] ?? 'general',
                'handoff' => (bool) ($analysis['handoff'] ?? false),
                'confidence' => (float) ($analysis['confidence'] ?? 0),
                'source' => $analysis['source'] ?? 'deterministic_engine',
            ],
        ], Response::HTTP_CREATED);
    }

    private function fallbackAnswer(string $text): array
    {
        $normalized = mb_strtolower($text);
        if ($this->containsAny($normalized, ['كاميرا', 'منتج', 'جهاز', 'إنذار', 'انذار'])) {
            $products = Product::query()->with('vendor')->where('status', 'approved')->latest()->limit(3)->get();
            return [
                'reply' => 'وجدت لك منتجات مناسبة. اختر منتجًا لعرض التفاصيل.',
                'intent' => 'product_search',
                'card_type' => 'product',
                'cards' => $products->map(fn (Product $item): array => $this->productCard($item))->values()->all(),
                'handoff' => false,
                'confidence' => 0.55,
                'source' => 'deterministic_engine',
            ];
        }
        if ($this->containsAny($normalized, ['تركيب', 'خدمة', 'صيانة', 'فحص', 'مراقبة'])) {
            $services = Service::query()->with('vendor')->where('status', 'approved')->where('availability_status', '!=', 'unavailable')->latest()->limit(3)->get();
            return [
                'reply' => 'وجدت لك خدمات مناسبة. يمكنك فتح التفاصيل ثم إرسال طلب مستقل.',
                'intent' => 'service_search',
                'card_type' => 'service',
                'cards' => $services->map(fn (Service $item): array => $this->serviceCard($item))->values()->all(),
                'handoff' => false,
                'confidence' => 0.55,
                'source' => 'deterministic_engine',
            ];
        }
        if ($this->containsAny($normalized, ['كلمة المرور', 'نسيت', 'استرجاع'])) {
            $faq = Faq::query()->where('status', 'active')->where('question', 'like', '%كلمة%')->first();
            return [
                'reply' => $faq?->answer ?? 'يمكنك استخدام خيار نسيت كلمة المرور من شاشة تسجيل الدخول.',
                'intent' => 'faq',
                'card_type' => 'text',
                'cards' => [],
                'handoff' => false,
                'confidence' => 0.55,
                'source' => 'deterministic_engine',
            ];
        }
        if ($this->containsAny($normalized, ['تاجر', 'دعم', 'شكوى'])) {
            return [
                'reply' => 'سأوجهك إلى محادثة مباشرة مع فريق الدعم لمساعدتك بشكل أفضل.',
                'intent' => 'human_handoff',
                'card_type' => 'text',
                'cards' => [],
                'handoff' => true,
                'confidence' => 0.55,
                'source' => 'deterministic_engine',
            ];
        }
        return [
            'reply' => 'أستطيع مساعدتك في البحث عن منتج أو خدمة، متابعة طلب، أو الإجابة عن الأسئلة الشائعة. ماذا تحتاج؟',
            'intent' => 'general',
            'card_type' => 'text',
            'cards' => [],
            'handoff' => false,
            'confidence' => 0.4,
            'source' => 'deterministic_engine',
        ];
    }

    private function containsAny(string $text, array $terms): bool
    {
        foreach ($terms as $term) {
            if (str_contains($text, mb_strtolower($term))) {
                return true;
            }
        }
        return false;
    }

    private function productCard(Product $product): array
    {
        return [
            'id' => $product->id,
            'type' => 'product',
            'name' => $product->name,
            'price' => (float) $product->price,
            'currency' => $product->currency,
            'image_url' => $product->image_url,
            'vendor_name' => $product->vendor?->store_name,
        ];
    }

    private function serviceCard(Service $service): array
    {
        return [
            'id' => $service->id,
            'type' => 'service',
            'name' => $service->name,
            'price' => (float) $service->price,
            'currency' => $service->currency,
            'image_url' => $service->image_url,
            'vendor_name' => $service->vendor?->store_name,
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
