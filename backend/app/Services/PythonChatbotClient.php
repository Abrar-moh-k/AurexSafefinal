<?php

declare(strict_types=1);

namespace App\Services;

use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class PythonChatbotClient
{
    public function respond(array $payload): ?array
    {
        $url = rtrim((string) config('services.chatbot_ai.url'), '/') . '/v1/chatbot/respond';
        if ($url === '/v1/chatbot/respond') {
            return null;
        }

        $scope = is_string($payload['scope'] ?? null) ? $payload['scope'] : 'customer';

        try {
            $response = Http::timeout((int) config('services.chatbot_ai.timeout', 12))
                ->acceptJson()
                ->withHeaders([
                    'X-Service-Key' => (string) config('services.chatbot_ai.key'),
                    'X-User-Scope' => $scope,
                ])
                ->post($url, $payload);

            if (!$response->successful()) {
                Log::warning('Python ChatBot returned an error.', [
                    'status' => $response->status(),
                    'scope' => $scope,
                    'request_id' => $payload['request_id'] ?? null,
                    'response_body' => $response->status() === 422
                        ? $response->json('detail')
                        : null,
                ]);

                return null;
            }

            $data = $response->json();
            if (!is_array($data) || !is_string($data['reply'] ?? null) || trim($data['reply']) === '' || !is_string($data['intent'] ?? null)) {
                Log::warning('Python ChatBot returned an invalid or empty response shape.', [
                    'scope' => $scope,
                    'request_id' => $payload['request_id'] ?? null,
                ]);
                return null;
            }

            $data['cards'] = is_array($data['cards'] ?? null) ? array_slice($data['cards'], 0, 5) : [];
            $data['card_type'] = is_string($data['card_type'] ?? null) ? $data['card_type'] : 'text';
            $data['handoff'] = (bool) ($data['handoff'] ?? false);
            $data['confidence'] = is_numeric($data['confidence'] ?? null) ? max(0.0, min(1.0, (float) $data['confidence'])) : 0.0;
            $data['source'] = is_string($data['source'] ?? null) ? $data['source'] : 'deterministic_engine';

            return $data;
        } catch (\Throwable $exception) {
            Log::warning('Python ChatBot is unavailable.', [
                'scope' => $scope,
                'message' => $exception->getMessage(),
                'request_id' => $payload['request_id'] ?? null,
            ]);
            return null;
        }
    }
}
