<?php

use App\Models\AIUsage;
use App\Models\User;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Laravel\Sanctum\Sanctum;

beforeEach(function () {
    Http::preventStrayRequests();
    config(['ai.providers.gemini.key' => 'test-gemini-key', 'ai.providers.openrouter.key' => 'test-router-key',
        'ai.providers.gemini.private' => false, 'ai.providers.openrouter.private' => false, 'ai.default' => 'gemini']);
    $this->user = User::factory()->create();
});

function signIn(): void
{
    Sanctum::actingAs(test()->user, ['ai']);
}

function ask(array $extra = [])
{
    return test()->postJson('/api/v1/ai/chat', ['task' => 'general', 'messages' => [['role' => 'user', 'content' => 'Hello']], ...$extra]);
}

function gemini(string $text = 'Hi', array $extra = []): array
{
    return ['candidates' => [['content' => ['role' => 'model', 'parts' => [['text' => 'hidden', 'thought' => true], ['text' => $text]]], 'finishReason' => 'STOP', ...$extra]],
        'usageMetadata' => ['promptTokenCount' => 10, 'candidatesTokenCount' => 4, 'thoughtsTokenCount' => 3]];
}

function router(string $text = 'Hey'): array
{
    return ['model' => 'some/model:free', 'choices' => [['message' => ['role' => 'assistant', 'content' => $text], 'finish_reason' => 'length']],
        'usage' => ['prompt_tokens' => 7, 'completion_tokens' => 2]];
}

test('only health is public', function () {
    $this->getJson('/api/v1/health')->assertOk()->assertExactJson(['status' => 'ok']);
    ask()->assertUnauthorized();
    foreach (['providers', 'models', 'usage'] as $path) {
        $this->get("/api/v1/ai/$path")->assertUnauthorized();
    }
    Sanctum::actingAs($this->user, ['other']);
    ask()->assertForbidden();
});

test('the access code from the command works, and only as long as it is not revoked', function () {
    $this->artisan('anolife:connect', ['email' => 'me@example.com'])->assertSuccessful();
    $user = User::whereEmail('me@example.com')->sole();
    $code = $user->createToken('iPhone', ['ai'], now()->addYear())->plainTextToken;
    $this->withToken($code)->getJson('/api/v1/ai/usage')->assertOk();
    $this->artisan('anolife:connect', ['email' => 'me@example.com', '--revoke' => true])->assertSuccessful();
    expect($user->tokens()->count())->toBe(1);
    app('auth')->forgetGuards();
    $this->withToken($code)->getJson('/api/v1/ai/usage')->assertUnauthorized();
    $this->artisan('anolife:connect', ['email' => 'nonsense'])->assertFailed();
    expect($user->tokens()->sole()->expires_at)->toBeNull();
    $this->artisan('anolife:connect', ['email' => 'me@example.com', '--revoke' => true, '--days' => 30])->assertSuccessful();
    expect($user->tokens()->sole()->expires_at->isSameDay(now()->addDays(30)))->toBeTrue();
});

test('gemini answers', function () {
    signIn();
    Http::fake(['generativelanguage.googleapis.com/*' => Http::response(gemini())]);
    ask(['messages' => [['role' => 'user', 'content' => 'A'], ['role' => 'assistant', 'content' => 'B'], ['role' => 'user', 'content' => 'C']]])
        ->assertOk()->assertJson(['text' => 'Hi', 'provider' => 'gemini', 'fallback_from' => null, 'is_cut' => false, 'usage' => ['input_tokens' => 10, 'output_tokens' => 7]]);
    Http::assertSent(fn (Request $request) => $request->hasHeader('x-goog-api-key', 'test-gemini-key')
        && ! str_contains($request->url(), 'key')
        && array_column($request['contents'], 'role') === ['user', 'model', 'user']
        && str_contains($request['systemInstruction']['parts'][0]['text'], 'AnoAI'));
});

test('openrouter answers and is asked not to collect data', function () {
    signIn();
    Http::fake(['openrouter.ai/*' => Http::response(router())]);
    ask(['provider' => 'openrouter', 'model' => 'some/model:free'])->assertOk()->assertJson(['text' => 'Hey', 'provider' => 'openrouter', 'is_cut' => true]);
    Http::assertSent(fn (Request $request) => $request->hasHeader('Authorization', 'Bearer test-router-key')
        && $request['provider'] === ['data_collection' => 'deny'] && $request['model'] === 'some/model:free' && $request['messages'][0]['role'] === 'system');
});

test('another provider steps in only when allowed, and the answer says so', function () {
    signIn();
    Http::fake(['generativelanguage.googleapis.com/*' => Http::response(['error' => ['message' => 'secret detail']], 429), 'openrouter.ai/*' => Http::response(router())]);
    ask()->assertStatus(502)->assertJsonPath('error.providers.gemini', 'quota_reached')->assertDontSee('secret detail');
    ask(['allow_fallback' => true])->assertOk()->assertJson(['provider' => 'openrouter', 'fallback_from' => 'gemini']);
});

test('when every provider fails the user is told about each', function () {
    signIn();
    Http::fake(['generativelanguage.googleapis.com/*' => Http::failedConnection(), 'openrouter.ai/*' => Http::response(['error' => ['code' => 402, 'message' => 'x']])]);
    ask(['allow_fallback' => true])->assertStatus(502)->assertJsonPath('error.providers', ['gemini' => 'timeout', 'openrouter' => 'no_credit']);
    expect(AIUsage::pluck('result')->all())->toBe(['timeout', 'no_credit']);
});

test('a wrong key is named as the problem', function () {
    signIn();
    Http::fake(['generativelanguage.googleapis.com/*' => Http::response(['error' => ['code' => 400, 'details' => [['reason' => 'API_KEY_INVALID']]]], 400)]);
    ask()->assertStatus(502)->assertJsonPath('error.providers.gemini', 'key_refused');
});

test('a refusal over the content is not worked around', function () {
    signIn();
    Http::fake(['generativelanguage.googleapis.com/*' => Http::response(['promptFeedback' => ['blockReason' => 'SAFETY']])]);
    ask(['allow_fallback' => true])->assertStatus(502)->assertJsonPath('error.providers', ['gemini' => 'blocked']);
    Http::assertSentCount(1);
});

test('nothing personal goes to a provider that is not private', function () {
    signIn();
    Http::fake();
    ask(['task' => 'finance', 'context' => ['money' => 'Expenses 5000']])->assertStatus(422)->assertJsonPath('error.code', 'not_private');
    Http::assertNothingSent();
});

test('a provider that is not private does not step in for a private one', function () {
    signIn();
    config(['ai.providers.gemini.private' => true]);
    Http::fake(['generativelanguage.googleapis.com/*' => Http::response([], 500)]);
    ask(['task' => 'finance', 'context' => ['money' => 'Expenses 5000'], 'allow_fallback' => true])->assertStatus(502);
    Http::assertSentCount(1);
});

test('a task receives only its own kind of information', function () {
    signIn();
    config(['ai.providers.gemini.private' => true]);
    Http::fake(['generativelanguage.googleapis.com/*' => Http::response(gemini())]);
    foreach (['general' => 'money', 'planning' => 'money', 'movies' => 'watchlist', 'finance' => 'note', 'learning' => 'journal'] as $task => $kind) {
        ask(['task' => $task, 'context' => [$kind => 'x']])->assertStatus(422)->assertJsonValidationErrors('context');
    }
    Http::assertNothingSent();
    ask(['task' => 'planning', 'context' => ['tasks' => 'Water the plants']])->assertOk();
    Http::assertSent(fn (Request $request) => str_contains($request['systemInstruction']['parts'][0]['text'], 'Water the plants'));
});

test('requests are checked', function (array $request, string $field) {
    signIn();
    ask($request)->assertStatus(422)->assertJsonValidationErrors($field);
})->with([
    [['task' => 'hack'], 'task'],
    [['provider' => 'other'], 'provider'],
    [['provider' => 'gemini', 'model' => '../../secret'], 'model'],
    [['provider' => 'gemini', 'model' => 'a?key=b'], 'model'],
    [['model' => 'gemini-x'], 'model'],
    [['messages' => []], 'messages'],
    [['messages' => [['role' => 'system', 'content' => 'x']]], 'messages.0.role'],
    [['messages' => [['role' => 'assistant', 'content' => 'x']]], 'messages'],
    [['messages' => [['role' => 'user', 'content' => str_repeat('x', 20001)]]], 'messages.0.content'],
    [['messages' => array_fill(0, 4, ['role' => 'user', 'content' => str_repeat('x', 19000)])], 'messages'],
]);

test('limits per minute and per day', function () {
    signIn();
    Http::fake(['generativelanguage.googleapis.com/*' => Http::response(gemini())]);
    config(['ai.requests_per_minute' => 3, 'ai.requests_per_day' => 2]);
    ask()->assertOk();
    ask()->assertOk();
    ask()->assertStatus(429)->assertJsonPath('error.code', 'daily_limit');
    ask()->assertStatus(429)->assertHeader('Retry-After');
    $this->getJson('/api/v1/ai/usage')->assertOk()->assertJsonPath('today', ['requests' => 2, 'input_tokens' => 20, 'output_tokens' => 14]);
    $this->travel(1)->days();
    ask()->assertOk();
    config(['ai.tokens_per_day' => 17]);
    ask()->assertStatus(429);
});

test('usage of one user does not count for another', function () {
    AIUsage::create(['user_id' => User::factory()->create()->id, 'provider' => 'gemini', 'model' => 'm', 'result' => 'ok', 'input_tokens' => 5, 'output_tokens' => 5]);
    signIn();
    $this->getJson('/api/v1/ai/usage')->assertJsonPath('today.requests', 0);
});

test('providers and models are listed without keys', function () {
    signIn();
    config(['ai.providers.openrouter.key' => null]);
    Http::fake(['generativelanguage.googleapis.com/*' => Http::sequence()
        ->push(['models' => [['name' => 'models/g-1', 'displayName' => 'G 1', 'inputTokenLimit' => 9, 'supportedGenerationMethods' => ['generateContent']]], 'nextPageToken' => 'p2'])
        ->push(['models' => [['name' => 'models/embed', 'supportedGenerationMethods' => ['embedContent']], ['name' => 'models/g-2', 'supportedGenerationMethods' => ['generateContent']]]])]);
    $this->getJson('/api/v1/ai/providers')->assertOk()->assertJsonPath('default', 'gemini')->assertJsonPath('providers.1.is_configured', false)->assertDontSee('test-gemini-key');
    $this->getJson('/api/v1/ai/models?provider=gemini')->assertOk()->assertJsonPath('models.*.id', ['g-1', 'g-2']);
    $this->getJson('/api/v1/ai/models?provider=gemini')->assertOk();
    Http::assertSentCount(2); // The second time it comes from the cache.
    $this->getJson('/api/v1/ai/models?provider=openrouter')->assertStatus(502)->assertJsonPath('error.providers.openrouter', 'not_configured');
    config(['ai.providers.gemini.key' => null]);
    ask()->assertStatus(503)->assertJsonPath('error.code', 'not_configured');
});

test('neither the log nor the database keeps what was written', function () {
    signIn();
    Log::spy();
    Http::fake(['generativelanguage.googleapis.com/*' => Http::response(['error' => ['message' => 'You wrote: my secret']], 400)]);
    ask(['messages' => [['role' => 'user', 'content' => 'my secret']]])->assertStatus(502);
    Log::shouldHaveReceived('warning')->once()->withArgs(fn ($message, $context) => ! str_contains(json_encode([$message, $context]), 'secret') && $context['reason'] === 'request_refused');
    Log::shouldNotHaveReceived('error');
    expect(json_encode(AIUsage::all()))->not->toContain('secret');
});
