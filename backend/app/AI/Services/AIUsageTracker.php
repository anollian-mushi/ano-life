<?php

namespace App\AI\Services;

use App\AI\Exceptions\GatewayException;
use App\AI\Reply;
use App\Models\AIUsage;
use App\Models\User;

/** Counts requests. What was asked and answered is never stored. */
final class AIUsageTracker
{
    /** @return array{requests: int, input_tokens: int, output_tokens: int} */
    public function today(User $user): array
    {
        $row = AIUsage::whereBelongsTo($user)->where('created_at', '>=', today())
            ->selectRaw('count(*) as requests, coalesce(sum(input_tokens), 0) as input, coalesce(sum(output_tokens), 0) as output')->first();

        return ['requests' => (int) $row->requests, 'input_tokens' => (int) $row->input, 'output_tokens' => (int) $row->output];
    }

    public function ensureWithinLimits(User $user): void
    {
        $today = $this->today($user);
        if ($today['requests'] >= config('ai.requests_per_day') || config('ai.tokens_per_day') <= $today['input_tokens'] + $today['output_tokens']) {
            throw new GatewayException('daily_limit', 'You reached the daily limit set on your server. It starts again tomorrow.', 429);
        }
    }

    /** Failed attempts count too, because they can use up a provider's quota. */
    public function record(User $user, string $provider, string $model, string $result, ?Reply $reply = null): void
    {
        AIUsage::create([
            'user_id' => $user->id, 'provider' => $provider, 'model' => $model, 'result' => $result,
            'input_tokens' => $reply->inputTokens ?? 0, 'output_tokens' => $reply->outputTokens ?? 0,
        ]);
    }
}
