# AnoAI

Optional. Everything else in AnoLife works without it, and nothing is sent anywhere until the user asks something.

    AnoLife app ── access code, HTTPS ──> gateway (backend/) ── provider key ──> Gemini or OpenRouter

The provider keys exist only in the gateway's environment. The app holds one access code, made by
`php artisan anolife:connect`, valid until it is cancelled with `--revoke`, or for a time set with `--days`.

| Route under `/api/v1` | Purpose |
|---|---|
| `GET health` | Public check |
| `POST ai/chat` | `task`, `messages`, optional `context`, `provider`, `model`, `allow_fallback` |
| `GET ai/providers`, `ai/models?provider=` | What can be chosen; model lists are kept for an hour |
| `GET ai/usage` | Today's requests and tokens, and the limits |

## In the app

The sparkle button opens it from every tab. The address and access code are typed once in AnoAI settings and kept in
the keychain, never in backups. Only https addresses are accepted. The user picks a task, may attach their own data
(off by default) and can read exactly what will be sent. Money goes only as monthly totals by category, without
descriptions or names. A conversation is gone when the screen closes; answers can be saved as notes, and flashcards
added to AnoMind. AnoAI cannot change anything by itself.

## Privacy rules, enforced by the server

- The app attaches information only for a task, and each task accepts only its own kinds
  (`Task::allowedContext`): planning gets tasks, activities and goals; learning gets a note or subject; finance
  gets money figures. Prayer and journal entries are never accepted.
- Attached information goes only to a provider marked private (`GEMINI_PAID`, `OPENROUTER_PRIVATE`). Google's
  terms for the free tier say that people may read the content and ask not to send personal information.
- What the user types themselves is always sent, so the app must say so.
- Movies get no attached information, because TMDB's terms rule out using their data with AI.
- OpenRouter is always asked to use only companies that do not collect the content.
- Questions and answers are never stored or logged, only counts, model names and error codes, for 90 days.
  For the same reason answers are not cached.

A second provider steps in only if the user allows it, and the answer names it. A refusal over the content is final.

## Limits

10 requests a minute, 100 requests and 200,000 tokens a day for each user; set in `.env`.

## Installing the server

`backend/deploy/install.sh` sets it up on Ubuntu 24.04 beside other sites, on port 8443 of the server's IP address. No
domain is needed: Let's Encrypt gives free certificates for IP addresses, valid for six days and renewed twice a day if
needed. It runs as its own user with at most two PHP processes, and none while idle. A failed installation takes itself
away again, running it again updates, and `--remove` uninstalls. Set the commit to install in `ANOLIFE_VERSION`.

By installing, you accept [Let's Encrypt's terms](https://letsencrypt.org/repository/).

## Status

Tested with simulated answers built from the providers' documentation. Installed on the owner's server on 2026-12-24, where
Gemini answered and OpenRouter accepted its key. The owner has not reported yet whether the app reaches it. Free tiers and model names change
often: check `GEMINI_MODEL` if answers stop.
