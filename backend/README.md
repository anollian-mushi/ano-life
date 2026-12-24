# AnoAI gateway

A small Laravel 13 server that keeps the AI keys away from the iPhone app. See [docs/AI.md](../docs/AI.md).

    composer install
    cp .env.example .env && php artisan key:generate
    touch database/database.sqlite && php artisan migrate
    vendor/bin/pest                                    # tests; they never contact a provider
    php artisan serve
    php artisan anolife:connect you@example.com        # prints the access code for the app
