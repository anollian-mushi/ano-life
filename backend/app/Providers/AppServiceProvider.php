<?php

namespace App\Providers;

use App\AI\Providers\GeminiProvider;
use App\AI\Providers\OpenRouterProvider;
use App\AI\Services\AIGateway;
use App\AI\Services\AIUsageTracker;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(AIGateway::class, fn ($app) => new AIGateway([
            'gemini' => new GeminiProvider(config('ai.providers.gemini'), config('ai.timeout')),
            'openrouter' => new OpenRouterProvider(config('ai.providers.openrouter'), config('ai.timeout')),
        ], $app->make(AIUsageTracker::class)));
    }

    public function boot(): void
    {
        RateLimiter::for('ai', fn (Request $request) => $request->isMethod('POST')
            ? Limit::perMinute(config('ai.requests_per_minute'))->by('chat'.$request->user()->id)
            : Limit::perMinute(60)->by('read'.$request->user()->id));
    }
}
