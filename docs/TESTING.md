# Testing

## The tests that run by themselves

| Group | What it checks | Where |
|---|---|---|
| `AnoCoreTests` | The rules: dates, money, loans, series, flashcards, backups format | `ios/AnoCore/Tests` |
| `AnoLifeTests` | Saving, database upgrades, backup and restore, reminders, widgets, encryption, colours that can be read | `ios/AnoLifeTests` |
| `AnoLifeUITests` | A robot finger taps through the real app and takes pictures | `ios/AnoLifeUITests` |
| Backend tests | AnoAI's server, with invented answers | `backend/tests` |

**iOS tests** builds the app once and then runs five groups side by side: `core` (the first two rows) and `screens-1` to `screens-4`.
A full run takes about 35 minutes. Most of that is starting the simulated iPhones. The groups are written in
`.github/workflows/ios-test.yml`.

### Start them

- **By itself:** with every push that changes the app.
- **By hand:** GitHub → Actions → **iOS tests** → Run workflow.
- **With an app file:** **Make IPA** with "Run all tests too".

### Run only some, while working

End the commit message with the names of groups or tests:

    Repair the watchlist [test: core testRatingAMovieAndVotingOnANight]

A wrong name stops the run with "No such group or test". A version for the owner always needs a full run.

### Run them on your own computer

    swift test --package-path ios/AnoCore        # rules only; Linux or Mac with Swift
    ./scripts/test-ios.sh                         # everything; Mac with Xcode
    SUITE=AnoLifeTests ./scripts/test-ios.sh      # one part
    SUITE="AnoLifeUITests/AnoLifeUITests/testEveryTabOpens" ./scripts/test-ios.sh

## Reading a red run

1. Open the red job and look for a line with `error:`. It names the test, the file and the line.
2. Download `test-results-<group>`. `test.log` has everything; the `.xcresult` opens in Xcode.
3. Download `screenshots-<group>`. The pictures show the app at that moment.
4. Decide: **is the app wrong or is the test wrong?** Read the last steps before the error (`Tap …`, `Waiting …`). A test that
   tapped the wrong button is a wrong test. A button that is not there is probably a wrong app.
5. Repair the cause. Never delete the test or make it check less.

| What you see | What it usually is |
|---|---|
| `The operation was canceled` after 70 minutes | A slow machine. Look when the test began: if it had just started, run it again |
| `App animations complete notification not received` | The simulator waits up to a minute after the keyboard opened. It makes tests slow, not wrong. Seen now and then on different pages |
| `Neither element nor any descendant has keyboard focus` | The test typed before the cursor was there. Use the helper `type(_:into:)`, which waits |
| `No matches found` for something far down | The page was not scrolled there, or a lazy list has not made it yet |
| A test passes alone and fails with others | Something was left behind by another test, such as a saved list |
| `No such process` for `mediaanalysisd` | Not important. The workflow switches off a service that slows the simulator |

## Writing tests

- UI tests start the app with `-uiTestStore <name>`: a database of their own. The app also clears saved movie lists then.
- Answers from the internet are invented: a test gives them in `uiTestAnswers` as a list of addresses and answers
  (`LaunchOptions.testWeb`). No test may use the real internet, a real key or real data.
- Find a control by the name that VoiceOver reads. If it has none, give it one: that helps blind people too.
- Wait with `waitForExistence`, never with a fixed pause.
- Take a picture of every new screen with `attachScreenshot(app, "name")`.
- `testWidgetPictures` draws every widget in light and dark mode.

## Checks by hand on the iPhone

Tests cannot do these. Do them after a big change. It takes about 15 minutes.

**First**
- [ ] A new backup is in iCloud Drive (open the Files app and look)
- [ ] After the update, your tasks, money, notes, diary and movies are still there
- [ ] Settings → About shows the new version

**Every section**
- [ ] AnoDay: add a task with a reminder in 2 minutes. Does it come? Tick it and untick it
- [ ] AnoFunds: add an expense and an income. Is the balance right? Delete them again
- [ ] AnoMind: write a note, review some flashcards
- [ ] AnoCinema: search a movie and a series, tick an episode, look at Continue watching
- [ ] AnoDiary: does it ask for Face ID? Write an entry with a photo and a voice note, and play the note
- [ ] AnoFaith: tick a practice on Home
- [ ] AnoAI: ask one question
- [ ] Weather: does it show today?

**Around it**
- [ ] Widgets: do they show the right things? Tick a task on the widget, open the app: is it ticked?
- [ ] Light and dark mode: can you read everything?
- [ ] Airplane Mode: does the app open and work?
- [ ] Close the app completely and open it again

**Twice a year**
- [ ] Restore a backup on another iPhone, or make a backup, restore it on the same iPhone and compare. Use **Undo last restore** if something is wrong
- [ ] Make a media backup and look into the folder `AnoLife Media`
