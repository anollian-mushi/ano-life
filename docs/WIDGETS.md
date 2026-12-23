# Widgets

| Widget | Sizes | Shows |
|---|---|---|
| Today | Small | Date, open and finished counts, next task, overdue count |
| Tasks | Medium, large | Pending tasks; tap a circle to tick one off |

## How data reaches them

    app: database → widget-snapshot.json → widget
    widget: tap → pending-completions/<task>.json → app → database

Both files are in the App Group folder. Only the app writes the snapshot, and each tap is a
separate file, so the two processes never write to the same file. The widget hides a ticked
task at once; the database records it, with the time of the tap, when the app is next opened.
Until then a reminder for that task can still appear.

The database is not moved into the App Group ([decision 0005](decisions/0005-widgets-read-a-copy.md)).

## App Group

`group.<bundle id>`, set in `ios/Config/AnoLife.entitlements` for both targets. Signing tools
may rename it, so the app reads the granted name from its provisioning profile.

## Refreshing

The app asks for a reload after each change to the tasks. Entries for the next three midnights
roll over the date and counts. iOS decides when a widget is actually redrawn.

## Testing

Unit tests cover the exchange, the counts and completion. `testWidgetPictures` renders the
layouts into the `screenshots` artifact. Adding a widget to the Home Screen and tapping it is
checked by hand on an iPhone.
