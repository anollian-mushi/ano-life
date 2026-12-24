<?php

use App\Models\AIUsage;
use Illuminate\Support\Facades\Schedule;

Schedule::call(fn () => AIUsage::where('created_at', '<', now()->subDays(90))->delete())->daily()->name('forget old usage');
