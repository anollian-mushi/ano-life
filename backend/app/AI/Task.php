<?php

namespace App\AI;

/** What the user wants help with. It decides which of their information may be sent along. */
enum Task: string
{
    case General = 'general';
    case Planning = 'planning';
    case Learning = 'learning';
    case Summary = 'summary';
    case Flashcards = 'flashcards';
    case Finance = 'finance';
    case Movies = 'movies';

    /**
     * The only kinds of context the app may attach. TMDB's terms rule out using its information
     * with AI, so movies have none: the user can type what they like instead.
     *
     * @return list<string>
     */
    public function allowedContext(): array
    {
        return match ($this) {
            self::Planning => ['tasks', 'activities', 'goals'],
            self::Learning, self::Summary, self::Flashcards => ['note', 'subject'],
            self::Finance => ['money'],
            self::General, self::Movies => [],
        };
    }

    public function instructions(): string
    {
        return match ($this) {
            self::General => 'Answer the question.',
            self::Planning => 'Help the user plan. Suggest small, realistic steps with times. You cannot change their plan yourself, so never say that you did.',
            self::Learning => 'Explain clearly, from simple to hard, and end with one question that checks understanding.',
            self::Summary => 'Summarise the note in a few short points. Use only what the note says.',
            self::Flashcards => 'Make up to 12 flashcards from the material. Write one card on each line as: question, a tab character, answer. Write nothing else.',
            self::Finance => 'Explain and calculate with the figures given, showing each step. This is not financial advice, and you cannot move money.',
            self::Movies => 'Suggest movies that fit what the user describes and give one short reason for each. You have no live information about movies.',
        };
    }
}
