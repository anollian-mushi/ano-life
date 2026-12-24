# AnoLife

**Your Life. One Interface.** A native, local-first personal life app for iPhone, by AnoDomino.

## Status

Early development: Milestone 7 of 10.

| Area | State |
|---|---|
| App shell, navigation, light/dark/system theme | Built |
| On-device storage (Core Data) | Built |
| AnoDay: plan by day and week, tasks (repeating, categories, search), goals | Built (Milestone 4) |
| Home with sections you can hide and reorder | Built |
| AnoFaith: practices, intentions, journal, reading; can be switched off | Built; not yet tried on an iPhone |
| Backup to a chosen folder (such as iCloud Drive), restore, undo restore | Built; confirmed on an iPhone 12 with iCloud Drive |
| Live iCloud sync | Deferred: needs the paid Apple Developer Program |
| Today and Tasks widgets, task reminders | Built; widgets confirmed on an iPhone 12, reminders not yet reported |
| Money widget, off by default | Built |
| Learning widget | Built |
| Lock Screen widgets: tasks, reminders, weather | Built; not yet tried on an iPhone |
| Weather | Built; not yet tried on an iPhone |
| Quote widget | Built; not yet tried on an iPhone |
| AnoFunds: transactions, budgets, savings, investments, reports, simulator | Built (Milestone 5) |
| Password-locked backups | Built |
| Discover: learning packs, trivia, daily article, deck import | Built |
| AnoFunds loans, widget with a choice of figures | Built |
| AnoMind: notes, flashcards, subjects, quizzes, daily challenge | Built (Milestone 6) |
| AnoCinema: search, watchlist, ratings, suggestions, roulette, movie nights, widget | Built (Milestone 7); needs the user's own TMDB key |
| AnoAI gateway (`backend/`) | Built; tested with simulated answers, not yet with real keys or hosted |
| AnoAI in the app | Built; needs a hosted gateway, not yet tried with a real one |
| Web companion | Not built (Milestone 9) |

"Built" means implemented and covered by the tests described in [docs/BUILDING.md](docs/BUILDING.md).
The table says what has also been tried on a real iPhone.

## Technology

Swift, SwiftUI, Core Data, iOS 17+. No third-party dependencies.

## Getting started

Open `ios/AnoLife.xcodeproj` in Xcode 16 or later (CI uses 26.6), choose an iPhone simulator and run.
To run on a device, copy your team ID into `ios/Config/Local.xcconfig`:

    DEVELOPMENT_TEAM = XXXXXXXXXX

## Documentation

- [Assessment and plan](docs/ASSESSMENT.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Database](docs/DATABASE.md)
- [Installing with Sideloadly](docs/INSTALLING.md)
- [Building and CI](docs/BUILDING.md)
- [How flashcards are scheduled](docs/LEARNING.md)
- [Discover: sources and licences](docs/DISCOVER.md)
- [Weather: source and accuracy check](docs/WEATHER.md)
- [AnoCinema: TMDB rules and suggestions](docs/CINEMA.md)
- [Security and privacy](docs/SECURITY.md)
- [Decisions](docs/decisions/)
