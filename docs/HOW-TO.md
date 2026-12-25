# How to make common changes

Recipes for developers and AI assistants. Read [AGENTS.md](../AGENTS.md) first. Paths without a folder are under `ios/`.

- [Change a text](#change-a-text)
- [Add a screen](#add-a-screen)
- [Store something new](#store-something-new)
- [Put it in the backup](#put-it-in-the-backup)
- [Add a setting](#add-a-setting)
- [Add a reminder](#add-a-reminder)
- [Add or change a widget](#add-or-change-a-widget)
- [Add a palette or change a colour](#add-a-palette-or-change-a-colour)
- [Add quotations](#add-quotations)
- [Add a learning pack](#add-a-learning-pack)
- [Use a service on the internet](#use-a-service-on-the-internet)
- [Change AnoAI](#change-anoai)
- [Add a UI test](#add-a-ui-test)
- [Use a newer Xcode](#use-a-newer-xcode)

## Change a text

1. Search for it: `grep -rn "the text" ios`.
2. Change it. Look in `AnoLifeUITests` whether a test looks for it, and in `docs/GUIDE.md` whether it is described.

## Add a screen

1. Make a new file in the folder of its section, `AnoLife/Features/<Section>/`. It belongs to the app at once.
2. Use the parts that exist:

   | For | Use |
   |---|---|
   | First page of a section, with art at the top | `SectionPage(section:title:)` |
   | Lists and forms | `BrandList`, `BrandForm` |
   | A heading with a card | `Panel("Title") { … }` |
   | Ways to other pages | `TileGrid { LinkTile(…) }` |
   | Buttons at the top | `BarItem` with `BarIcon` |
   | Main button | `.buttonStyle(.brand)` |
   | Way back from a section opened inside another | `.brandBack(.section)` |

3. Inside AnoCinema add `.inCinema()` to every destination and `.cinemaSheet()` to every sheet, or it is white in light mode.
4. Read with `@FetchRequest`. Write through a store. Show errors with `.errorAlert($errorMessage)`.
5. Add a way to it, a UI test with a picture, and a line in [GUIDE.md](GUIDE.md).

## Store something new

The owner's data depends on this. Do all steps.

1. **Copy the newest model:** in `AnoLife/Core/Database/AnoLife.xcdatamodeld/`, copy the folder `AnoLife N.xcdatamodel` to `AnoLife N+1.xcdatamodel`.
   **Never change a model that was given out.** `.xccurrentversion` names the newest one; [DATABASE.md](DATABASE.md) says which version had which model.
2. Edit the file `contents` in the new folder. Every attribute is optional or has a default. Every relationship is optional and has an inverse. No unique constraints.
3. Write the new name into `.xccurrentversion`.
4. Add the property to the record class in `AnoLife/Core/Database/*Records.swift` with `@NSManaged`.
5. Add the old model's name to the list in `PersistenceTests.testUpgradingFromOlderVersionsKeepsTheData`, and change the line that checks that the old model does not
   know the new thing.
6. Write a row in the table of [DATABASE.md](DATABASE.md).
7. Change the store, not the view, and test it in `AnoLifeTests`.
8. Put it in the backup, see below.

Only additions are simple. Renaming, splitting or changing a type needs a mapping: avoid it, and add a new attribute instead.

## Put it in the backup

A field that is not in the backup is lost on a new iPhone.

1. Format: `AnoCore/Sources/AnoCore/Backup.swift` or `Backup<Section>.swift`. Make a new field **optional**, so that older files can be read.
2. Raise `BackupDocument.currentVersion` and write in the comment above it what the new version adds. Older apps then refuse the file instead of losing data quietly.
3. A new list of its own: decode it only from that version on, as the lines in `init(from:)` do.
4. Extend `isConsistent`, so that a damaged file is refused.
5. Writing and restoring: `AnoLife/Features/Backup/BackupService.swift` or `BackupService+<Section>.swift`. Both directions.
6. Tests: `BackupTests` (an older file can still be read) and `BackupServiceTests.testBackupAndRestoreBringEverythingBack` (fill the new field there). Lists must have a
   fixed order, or the comparison fails by chance.
7. The page for the Mac: raise `NEWEST_FORMAT` in `mac/src/files.js` and show the new thing, see [MAC.md](MAC.md#for-developers).
8. Mention it in [GUIDE.md](GUIDE.md) under "In the backup".

## Add a setting

1. A key in `SettingsKey` (`Core/DesignSystem/Appearance.swift`).
2. `@AppStorage(SettingsKey.…)` in the view. Use the same default everywhere it is read.
3. Should it survive a new iPhone? Then add it to `BackupDocument.Settings`, `makeDocument` and `restore`.
4. Does a widget or reminder depend on it? Call `services.refresh()` when it changes.

## Add a reminder

1. A new case in `PlannedReminder.Kind` (`AnoCore/ReminderPlan.swift`). Its name becomes part of the notification's identifier: do not rename it later.
2. Plan it in `AppServices.plannedReminders()`. For something that repeats, plan seven days ahead, as for practices.
3. Give it a text in `ReminderScheduler.sync`. No amounts, no diary text: it is seen on the Lock Screen.
4. Decide what a tap opens: `userNotificationCenter(_:didReceive:)` in `AppServices`.
5. Test in `AppServicesTests` with `FakeNotifications`.

iOS keeps 64 notifications for an app. AnoLife uses the next 60.

## Add or change a widget

1. Data: extend `WidgetSnapshot` (`AnoCore`) with an **optional** field and fill it in `AppServices.makeSnapshot()`. A widget never opens the database.
2. Look: a view in `AnoLifeShared/WidgetViews.swift`. Use `@Environment(\.widgetSkin)` for colours and `WidgetGround` behind it.
3. Widget: `AnoLifeWidgets/AnoLifeWidgets.swift`, and add it to the bundle at the top.
4. Picture: `AppServicesTests.testWidgetPictures`. It draws light and dark mode.
5. Never change the `kind` of a widget that exists: it would disappear from the owner's Home Screen.
6. A row in the table of [WIDGETS.md](WIDGETS.md).

## Add a palette or change a colour

1. `AnoLifeShared/Palette.swift`. A palette has a colour for each section, the glass of the window and gold. The dark version is made by `adapted(toDark:)`.
2. `PaletteTests` checks that text can be read. Change the colour, not the test.
3. Look at the pictures `look-<palette>-<light|dark>-<section>` of the tests.
4. Never change the `id` of a palette: it is stored in the settings and backups.

## Add quotations

1. Find the text in a source that may be used: best a book on Project Gutenberg.
2. Copy it exactly into `AnoCore/Sources/AnoCore/QuoteTexts.swift`: `text|Name, Work`.
3. Add a new source to `scripts/quote-sources.json`.
4. Run `python3 scripts/check-quotes.py`. It downloads the sources and compares. "Not found" must be 0.
5. Bible verses are Douay-Rheims, with its own numbers for the Psalms. See [FAITH.md](FAITH.md).

## Add a learning pack

1. A new JSON file in `AnoLife/Resources/Packs/`, made like the others: `id`, `title`, `summary`, `symbol` (an SF Symbol), `lessons`, `cards`, `quiz` (one right and three
   wrong answers), `sources` (https). The app finds it by itself.
2. **Never change the `id` or the order** of a pack that was given out. The place of a card is part of its identity, and with it what the owner has learned. New cards go to the end.
3. `DiscoverStoreTests.testBundledPacksAreCompleteAndClean` checks it.
4. Check facts against the sources, and say in [DISCOVER.md](DISCOVER.md) what was checked. For religion use recognised texts and let somebody who knows them read it.

## Use a service on the internet

1. Read its terms: is personal use allowed, must it be named, how long may answers be kept?
2. Addresses and reading of answers go to `AnoCore`, so they can be tested without internet. One entry that cannot be read must not lose the others.
3. Fetch with `WebService`. Keep a copy with `OfflineCopy`, so the page is not empty without internet.
4. Say in simple words what went wrong (`discoverMessage`, `cinemaMessage`).
5. Write it into [SECURITY.md](SECURITY.md): who is contacted, and what they see.

## Change AnoAI

- App: `AnoLife/Features/Assistant/`. Server: `backend/app/AI/`. The tasks (`AITask`, `Task.php`) must have the same names on both sides.
- What may be sent for which task is decided **by the server** in `Task::allowedContext`. Never let prayer, diary or TMDB data through.
- Tests on the server: `cd backend && composer install && vendor/bin/pest`. They never contact a provider.
- A change on the server must be installed on the VPS, see [AI.md](AI.md).

## Add a UI test

1. A function `test…` in `AnoLifeUITests/AnoLifeUITests.swift`.
2. **Add its name to a group in `.github/workflows/ios-test.yml`.** Otherwise it never runs. Keep every group at about ten minutes.
3. More in [TESTING.md](TESTING.md#writing-tests).

This lists tests that are in no group:

```bash
grep -oE "func test[A-Za-z]+" ios/AnoLifeUITests/AnoLifeUITests.swift | cut -c6- | while read t; do grep -q "$t" .github/workflows/ios-test.yml || echo "missing: $t"; done
```

## Use a newer Xcode

1. Look at the [list of GitHub's machines](https://github.com/actions/runner-images) for the names.
2. Change `DEVELOPER_DIR` in `ios-build.yml` and `ios-test.yml` (it is there twice), and `runs-on` if needed.
3. Run all tests and look at **all** pictures: a new iOS often changes bars and buttons.
4. Keep iOS 17 as the oldest version, unless the owner agrees. New things need `if #available`.
