<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

class ConnectPhone extends Command
{
    protected $signature = 'anolife:connect {email : Who the phone belongs to} {--device=iPhone} {--revoke : Disconnect every phone first} {--days= : Let the code expire after so many days}';

    protected $description = 'Creates the access code to enter in AnoLife';

    public function handle(): int
    {
        if (validator(['email' => $this->argument('email')], ['email' => 'required|email'])->fails()) {
            $this->error('This is not an email address.');

            return self::FAILURE;
        }
        // The random password only means that nobody can sign in with one.
        $user = User::firstOrCreate(['email' => $this->argument('email')], ['name' => 'AnoLife', 'password' => Str::password(40)]);
        if ($this->option('revoke')) {
            $user->tokens()->delete();
        }
        $days = (int) $this->option('days');
        $this->line($user->createToken($this->option('device'), ['ai'], $days > 0 ? now()->addDays($days) : null)->plainTextToken);
        $this->info('Enter this code in AnoLife. It is shown only once and works '.($days > 0 ? "for $days days." : 'until you cancel it with --revoke.'));

        return self::SUCCESS;
    }
}
