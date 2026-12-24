<?php

namespace App\AI\Providers;

use App\AI\Contracts\AIProvider;
use App\AI\Exceptions\ProviderException;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Support\Facades\Http;

abstract class HttpProvider implements AIProvider
{
    /** @param array{key: ?string, model: string, private: bool} $config */
    public function __construct(protected readonly array $config, protected readonly int $timeout) {}

    abstract protected function authorise(PendingRequest $request): PendingRequest;

    public function isConfigured(): bool
    {
        return filled($this->config['key']);
    }

    public function isPrivate(): bool
    {
        return $this->config['private'];
    }

    public function defaultModel(): string
    {
        return $this->config['model'];
    }

    /** @return array<string, mixed> */
    protected function call(string $method, string $url, array $data = []): array
    {
        if (! $this->isConfigured()) {
            throw new ProviderException('not_configured');
        }
        try {
            $response = $this->authorise(Http::timeout($this->timeout)->connectTimeout(10)->acceptJson()->asJson()->withoutRedirecting())
                ->send($method, $url, $data === [] ? [] : [$method === 'GET' ? 'query' : 'json' => $data]);
        } catch (ConnectionException) {
            // The original names the address and is not passed on.
            throw new ProviderException('timeout');
        }
        if (! $response->successful()) {
            // Google answers 400, not 401, to a key that is wrong.
            $isBadKey = in_array('API_KEY_INVALID', (array) $response->json('error.details.*.reason'), true);
            throw $isBadKey ? new ProviderException('key_refused', $response->status()) : ProviderException::fromStatus($response->status());
        }
        $body = $response->json();

        return is_array($body) ? $body : throw new ProviderException('provider_down');
    }
}
