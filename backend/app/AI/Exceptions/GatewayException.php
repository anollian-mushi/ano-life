<?php

namespace App\AI\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

/** An error the app shows to the user. */
final class GatewayException extends RuntimeException
{
    /** @param array<string, string> $providers */
    public function __construct(public readonly string $reason, string $message, public readonly int $status, public readonly array $providers = [])
    {
        parent::__construct($message);
    }

    /** Expected, so not written to the log. */
    public function report(): bool
    {
        return true;
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => ['code' => $this->reason, 'message' => $this->getMessage(), 'providers' => (object) $this->providers]], $this->status);
    }
}
