# Open wishes and plans

What the owner asked for and what is still open. Keep it short, and move finished things to [CHANGELOG.md](../CHANGELOG.md).

## Next: writing on the Mac

Agreed on 2026-12-25. Reading works, see [MAC.md](MAC.md). Step 2: tasks, plans, notes, diary entries and expenses made on the Mac are saved in the folder as small files, and the
iPhone takes them over when it is opened. This needs a new version of the app.

To think about before building:

| Question | Known so far |
|---|---|
| The same thing changed on both sides | Every record has an `id`; most have `updatedAt`. The rule must be written down and tested first |
| How fresh is the Mac? | Only as new as the last backup. The app would have to save one by itself after changes |
| Password | Files from the Mac must be locked with the same password as the backups |
| Taking something over twice | Each change needs an identity, and the app must remember which it has taken over |
| Posters | Need the owner's own TMDB key and a connection to the internet, which the page forbids today |

## Small things

- AnoDay: at some hours the soft ring of the sun touches the right edge of the screen.
- User guide: go through it once more for version 1.0.

## Later, only if wanted

- Ask TMDB in writing whether its data may be used together with AnoAI. Until then the two stay apart.
- Real syncing through iCloud and an app that lasts longer than 7 days: both need the paid Apple Developer Program. The database already follows CloudKit's rules.
- An own domain for AnoAI's server.

## Not wanted, or decided against

- Copying the design of the Android app Lifemino: the two are separate and must look different.
- Apple's simulator on Linux: against Apple's terms, see [LESSONS.md](LESSONS.md#building-and-testing).
- Changing the colour of AnoCinema's search box: the owner likes it as it is.
