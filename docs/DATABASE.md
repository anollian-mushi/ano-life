# Database

Model: `ios/AnoLife/Core/Database/AnoLife.xcdatamodeld`.

## Entities

**TaskRecord**: `id`, `title`, `notes`, `priorityRaw` (0 low, 1 normal, 2 high),
`isCompleted`, `completedAt`, `dueDate`, `reminderAt` (model 2), `createdAt`, `updatedAt`. `category`, `recurrence` (such as `weekly/2` or `monthly/1/31`) and `nextOccurrenceID` (model 3).
Completing a repeating task creates the next one; unticking removes it again unless it was changed.

**ActivityRecord**: a planned block of time with `startAt`, `endAt` and `reminderMinutes` (-1 for none).

**GoalRecord** has many **MilestoneRecord** (deleted with the goal). `completedAt` marks both as done.

**AnoMind**: SubjectRecord (objectives and sessions are deleted with it; notes, cards and quizzes
are kept), NoteRecord (attachments; links to other notes), CardRecord (ReviewRecord), QuizRecord
(QuestionRecord, AttemptRecord). Large attachments are kept in separate files by Core Data.

**AnoFunds**: TransactionRecord, RepeatingRecord, BudgetRecord, SavingRecord (has many
ContributionRecord), InvestmentRecord. Amounts are decimal **text**, because SQLite would store them
as binary floating point. Currencies are never mixed in a total. LoanRecord (with RepaymentRecord)
is never counted as income or expense; it changes the balance only if the user says so. Yearly interest
is simple interest on the original amount, counted by day until the loan is closed. A starting balance is a transaction
of its own kind, so it is not counted as income.

**AnoCinema**: MovieRecord (one per TMDB number; ViewingRecord), CollectionRecord, NightRecord
(CandidateRecord). A movie is removed once nothing about it is left. `detailsData` is a temporary
copy of TMDB's information, see [CINEMA.md](CINEMA.md).

**AnoFaith**: FaithEntryRecord (`kind`: intention, journal, reflection or reading), PracticeRecord
(`weekdays` has one bit per day, Sunday lowest) with one PracticeDayRecord for each day it was done.

**AnoDiary**: DiaryEntryRecord with DiaryMediaRecord; the media files are outside the database, see [DIARY.md](DIARY.md).

`dueDate` represents a calendar day, stored as noon in the time zone where it was set, so ordinary
time-zone changes do not move it to another day. Dates saved before 0.3.0 keep their original time.
Reminders are exact moments.

## Rules (needed for CloudKit)

- Every attribute is optional or has a default.
- No unique constraints; identity is the `id` UUID.
- Relationships must be optional and have inverses.

## Migrations

| Model | App version | Change |
|---|---|---|
| `AnoLife` | 0.1.0 | Tasks |
| `AnoLife 2` | 0.2.0 | Adds `reminderAt` (lightweight) |
| `AnoLife 3` | 0.3.0 | Adds `category`, `recurrence`, `nextOccurrenceID`; activities, goals, milestones (lightweight) |
| `AnoLife 4` | 0.4.0 | Adds the AnoFunds entities (lightweight) |
| `AnoLife 5` | 0.5.0 | Adds the AnoMind entities (lightweight) |
| `AnoLife 6` | 0.6.0 | Adds loans and repayments (lightweight) |
| `AnoLife 7` | 0.7.0 | Adds the AnoCinema entities (lightweight) |
| `AnoLife 8` | 0.8.0 | Adds the AnoFaith entities (lightweight) |
| `AnoLife 9` | 0.9.0 | Adds the AnoDiary entities (lightweight) |
| `AnoLife 10` | 0.10.0 | Adds episodes, `isFinished` and `isPaused` to movies (lightweight) |
| `AnoLife 11` | 0.12.0 | Adds `stars` and `note` to episodes (lightweight) |
| `AnoLife 12` | 0.13.0 | Adds books (the user's PDFs) and their marks (lightweight) |

Never edit a shipped model version. Add a new `.xcdatamodel` version and prefer
lightweight migration (enabled). A migration test with a store from the previous version
is required for each new version. Once CloudKit is in Production, changes must be additive.

## Safety

If the store cannot be opened the app shows an explanation and leaves the files alone.
It never deletes or recreates a database.

## Widgets

Widgets never open this database. They read a small copy of the tasks: see
[WIDGETS.md](WIDGETS.md).
