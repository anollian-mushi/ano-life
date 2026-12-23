# AnoLife

**Your Life. One Interface.** A native, local-first personal life app for iPhone, by AnoDomino.

## Status

Early development: Milestone 1 of 10.

| Area | State |
|---|---|
| App shell, navigation, light/dark/system theme | Built |
| On-device storage (Core Data) | Built |
| Tasks: add, edit, complete, delete, due day, priority | Built (basic; full My Day is Milestone 4) |
| Home: greeting, today's counts, pending tasks | Built |
| iCloud sync, backups | Not built (Milestone 2) |
| Widgets, notifications | Not built (Milestone 3) |
| Money, Mind, Cinema, AI, web, backend | Not built (Milestones 5–9) |

"Built" means implemented and covered by the tests described in [docs/BUILDING.md](docs/BUILDING.md).
It has not yet been tried on a physical iPhone.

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
- [Building and CI](docs/BUILDING.md)
- [Security and privacy](docs/SECURITY.md)
- [Decisions](docs/decisions/)
