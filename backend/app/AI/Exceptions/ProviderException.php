<?php

namespace App\AI\Exceptions;

use RuntimeException;

/** Carries a reason, never the provider's own words: those can repeat what the user wrote. */
final class ProviderException extends RuntimeException
{
    public function __construct(public readonly string $reason, public readonly ?int $status = null)
    {
        parent::__construct($reason);
    }

    public static function fromStatus(int $status): self
    {
        return new self(match (true) {
            $status === 401, $status === 403 => 'key_refused',
            $status === 402 => 'no_credit',
            $status === 404 => 'model_unavailable',
            $status === 429 => 'quota_reached',
            $status === 408 => 'timeout',
            $status >= 500 => 'provider_down',
            default => 'request_refused',
        }, $status);
    }

    /** For the user. */
    public function explanation(): string
    {
        return match ($this->reason) {
            'key_refused' => 'did not accept the server’s key',
            'no_credit' => 'has no credit left',
            'model_unavailable' => 'does not offer this model',
            'quota_reached' => 'has reached its limit for now',
            'timeout' => 'took too long to answer',
            'provider_down' => 'is not working right now',
            'blocked' => 'declined to answer this',
            'empty' => 'sent an empty answer',
            'not_configured' => 'is not set up on the server',
            default => 'refused the request',
        };
    }

    /** Another provider could still answer. A refusal over the content is not worked around. */
    public function mayFallBack(): bool
    {
        return $this->reason !== 'blocked';
    }
}
