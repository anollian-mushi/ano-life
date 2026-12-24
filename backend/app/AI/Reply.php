<?php

namespace App\AI;

final readonly class Reply
{
    public function __construct(
        public string $text,
        public string $model,
        public int $inputTokens = 0,
        public int $outputTokens = 0,
        /** The answer stopped because it reached the length limit. */
        public bool $isCut = false,
    ) {}
}
