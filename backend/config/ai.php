<?php

/*
| Keys are read here from the server's environment and nowhere else. They are never returned by
| the API, logged, or stored in the repository.
*/
return [
    'default' => env('AI_DEFAULT_PROVIDER', 'gemini'),

    'providers' => [
        'gemini' => [
            'key' => env('GEMINI_API_KEY'),
            'model' => env('GEMINI_MODEL', 'gemini-4-hydrogen'),
            // Google may use free-tier content to improve its products and have people read it, and asks
            // not to send personal information. Set to true only for a project with billing switched on.
            'private' => (bool) env('GEMINI_PAID', false),
        ],
        'openrouter' => [
            'key' => env('OPENROUTER_API_KEY'),
            'model' => env('OPENROUTER_MODEL', 'openrouter/free'),
            // Every request asks OpenRouter to use only companies that do not collect the content.
            // Set to true once you have also checked the privacy settings of your OpenRouter account.
            'private' => (bool) env('OPENROUTER_PRIVATE', false),
        ],
    ],

    'timeout' => (int) env('AI_TIMEOUT', 45),
    'max_output_tokens' => (int) env('AI_MAX_OUTPUT_TOKENS', 2048),

    // For each user. Tokens count both what is sent and what is written.
    'requests_per_minute' => (int) env('AI_REQUESTS_PER_MINUTE', 10),
    'requests_per_day' => (int) env('AI_REQUESTS_PER_DAY', 100),
    'tokens_per_day' => (int) env('AI_TOKENS_PER_DAY', 200000),
];
