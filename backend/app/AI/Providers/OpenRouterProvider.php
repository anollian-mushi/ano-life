<?php

namespace App\AI\Providers;

use App\AI\Conversation;
use App\AI\Exceptions\ProviderException;
use App\AI\Reply;
use Illuminate\Http\Client\PendingRequest;

final class OpenRouterProvider extends HttpProvider
{
    private const URL = 'https://openrouter.ai/api/v1';

    public function name(): string
    {
        return 'openrouter';
    }

    public function title(): string
    {
        return 'OpenRouter';
    }

    protected function authorise(PendingRequest $request): PendingRequest
    {
        return $request->withToken($this->config['key']);
    }

    public function models(): array
    {
        return collect($this->call('GET', self::URL.'/models')['data'] ?? [])
            ->filter(fn (array $model) => isset($model['id']))
            ->map(fn (array $model) => [
                'id' => $model['id'],
                'name' => $model['name'] ?? $model['id'],
                'input_limit' => $model['context_length'] ?? null,
                'is_free' => str_ends_with($model['id'], ':free') || $model['id'] === 'openrouter/free',
            ])
            // Free ones first.
            ->sortBy([['is_free', 'desc'], ['name', 'asc']])->values()->all();
    }

    public function send(Conversation $conversation, string $model): Reply
    {
        $body = $this->call('POST', self::URL.'/chat/completions', [
            'model' => $model,
            'messages' => [['role' => 'system', 'content' => $conversation->instructions], ...$conversation->messages],
            'max_completion_tokens' => $conversation->maxOutputTokens,
            'provider' => ['data_collection' => 'deny'],
        ]);
        // Errors can arrive with status 200.
        if (isset($body['error'])) {
            throw ProviderException::fromStatus((int) ($body['error']['code'] ?? 500));
        }
        $choice = $body['choices'][0] ?? [];
        $end = $choice['finish_reason'] ?? null;
        if ($end === 'content_filter') {
            throw new ProviderException('blocked');
        }
        $text = $choice['message']['content'] ?? '';
        if (! is_string($text) || blank($text)) {
            throw new ProviderException('empty');
        }

        return new Reply($text, $body['model'] ?? $model, $body['usage']['prompt_tokens'] ?? 0, $body['usage']['completion_tokens'] ?? 0, $end === 'length');
    }
}
