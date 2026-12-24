<?php

namespace App\AI;

/** What is sent to a provider: instructions and the messages, oldest first. */
final readonly class Conversation
{
    /** @param list<array{role: 'user'|'assistant', content: string}> $messages */
    public function __construct(public string $instructions, public array $messages, public int $maxOutputTokens) {}
}
