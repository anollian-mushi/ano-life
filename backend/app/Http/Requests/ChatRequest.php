<?php

namespace App\Http\Requests;

use App\AI\Services\AIGateway;
use App\AI\Task;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class ChatRequest extends FormRequest
{
    /** @return array<string, mixed> */
    public function rules(AIGateway $gateway): array
    {
        return [
            'task' => ['required', Rule::enum(Task::class)],
            'provider' => ['nullable', 'string', Rule::in(array_keys($gateway->providers()))],
            // Becomes part of an address, so only what model names consist of.
            'model' => ['nullable', 'string', 'max:200', 'regex:/^[A-Za-z0-9][A-Za-z0-9._:\/-]*$/', 'not_regex:/\.\./'],
            'allow_fallback' => ['boolean'],
            'messages' => ['required', 'array', 'list', 'max:40'],
            'messages.*.role' => ['required', 'in:user,assistant'],
            'messages.*.content' => ['required', 'string', 'max:20000'],
            'context' => ['array'],
            'context.*' => ['string', 'max:20000'],
        ];
    }

    /** @return list<callable> */
    public function after(): array
    {
        return [function (Validator $validator) {
            if ($validator->errors()->isNotEmpty()) {
                return;
            }
            $messages = $this->input('messages');
            if (end($messages)['role'] !== 'user') {
                $validator->errors()->add('messages', 'The last message must come from the user.');
            }
            if (array_sum(array_map(fn (array $message) => mb_strlen($message['content']), $messages)) > 60000) {
                $validator->errors()->add('messages', 'This conversation is too long. Start a new one.');
            }
            foreach (array_diff(array_keys($this->input('context', [])), Task::from($this->input('task'))->allowedContext()) as $kind) {
                $validator->errors()->add('context', "This task may not receive: $kind.");
            }
            if ($this->filled('model') && ! $this->filled('provider')) {
                $validator->errors()->add('model', 'A model needs its provider.');
            }
        }];
    }
}
