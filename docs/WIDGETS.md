# Widgets

| Widget | Sizes | Shows |
|---|---|---|
| Today | Small | Date, open and finished counts, next task, overdue count |
| AnoFunds | Small, medium, large | Income and expenses, balance, budgets, savings or loans, chosen under Edit Widget; only if allowed in Settings → Widgets |
| Learning | Small, medium | Daily challenge, streak, flashcards to review |
| AnoCinema | Small, medium | Next movie night, or a suggested movie; watchlist count |
| Quote of the day | Small, medium, Lock Screen rectangular | A quotation that changes daily, from everything, thinkers and leaders, or the Bible, chosen under Edit Widget; see [FAITH.md](FAITH.md) |
| AnoDiary | Small, medium, Lock Screen rectangular | Today's question and the days with an entry, never the text |
| Lock Screen: Tasks | Circular, rectangular, inline | Open tasks |
| Lock Screen: Coming up | Rectangular, inline | Overdue loans, then the next activity or reminder; names follow Settings → Reminders |
| Lock Screen: Weather | Circular, rectangular, inline | Above the clock only a symbol and the temperature; below it also chance of rain. Goes on with the saved forecast for up to seven days after AnoLife was last online |
| Tasks | Medium, large | Pending tasks; tap a circle to tick one off |

## How data reaches them

    app: database → widget-snapshot → widget
    widget: tap → pending-<task> → app → database

Only the app writes the snapshot, and each tap is a separate entry, so the two processes never
write to the same one. The widget hides a ticked
task at once; the database records it, with the time of the tap, when the app is next opened,
unless the task was changed in the app after the tap.
Until then a reminder for that task can still appear.

The database is not moved into the App Group ([decision 0005](decisions/0005-widgets-read-a-copy.md)).

## Look

Each Home Screen widget has the ground of its section (`WidgetGround`) and writes in the colours of `WidgetSkin`, both from
the set chosen in the app and in light and dark mode. Tasks stand on a plain card beside a blue panel. In StandBy iOS
leaves the ground away; the text then uses the colours for the dark.

## App Group

Preferred, but not always available. `SharedContainer` tries, in order:

1. the App Group folder;
2. a keychain group granted to both the app and the widget.

On 2026-12-24 the owner's iPhone 12 (Sideloadly, free Apple ID) showed the setup message with
0.2.0 build 7, so the App Group did not work there; other projects report that Sideloadly drops
it for free accounts. The keychain
fallback was then confirmed on the same iPhone with 0.2.1 build 8: both widgets show real tasks.
Settings → Widgets shows what was granted. Keychain entries can outlive a deleted app; they
are replaced when AnoLife runs again.

The group is `group.<bundle id>`, set in `ios/Config/AnoLife.entitlements` for both targets. Signing tools
may rename it, so the app reads the granted name from its provisioning profile.

## Refreshing

The app asks for a reload after each change to the tasks. Entries for the next three midnights
roll over the date and counts. iOS decides when a widget is actually redrawn.

## Testing

Unit tests cover the exchange, the counts and completion. `testWidgetPictures` renders the
layouts into the `screenshots` artifact. Adding a widget to the Home Screen and tapping it is
checked by hand on an iPhone.
