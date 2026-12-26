# AnoLife

**Your Life. One Interface.** A native, local-first personal life app for iPhone, by AnoDomino.

## Where to go

| You are | Start with |
|---|---|
| **The owner, using the app** | [Guide](docs/GUIDE.md): use, install, back up, repair |
| **The owner, looking after the project** | [Handbook](docs/HANDBOOK.md): change things, work with an AI, undo, what to do when |
| **Looking at your data on the Mac** | [AnoLife on your Mac](docs/MAC.md) |
| **Looking for the app file** | [Make an IPA](docs/MAKE-AN-IPA.md): one button on GitHub |
| **An AI assistant** | [AGENTS.md](AGENTS.md): read it completely before you change anything |
| **A developer** | [AGENTS.md](AGENTS.md), then the [map of the code](docs/CODE-MAP.md) |

## Status

Version 0.13.0 (Books) was given out on 2026-12-25; all tests passed. Version 0.13.2, given out on 2026-12-26, repairs the eraser. Version 0.13.3 of the same day goes on with the saved weather forecast without internet. Writing from the Mac (new in 0.11.0) has not been tried with a real Mac and iCloud yet. See [open wishes](docs/ROADMAP.md).

| Area | State |
|---|---|
| Home, five tabs, five palettes with light and dark | In use |
| AnoDay: plan, tasks, goals, reminders | In use |
| AnoFunds: transactions, budgets, savings, loans, investments, reports, simulator | In use |
| AnoMind: notes, flashcards, subjects, quizzes, Discover | In use |
| AnoCinema: movies, series by episode, suggestions, roulette, movie nights | In use; needs the owner's own TMDB key |
| AnoDiary: text, photos, videos, voice, places, Face ID | In use; Face ID and voice notes confirmed on an iPhone |
| AnoFaith: practices, intentions, journal, reading; can be switched off | In use |
| Widgets for the Home Screen and Lock Screen | In use |
| Weather | In use |
| Backup to iCloud Drive, password, restore; separate media backup | Backup and restore confirmed on an iPhone; media backup not reported yet |
| AnoAI in the app and its server (`backend/`) | Server runs and answers; use from the app not reported yet |
| Live syncing through iCloud | Not built: needs the paid Apple Developer Program |
| Page for the Mac: reads everything, writes tasks, plans, notes, diary, expenses and income | Built and tested with invented data; not tried on a Mac yet |

"In use" means built, covered by tests and on the owner's iPhone.

## Technology

Swift, SwiftUI, Core Data, iOS 17+. No third-party dependencies.

## Getting started for developers

Open `ios/AnoLife.xcodeproj` in Xcode 16 or later (GitHub uses 26.6), choose an iPhone simulator and run. For a real iPhone, put your team ID into
`ios/Config/Local.xcconfig`:

    DEVELOPMENT_TEAM = XXXXXXXXXX

No Mac? Push, and GitHub builds and tests. See [Building](docs/BUILDING.md).

## All documents

**For the owner:** [Guide](docs/GUIDE.md) · [Handbook](docs/HANDBOOK.md) · [Make an IPA](docs/MAKE-AN-IPA.md) · [Install with Sideloadly](docs/INSTALLING.md) · [On your Mac](docs/MAC.md) · [Open wishes](docs/ROADMAP.md) ·
[What is new](CHANGELOG.md)

**For changing the app:** [AGENTS.md](AGENTS.md) · [Map of the code](docs/CODE-MAP.md) · [How to make common changes](docs/HOW-TO.md) · [Lessons](docs/LESSONS.md) · [Testing](docs/TESTING.md) ·
[Building](docs/BUILDING.md) · [Architecture](docs/ARCHITECTURE.md) · [Database](docs/DATABASE.md) · [Security and privacy](docs/SECURITY.md) · [Decisions](docs/decisions/)

**One part in detail:** [Design](docs/DESIGN.md) · [Brand](docs/BRAND.md) · [Widgets](docs/WIDGETS.md) · [AnoCinema](docs/CINEMA.md) · [AnoDiary](docs/DIARY.md) · [AnoFaith and quotations](docs/FAITH.md) ·
[Flashcards](docs/LEARNING.md) · [Discover](docs/DISCOVER.md) · [Weather](docs/WEATHER.md) · [AnoAI](docs/AI.md) · [iCloud](docs/ICLOUD_SYNC.md) · [First assessment](docs/ASSESSMENT.md)
