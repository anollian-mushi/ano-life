<?php

namespace App\AI\Contracts;

use App\AI\Conversation;
use App\AI\Exceptions\ProviderException;
use App\AI\Reply;

interface AIProvider
{
    public function name(): string;

    public function title(): string;

    /** Whether a key is set. It says nothing about whether the key works. */
    public function isConfigured(): bool;

    /** Whether personal information may be sent. */
    public function isPrivate(): bool;

    public function defaultModel(): string;

    /**
     * @return list<array{id: string, name: string, input_limit: ?int, is_free: ?bool}>
     *
     * @throws ProviderException
     */
    public function models(): array;

    /** @throws ProviderException */
    public function send(Conversation $conversation, string $model): Reply;
}
