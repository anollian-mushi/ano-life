<?php

namespace App\Http\Controllers;

use App\AI\Contracts\AIProvider;
use App\AI\Services\AIContextBuilder;
use App\AI\Services\AIGateway;
use App\AI\Services\AIUsageTracker;
use App\AI\Task;
use App\Http\Requests\ChatRequest;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class AIController extends Controller
{
    public function __construct(private readonly AIGateway $gateway, private readonly AIUsageTracker $usage) {}

    public function chat(ChatRequest $request, AIContextBuilder $builder): JsonResponse
    {
        $task = Task::from($request->validated('task'));
        $messages = array_map(fn (array $message) => ['role' => $message['role'], 'content' => $message['content']], $request->validated('messages'));
        $context = $request->validated('context', []);
        $result = $this->gateway->send($request->user(), $builder->build($task, $messages, $context, config('ai.max_output_tokens')),
            $request->validated('provider'), $request->validated('model'), $context !== [], $request->boolean('allow_fallback'));

        return response()->json([
            'text' => $result['reply']->text, 'is_cut' => $result['reply']->isCut,
            'provider' => $result['provider'], 'model' => $result['reply']->model, 'fallback_from' => $result['fallback_from'],
            'usage' => ['input_tokens' => $result['reply']->inputTokens, 'output_tokens' => $result['reply']->outputTokens],
        ]);
    }

    public function providers(): JsonResponse
    {
        return response()->json([
            'default' => $this->gateway->defaultProvider()?->name(),
            'providers' => array_values(array_map(fn (AIProvider $provider) => [
                'id' => $provider->name(), 'name' => $provider->title(), 'is_configured' => $provider->isConfigured(),
                'accepts_personal' => $provider->isPrivate(), 'default_model' => $provider->defaultModel(),
            ], $this->gateway->providers())),
        ]);
    }

    public function models(Request $request): JsonResponse
    {
        $request->validate(['provider' => ['required', 'string', Rule::in(array_keys($this->gateway->providers()))]]);

        return response()->json(['models' => $this->gateway->models($this->gateway->providers()[$request->input('provider')])]);
    }

    public function usage(Request $request): JsonResponse
    {
        return response()->json(['today' => $this->usage->today($request->user()),
            'limits' => ['requests' => config('ai.requests_per_day'), 'tokens' => config('ai.tokens_per_day')]]);
    }
}
