# Milestone 0: assessment and plan

Date: 2026-12-23. External facts below were checked on that date and can change.

## 1. Repository and environment

- The repository was empty (no commits) and is **public**.
- No existing source, backend, workflows, bundle identifier or signing material was found.
  Repository secrets could not be listed from the development environment.
- Development happens on Linux: PHP 8.3, Composer, PostgreSQL 16, Node 22, and a
  Swift 6.1.2 toolchain downloaded from swift.org. **No Xcode, simulator or iPhone.**
- Anything using SwiftUI, Core Data or WidgetKit is verified only on GitHub's
  `macos-26` runner (Xcode 26.6 default, iOS 26.2–26.5 simulators).

## 2. Architecture plan

See [ARCHITECTURE.md](ARCHITECTURE.md) and [decisions/](decisions/).

## 3. Dependencies

| Component | Dependency | Why |
|---|---|---|
| iOS app | Apple frameworks only | Nothing else is needed so far |
| Backend (M8) | Laravel, Sanctum, Pest, PostgreSQL | Required by the specification |
| CI | `actions/checkout`, `actions/upload-artifact` | GitHub's own actions |

A ZIP library may be needed for backups in M2; it will be justified then.

## 4. Apple configuration required

| Item | Needed for | Free Apple ID enough? |
|---|---|---|
| Final bundle identifier | Signing, iCloud, App Group | Yes |
| Team ID and signing certificate | Running on a device | Yes, provisioning expires after 7 days |
| App Group `group.<bundle id>` | Widgets (M3) | Yes |
| iCloud capability, container `iCloud.<bundle id>` | CloudKit, iCloud Drive (M2) | **No: paid Apple Developer Program** |
| Push Notifications, Background Modes (remote) | CloudKit sync (M2) | **No** |
| CloudKit schema deployment to Production | TestFlight builds (M10) | **No** |
| Ad Hoc / TestFlight distribution | M10 | **No** |

Local notifications and background modes other than push do not need the paid program.

## 5. GitHub Actions strategy

- `ios-test.yml`: pull requests and development-branch pushes. Package tests, then
  unit and UI tests on a simulator; uploads the result bundle.
- `ios-build.yml`: `main`, development branches and manual runs. Unsigned archive,
  clearly named as not installable.
- `ios-release.yml` (M10): manual only, signed, with secrets in a protected
  environment and a temporary keychain. Not written until it can be tested.

Manual runs (`workflow_dispatch`) appear only once a workflow is on the default branch.

## 6. Blockers and risks

1. **Paid Apple Developer Program ($99/year).** Without it, CloudKit sync and iCloud
   containers cannot be enabled or tested. The owner does not have it, so M2 saves backups
   to iCloud Drive through the Files picker (decision 0004).
2. **TMDB and AI.** TMDB's [API terms](https://www.themoviedb.org/api-terms-of-use)
   (dated 20 October 2023) bar using the API or its content in connection with
   "a machine learning (ML) or artificial intelligence (AI) based Application".
   AnoLife combines both. Get written clarification from TMDB before M7; until then,
   no TMDB content goes to any AI provider. The terms also allow only non-commercial
   use without a separate agreement and limit caching to 6 months, which the offline
   cache must respect.
3. **Gemini free tier and privacy.** Google's
   [terms](https://ai.google.dev/gemini-api/terms) say unpaid-tier content may be used to
   improve products and seen by human reviewers, and ask users not to submit personal
   information (some regions differ). Finance, journal and prayer data must not be sent on
   a free tier. OpenRouter's free models need the same check at M8.
4. **Laravel 12** receives security fixes only until 24 February 2027. Plan: use
   Laravel 13 (PHP 8.3+) when the backend starts.
5. **Public repository.** Source is visible to everyone, and a signed IPA artifact would
   be downloadable by others, including registered device identifiers. Make it private
   before M10 signing (private repositories have limited, more expensive macOS minutes).
6. **No Mac or iPhone in the development loop.** Device behaviour (iCloud, widgets on a
   Home Screen, notifications, file protection) needs testing by the owner.
7. **iOS 17** is the deployment target, but CI has no iOS 17 simulator, so it is compiled
   for and not run on iOS 17.
8. **Web companion vs. private data.** Records in the CloudKit private database are not
   readable by the Laravel backend. M9 needs an explicit choice: upload a subset to the
   backend (opt-in), import exports, or use CloudKit JS.
9. **Backend hosting** is not chosen and may cost money.

## 7. Milestones

| # | Scope | Depends on |
|---|---|---|
| 1 | App foundation | — |
| 2 | Backup and restore, saved to iCloud Drive through the Files picker | CloudKit sync deferred: needs the paid program |
| 3 | App Group, widgets, notifications | Bundle ID; move the store into the App Group |
| 4 | Planner, tasks, goals, dashboard, spirituality | 3 for reminders |
| 5 | Money (Decimal arithmetic in AnoCore) | — |
| 6 | Mind and spaced repetition | — |
| 7 | AnoCinema | TMDB key and clarification |
| 8 | Laravel AI gateway | Provider keys, hosting |
| 9 | Web companion | Data-access decision |
| 10 | Signed release | Signing assets, private repository advised |

Widgets for Learning, Finance and Cinema arrive with their modules (4–7), because M3
has no real data for them yet. The Spirituality section is scheduled with M4.
