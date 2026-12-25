# Map of the code

Where to find what. Paths are under `ios/`. When you add, move or delete a file, change this map.

## Start here

| Question | File |
|---|---|
| What happens when the app starts? | `AnoLife/App/AnoLifeApp.swift` |
| Where are the five tabs? | `AnoLife/App/RootView.swift` |
| How does a tap on a widget open a page? | `RootView.onOpenURL`; addresses such as `anolife://day` |
| Where are the settings stored? | `SettingsKey` in `AnoLife/Core/DesignSystem/Appearance.swift` |
| What keeps widgets and reminders up to date? | `AnoLife/Core/Services/AppServices.swift` |
| Which version is it? | `Config/AnoLife.xcconfig` |

## AnoCore: rules without a screen

`AnoCore/Sources/AnoCore/`. Only Foundation, so it is tested on Linux too.

| File | What |
|---|---|
| `Tasks.swift` | Checking a task, order of tasks, counts for the day |
| `Recurrence.swift` | How tasks repeat, stored as text such as `weekly/2` |
| `Planner.swift` | Activities and goals, weeks, moving dates |
| `ReminderPlan.swift` | Which notifications are wanted, at most 60 |
| `Money.swift` | Currencies, exact amounts, monthly report, net worth, simulator, CSV |
| `Loans.swift` | Interest and state of a loan |
| `SpacedRepetition.swift` | When a flashcard returns, streak, daily challenge, search in texts |
| `LearningPack.swift` | Built-in packs and their fixed identities |
| `DeckImport.swift` | Reading Anki files and text files, carefully, because they come from strangers |
| `OnlineLearning.swift` | Answers of Open Trivia DB and Wikipedia |
| `Movies.swift` | Movies, people, addresses and answers of TMDB |
| `Series.swift` | Seasons, episodes, and where the owner stopped |
| `MovieTaste.swift` | Suggestions from the owner's own ratings, and votes on a movie night |
| `Diary.swift` | Moods, the questions of the diary, its evening reminder |
| `Faith.swift` | Practices and their days |
| `Quotes.swift`, `QuoteTexts.swift` | Quote of the day, and all quotations. Hiding them: `HiddenQuotes.swift`, `QuoteMenu.swift` |
| `Weather.swift` | Open-Meteo |
| `Assistant.swift` | What is sent to AnoAI's server and how its answers are read |
| `Backup.swift`, `Backup<Section>.swift` | The format of backup files, version by version |
| `WidgetSnapshot.swift` | The copy that widgets read, and ticks that come back from them |
| `AppGroup.swift` | What the signature of the app allows |
| `DashboardLayout.swift`, `Greeting.swift`, `AppearancePreference.swift` | Order of Home, "Good morning", light or dark |

## App

| Folder or file | What |
|---|---|
| `App/BrandTabBar.swift` | The bar at the bottom, and the room for it on every page |
| `App/LaunchOptions.swift` | Test database and invented answers. Only in test builds |
| `App/StoreUnavailableView.swift` | Shown when the database cannot be opened. Never deletes anything |
| `Core/Database/PersistenceController.swift` | Opens the database |
| `Core/Database/AnoLife.xcdatamodeld` | All versions of the data model |
| `Core/Database/*Records.swift` | The classes of the records |
| `Core/DesignSystem/BrandParts.swift` | Section headers and their art, panels, tiles, lists, forms, movie colours |
| `Core/DesignSystem/BarButton.swift` | Buttons at the top, and the way back |
| `Core/DesignSystem/Theme.swift`, `Card.swift`, `FormHelpers.swift` | Distances and colours, cards on Home, tick button, error message |
| `Core/Networking/WebService.swift` | Fetching from the internet, and copies for use without it |
| `Core/Services/ReminderScheduler.swift` | Hands reminders to iOS |
| `Core/Services/MoneyWidgetFigures.swift` | Numbers for the money widget |

## Sections

Each folder in `AnoLife/Features/` has views, and a **store** that does all writing.

| Folder | Section | Store | Main view |
|---|---|---|---|
| `Dashboard` | Home | | `DashboardView`, top in `Faith/FaithView.swift` (`HomeHeader`) |
| `Planner` | AnoDay, plan | `ActivityStore`, `CategoryStore` | `MyDayView`, `PlanView`, `CategoriesView` |
| `Tasks` | AnoDay, tasks | `TaskStore` | `TaskListView` |
| `Goals` | AnoDay, goals | `GoalStore` | `GoalListView` |
| `Finance` | AnoFunds | `MoneyStore` | `MoneyView` |
| `Mind` | AnoMind | `MindStore` | `MindView` |
| `Mind/Discover` | Packs, trivia, article, import | `DiscoverStore` | `DiscoverView` |
| `Cinema` | AnoCinema | `CinemaStore` | `CinemaView`; one movie or series: `MovieDetailView`, `SeriesViews`, `EpisodeSheet`; the picture to share: `ShareTicket` |
| `Diary` | AnoDiary | `DiaryStore`, files in `DiaryFiles` | `DiaryView`, `DiaryEditorView` |
| `Faith` | AnoFaith | `FaithStore` | `FaithView` |
| `Assistant` | AnoAI | `AssistantService` | `AssistantView` |
| `Weather` | Weather | `WeatherStore` | `WeatherView` |
| `Mind/Books` | AnoMind, the user's PDFs | `BookStore`; the rules are in `Books.swift` | `ShelfView`, `BookReaderView`; pages and drawing: `BookPages` |
| `Backup` | Backup and restore, taking over what was written on the Mac | `BackupService`, `MediaBackup`, `BackupLock`, `MacInbox`, `MacLink` | `BackupView`, `MacLinkView` |
| `Reminders` | Permission and settings | | `ReminderSettingsView` |
| `Settings` | Settings | | `SettingsView`, `PaletteView`, `WidgetStatusView` |

AnoCinema in more detail: `CinemaService` asks TMDB, `CinemaCache` keeps lists for at most 170 days, `PosterLoader` keeps pictures, `CinemaFeed` fills the first page,
`CinemaHero` is the big poster.

### Every other file of the sections

| File in `AnoLife/Features/` | What |
|---|---|
| `Planner/ActivityEditorView.swift`, `PlanRow.swift` | Adding an activity; one line of the day's plan |
| `Tasks/TaskEditorView.swift`, `TaskRow.swift` | Adding a task; one task in a list |
| `Finance/TransactionViews.swift` | Income, expenses, repeating payments |
| `Finance/BudgetAndSavingViews.swift`, `InvestmentViews.swift`, `LoanViews.swift`, `MoneyReportView.swift` | Budgets and savings, investments and simulator, loans, reports |
| `Finance/MoneyHelpers.swift` | Typing amounts, choosing a currency and category |
| `Mind/NoteViews.swift`, `CardViews.swift`, `QuizViews.swift`, `SubjectViews.swift` | Notes, flashcards and review, quizzes, subjects |
| `Mind/Discover/TriviaView.swift`, `WikipediaView.swift` | Trivia, article of the day |
| `Cinema/MovieLibraryView.swift` | Watchlist, watched, favourites, collections, roulette |
| `Cinema/MovieNightViews.swift`, `MovieParts.swift`, `CinemaSettingsView.swift` | Movie nights, posters and stars, TMDB key |
| `Diary/DiaryCapture.swift` | Face ID, recording and playing a voice note, finding a place |
| `Diary/DiaryParts.swift` | Pictures, voice notes and videos in an entry |
| `Faith/FaithEntryViews.swift` | Intentions, journal, reflections, reading |
| `Assistant/AssistantSettingsView.swift` | Server, access code, provider and model |
| `Backup/BackupFolder.swift`, `BackupPasswordView.swift`, `BackupService+<Section>.swift` | The chosen folder, the password, one file for each section |
| `Reminders/ReminderPermission.swift` | Explains reminders before iOS asks |

Records: `TaskRecord`, `PlannerRecords` (activities, goals), `MoneyRecords`, `MindRecords`, `CinemaRecords`, `DiaryRecords`, `FaithRecords`, all in `AnoLife/Core/Database/`.

## Shared with the widgets

`AnoLifeShared/`

| File | What |
|---|---|
| `Palette.swift` | All colours, fonts, and the rose window made from the owner's name |
| `WidgetSkin.swift` | Colours and grounds of the widgets |
| `WidgetViews.swift`, `LockScreenViews.swift`, `QuoteWidgetView.swift`, `DiaryWidgetView.swift` | What the widgets show |
| `SharedContainer.swift` | Finds a way to share data, whatever the signature allows |
| `CompleteTaskIntent.swift` | Ticking a task on a widget |
| `Fonts/` | Unbounded and Grenze Gotisch, with their licences |

`AnoLifeWidgets/` only connects these views with iOS.

## Server

`backend/`, Laravel 13.

| File | What |
|---|---|
| `routes/api.php` | All addresses |
| `app/AI/Task.php` | The tasks, and what may be sent for each |
| `app/AI/Services/AIGateway.php` | Chooses a provider, steps in with another if allowed |
| `app/AI/Providers/` | Gemini and OpenRouter |
| `app/AI/Services/AIUsageTracker.php` | Counts and limits. Never stores questions or answers |
| `app/Console/Commands/ConnectPhone.php` | Makes and cancels access codes |
| `config/ai.php`, `.env.example` | Settings. The real `.env` exists only on the server |
| `deploy/install.sh` | Installs, updates and removes everything on a server |

## Page for the Mac

`mac/`, see [MAC.md](MAC.md#for-developers).

## Scripts and workflows

| File | What |
|---|---|
| `scripts/build-ios.sh` | Makes the IPA (Mac) |
| `scripts/check-ipa.py` | Checks an IPA (any computer) |
| `scripts/test-ios.sh` | All tests (Mac). `build` only builds, `run` only tests |
| `scripts/check-quotes.py` | Compares every quotation with its source |
| `.github/workflows/ios-build.yml` | Make IPA |
| `.github/workflows/ios-test.yml` | iOS tests, and the groups |
| `.github/workflows/backend-test.yml` | Tests of the server |
| `.github/workflows/mac-page.yml` | Builds and tests the page for the Mac |
