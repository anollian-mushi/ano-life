# Open wishes and plans

What the owner asked for and what is still open. Keep it short, and move finished things to [CHANGELOG.md](../CHANGELOG.md).

## Next: a companion for the Mac

Agreed on 2026-12-25. The owner has an **Intel Mac**, so the iPhone app itself cannot run there.

- **How data travels:** through the owner's AnoLife folder in **iCloud Drive**. No server, no account, nothing to pay. It is the folder that the app
  already uses for backups.
- **What:** everything: plans, tasks, goals, money, notes, flashcards, diary, prayer, movies and series.
- **Look:** made for a big screen, with a sidebar and wide pages, in the owner's palettes. Not a stretched phone.
- **Step 1, reading:** open the newest backup, also a locked one, and look at everything, search and see charts.
- **Step 2, writing:** changes made on the Mac are saved in the folder as small files, and the iPhone takes them over when it is opened. This needs a new
  version of the app.

State: a first design is in `mac/` (`python3 mac/build.py` makes `mac/build/AnoLife.html`). It shows invented data only and cannot open a backup yet. The search
field does nothing yet. The owner has to approve the pictures before the rest is built.

To think about before building:

| Question | Known so far |
|---|---|
| Reading a folder from a web page | Chrome can (File System Access API). Safari cannot open a folder this way |
| Locked backups | AES-256-GCM, key from PBKDF2-SHA256 with 600,000 rounds. A browser can do both (WebCrypto) |
| The same thing changed on both sides | Every record has an `id`; most have `updatedAt`. The rule must be written down and tested before step 2 |
| How fresh is it? | Only as new as the last backup. The app would have to save one by itself after changes |
| Diary media | In the folder `AnoLife Media`, locked in pieces, see [DIARY.md](DIARY.md) |
| TMDB pictures | Not in backups. The page would need the owner's own key, typed on the Mac |
| Privacy | The page must not send anything anywhere, and must work without internet |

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
