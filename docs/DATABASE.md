# Database

Model: `ios/AnoLife/Core/Database/AnoLife.xcdatamodeld`.

## Entities

**TaskRecord**: `id`, `title`, `notes`, `priorityRaw` (0 low, 1 normal, 2 high),
`isCompleted`, `completedAt`, `dueDate`, `reminderAt` (model 2), `createdAt`, `updatedAt`. No relationships yet.

`dueDate` represents a calendar day. It is stored as an instant, so after a large time-zone
change it can show as the neighbouring day. Milestone 4 (reminders) replaces it with
explicit date components, using a new model version.

## Rules (needed for CloudKit)

- Every attribute is optional or has a default.
- No unique constraints; identity is the `id` UUID.
- Relationships must be optional and have inverses.

## Migrations

| Model | App version | Change |
|---|---|---|
| `AnoLife` | 0.1.0 | Tasks |
| `AnoLife 2` | 0.2.0 | Adds `reminderAt` (lightweight) |

Never edit a shipped model version. Add a new `.xcdatamodel` version and prefer
lightweight migration (enabled). A migration test with a store from the previous version
is required for each new version. Once CloudKit is in Production, changes must be additive.

## Safety

If the store cannot be opened the app shows an explanation and leaves the files alone.
It never deletes or recreates a database.

## Widgets

Widgets never open this database. They read a small copy of the tasks: see
[WIDGETS.md](WIDGETS.md).
