<?php

namespace App\AI\Services;

use App\AI\Contracts\AIProvider;
use App\AI\Conversation;
use App\AI\Exceptions\GatewayException;
use App\AI\Exceptions\ProviderException;
use App\AI\Reply;
use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;

final class AIGateway
{
    /** @param array<string, AIProvider> $providers */
    public function __construct(private readonly array $providers, private readonly AIUsageTracker $usage) {}

    /** @return array<string, AIProvider> */
    public function providers(): array
    {
        return $this->providers;
    }

    public function defaultProvider(): ?AIProvider
    {
        $chosen = $this->providers[config('ai.default')] ?? null;

        return $chosen?->isConfigured() ? $chosen : collect($this->providers)->first(fn (AIProvider $provider) => $provider->isConfigured());
    }

    /** @return list<array<string, mixed>> */
    public function models(AIProvider $provider): array
    {
        try {
            return Cache::remember("ai-models-{$provider->name()}", now()->addHour(), fn () => $provider->models());
        } catch (ProviderException $exception) {
            throw $this->failure([$provider->name() => $exception]);
        }
    }

    /**
     * @return array{reply: Reply, provider: string, fallback_from: ?string}
     */
    public function send(User $user, Conversation $conversation, ?string $provider, ?string $model, bool $isPersonal, bool $allowsFallback): array
    {
        $first = $provider === null ? $this->defaultProvider() : $this->providers[$provider];
        if ($first === null) {
            throw new GatewayException('not_configured', 'No AI provider is set up on the server yet.', 503);
        }
        if ($isPersonal && ! $first->isPrivate()) {
            throw new GatewayException('not_private',
                "{$first->title()} is set up without a promise to keep what you send private, so nothing personal was sent. Ask without attached information, or change the provider.", 422);
        }
        $this->usage->ensureWithinLimits($user);

        $order = [$first];
        if ($allowsFallback) {
            foreach ($this->providers as $other) {
                if ($other !== $first && $other->isConfigured() && (! $isPersonal || $other->isPrivate())) {
                    $order[] = $other;
                }
            }
        }
        $failures = [];
        foreach ($order as $candidate) {
            // A model name belongs to one provider only.
            $chosen = $candidate === $first && $model !== null ? $model : $candidate->defaultModel();
            try {
                $reply = $candidate->send($conversation, $chosen);
            } catch (ProviderException $exception) {
                $this->usage->record($user, $candidate->name(), $chosen, $exception->reason);
                Log::warning('AI request failed', ['provider' => $candidate->name(), 'reason' => $exception->reason, 'status' => $exception->status]);
                $failures[$candidate->name()] = $exception;
                if (! $exception->mayFallBack()) {
                    break;
                }

                continue;
            }
            $this->usage->record($user, $candidate->name(), $reply->model, 'ok', $reply);

            return ['reply' => $reply, 'provider' => $candidate->name(), 'fallback_from' => $candidate === $first ? null : $first->name()];
        }
        throw $this->failure($failures);
    }

    /** @param array<string, ProviderException> $failures */
    private function failure(array $failures): GatewayException
    {
        $sentences = collect($failures)->map(fn (ProviderException $failure, string $name) => $this->providers[$name]->title().' '.$failure->explanation().'.');

        return new GatewayException('providers_failed', $sentences->implode(' '), 502, collect($failures)->map(fn (ProviderException $failure) => $failure->reason)->all());
    }
}
