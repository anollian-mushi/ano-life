<?php

use App\Models\AIUsage;
use Illuminate\Support\Facades\Artisan;

// Run daily by the timer that deploy/install.sh sets up.
Artisan::command('anolife:tidy', function () {
    $this->info(AIUsage::where('created_at', '<', now()->subDays(90))->delete().' old usage counts forgotten.');
})->purpose('Forget usage counts older than 90 days');
