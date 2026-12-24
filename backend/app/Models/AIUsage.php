<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class AIUsage extends Model
{
    public const UPDATED_AT = null;

    protected $table = 'ai_usages';

    protected $fillable = ['user_id', 'provider', 'model', 'result', 'input_tokens', 'output_tokens'];

    /** @return BelongsTo<User, $this> */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
