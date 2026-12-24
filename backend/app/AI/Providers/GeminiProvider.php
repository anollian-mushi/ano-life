<?php

namespace App\AI\Providers;

use App\AI\Conversation;
use App\AI\Exceptions\ProviderException;
use App\AI\Reply;
use Illuminate\Http\Client\PendingRequest;

final class GeminiProvider extends HttpProvider
{
    private const URL = 'https://generativelanguage.googleapis.com/v1beta/models';

    public function name(): string
    {
        return 'gemini';
    }

    public function title(): string
    {
        return 'Google Gemini';
    }

    protected function authorise(PendingRequest $request): PendingRequest
    {
        return $request->withHeader('x-goog-api-key', $this->config['key']);
    }

    public function models(): array
    {
        $models = [];
        $page = null;
        // The limit guards against an endless list.
        for ($i = 0; $i < 10; $i++) {
            $body = $this->call('GET', self::URL, array_filter(['pageSize' => 200, 'pageToken' => $page]));
            foreach ($body['models'] ?? [] as $model) {
                if (in_array('generateContent', $model['supportedGenerationMethods'] ?? [], true)) {
                    $id = str($model['name'])->after('models/')->toString();
                    // Google does not say here which models are free.
                    $models[] = ['id' => $id, 'name' => $model['displayName'] ?? $id, 'input_limit' => $model['inputTokenLimit'] ?? null, 'is_free' => null];
                }
            }
            if (! ($page = $body['nextPageToken'] ?? null)) {
                break;
            }
        }

        return $models;
    }

    public function send(Conversation $conversation, string $model): Reply
    {
        $body = $this->call('POST', self::URL.'/'.rawurlencode($model).':generateContent', [
            'systemInstruction' => ['parts' => [['text' => $conversation->instructions]]],
            'contents' => array_map(fn (array $message) => [
                'role' => $message['role'] === 'assistant' ? 'model' : 'user',
                'parts' => [['text' => $message['content']]],
            ], $conversation->messages),
            'generationConfig' => ['maxOutputTokens' => $conversation->maxOutputTokens],
        ]);

        $candidate = $body['candidates'][0] ?? [];
        $end = $candidate['finishReason'] ?? null;
        if (isset($body['promptFeedback']['blockReason']) || in_array($end, ['SAFETY', 'RECITATION', 'BLOCKLIST', 'PROHIBITED_CONTENT', 'SPII'], true)) {
            throw new ProviderException('blocked');
        }
        // Parts marked as thoughts are the model's notes to itself, not the answer.
        $text = collect($candidate['content']['parts'] ?? [])->reject(fn (array $part) => $part['thought'] ?? false)->pluck('text')->implode('');
        if (blank($text)) {
            throw new ProviderException('empty');
        }
        $usage = $body['usageMetadata'] ?? [];

        return new Reply($text, $model, $usage['promptTokenCount'] ?? 0,
            ($usage['candidatesTokenCount'] ?? 0) + ($usage['thoughtsTokenCount'] ?? 0), $end === 'MAX_TOKENS');
    }
}
