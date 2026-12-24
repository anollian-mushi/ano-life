<?php

use App\Http\Controllers\AIController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::get('health', fn () => ['status' => 'ok']);

    Route::middleware(['auth:sanctum', 'ability:ai', 'throttle:ai'])->prefix('ai')->controller(AIController::class)->group(function () {
        Route::post('chat', 'chat');
        Route::get('providers', 'providers');
        Route::get('models', 'models');
        Route::get('usage', 'usage');
    });
});
