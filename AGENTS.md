# Instructions for AI assistants

You are working on **AnoLife**, a personal life app for iPhone. Read this file completely before you change anything. It is written
for any AI tool (Claude Code, Codex, Copilot, Cursor and others) and for any developer who joins.

Then read the document for the part you will touch:

| You want to | Read |
|---|---|
| Find the file that does something | [docs/CODE-MAP.md](docs/CODE-MAP.md) |
| Follow steps for a common change | [docs/HOW-TO.md](docs/HOW-TO.md) |
| Avoid mistakes that were already made here | [docs/LESSONS.md](docs/LESSONS.md) |
| Run, read or repair tests | [docs/TESTING.md](docs/TESTING.md) |
| Make an app file | [docs/MAKE-AN-IPA.md](docs/MAKE-AN-IPA.md) |
| Change how something looks | [docs/DESIGN.md](docs/DESIGN.md), [docs/BRAND.md](docs/BRAND.md) |
| Change what is stored | [docs/DATABASE.md](docs/DATABASE.md) |
| Know why something is the way it is | [docs/decisions/](docs/decisions/) |

## 1. The project in one minute

- **What:** plans and tasks (AnoDay), money (AnoFunds), notes and learning (AnoMind), movies and series (AnoCinema), a diary
  (AnoDiary), prayer (AnoFaith), an assistant (AnoAI), widgets, reminders, backups.
- **For whom:** one person, the owner, on an iPhone 12. It is in daily use with real data. **Losing that data is the worst thing you can do.**
- **How:** Swift, SwiftUI, Core Data, iOS 17 or later. No third-party packages. Everything is on the phone and works without
  internet, except movie search, weather, trivia, the daily article and AnoAI.
- **AnoAI's server:** `backend/`, Laravel, runs on the owner's own server. It keeps the AI keys away from the app.
- **No Mac needed for development:** GitHub Actions builds and tests everything.
- **Installing:** Sideloadly with a **free Apple ID**. There is no paid developer account, so no TestFlight, App Store, CloudKit or push.

## 2. The owner

- Not a programmer, often on the phone, and may dictate messages. Write **short, simple English**. No jargon, no code in messages
  unless they must type it, and then as one block to copy.
- Installs with a cable, so **do not send many app files**. Give one only when it is worth installing.
- Says what looks wrong with a screenshot. Look at the whole picture, also at what they did not mention.
- Wants honesty: say what is not tested, what failed and what you are not sure about. Never say "done" for something you did not check.
- Wants to see pictures of a new design **before** getting the app file. The approved pictures are the measure. Do not simplify them.
- Ask before: a paid service, a new bundle ID, a new dependency, deleting anything, a change to how data is kept.

## 3. Rules that must never be broken

### Data
1. **Never edit a database model that was given out.** Add a new version. See [HOW-TO: store something new](docs/HOW-TO.md#store-something-new).
2. **Never change `APP_BUNDLE_ID`** (`com.anodomino.anolife`). iOS would show an empty, second app.
3. Never delete or recreate the database when it cannot be opened.
4. Everything the user can enter must be in the backup, and older backups must stay readable. A new backup version also needs a change in `mac/`, see [MAC.md](docs/MAC.md#for-developers).
5. Never tell the owner to delete the app to solve a problem.

### Secrets
6. **This repository is public.** Nothing private may be committed: no keys, tokens, certificates, provisioning profiles, `.env` files,
   passwords, server addresses, real names, real money or diary text. Tests and screenshots use invented data.
7. AI provider keys live only in `.env` on the server. The TMDB key and AnoAI's access code are typed by the owner in the app and
   kept in the iPhone's keychain. They are never in the app, in backups or in logs.
8. Do not ask the owner to paste a key into a chat. If they do, tell them to replace it, and do not repeat it.

### Content
9. **Never add a quotation from memory.** Each one is copied from a source and checked by `scripts/check-quotes.py`.
10. Do not invent Church teaching or liturgical information.
11. Nothing from TMDB may reach AnoAI: TMDB's terms do not allow AI use. Its logo and sentence must stay visible.
12. Never cut the letters out of the logo and never type the name ANODOMINO or its motto as part of the logo in another font. See [BRAND.md](docs/BRAND.md).
13. AnoAI gets only what the user attached, never prayer or diary text. It cannot change anything by itself.
14. Money is never moved, and nothing about money appears on the Lock Screen.

### Work
15. No fake features, sample data or empty buttons in the app. Leave out what is not built.
16. **Never make a test pass by switching it off** or by checking less. Find out whether the app or the test is wrong, and say which.
17. Do not work around Apple's signing rules.

## 4. How the code is built

```
ios/
  AnoCore/          rules without a screen: dates, money, series, backups format. A Swift package that also runs on Linux
  AnoLife/          the app
    App/            start, the five tabs, the bar at the bottom
    Core/Database/  Core Data model and record classes
    Core/DesignSystem/  colours, headers, buttons, cards
    Core/Services/  keeps widgets and reminders up to date
    Features/       one folder for each part of the app
    Resources/      icons, learning packs
  AnoLifeShared/    used by the app and the widgets: palettes, fonts, widget views
  AnoLifeWidgets/   the widgets
  AnoLifeTests/     tests of stores and services
  AnoLifeUITests/   tests that tap through the app
  Config/           bundle ID, version, Info.plist files, entitlements
backend/            AnoAI's server (Laravel)
mac/                a page that shows backups on the owner's Mac (plain JavaScript)
scripts/            build, test and check scripts
.github/workflows/  what GitHub does by itself
docs/               all documents
```

**The flow of data**

    a tap → View → Store → checks in AnoCore → Core Data save
                                                    ↓
              View reads with @FetchRequest and updates itself
                                                    ↓
              AppServices writes the copy for widgets and plans reminders

- **Views** never change records directly. They call a **store** (`TaskStore`, `MoneyStore`, `CinemaStore` …). A store checks the
  input, saves with `saveOrRollback()` and throws when something is wrong.
- **Rules** that need no screen go into `AnoCore`, with a test. That is the quickest thing to test.
- **Widgets** never open the database. They read a small copy, see [WIDGETS.md](docs/WIDGETS.md).
- Xcode uses folders that follow the disk. **A new file in the right folder is part of the app.** You do not need to edit `project.pbxproj`.

## 5. Style

- Write the least code that does the job. No layers, options or helpers "for later".
- Follow the code around you: names, spacing, how errors are shown (`errorAlert`), how forms look (`BrandForm`, `BrandList`, `Panel`).
- Comments say **why**, in simple English, only where the code does not show it.
- The app speaks simple British English ("Favourite", "Colours") and says what to do next.
- Every control needs a name for VoiceOver. UI tests find controls by that name.
- Amounts are decimal text in the database, never floating point.
- A task's due date is a day (stored as noon). A reminder is an exact moment.
- Section names have "Ano" (AnoDay, AnoFunds). Things inside a section have plain names (Tasks, Budgets).
- Commit messages: one sentence that says what is better for the user. Add an entry in [CHANGELOG.md](CHANGELOG.md).

## 6. How to work, step by step

1. **Understand.** Read the documents above and the code you will change. Look for the same thing elsewhere: a mistake in one
   list is often in the others too.
2. **Change** the rules in `AnoCore` first, then the store, then the screen.
3. **Test on Linux** if you can: `swift test --package-path ios/AnoCore`. Without a Mac, check the grammar of the other files with
   `swiftc -frontend -parse File.swift`. It finds typing mistakes, not wrong types.
4. **Add tests.** A rule gets a test in `AnoCoreTests`, a store in `AnoLifeTests`, a new way through the app in `AnoLifeUITests`.
   **A new UI test must also be added to a group in `.github/workflows/ios-test.yml`,** or it never runs.
5. **Push** to the working branch. While you work, name the tests you need at the end of the commit message: `[test: core testFollowingASeries]`.
   Use `[skip ci]` for documents only.
6. **Look at the pictures.** The tests save screenshots (artifact `screenshots-…`). Many mistakes can only be seen: text that is
   cut off, white edges, colours that are hard to read. Look at light mode and dark mode.
7. **Update** the documents, `CHANGELOG.md` and, if something new can be used, [docs/GUIDE.md](docs/GUIDE.md).
8. **Report** in simple words: what changed, what was tested, what was not, what the owner should check on the iPhone.

### What GitHub does

| Workflow | When | What |
|---|---|---|
| **Make IPA** (`ios-build.yml`) | every push that changes the app, or by hand | builds the app file and checks it |
| **iOS tests** (`ios-test.yml`) | the same, or by hand, or from Make IPA | builds once, then five groups of tests side by side, about 35 minutes |
| **Backend tests** (`backend-test.yml`) | a push that changes `backend/` | tests the server with SQLite and PostgreSQL |
| **Mac page** (`mac-page.yml`) | a push that changes `mac/`, the palettes or the quotations | builds and tests the page for the Mac |

The owner plans to make the repository private. Then nothing runs by itself, and every Mac minute counts: start only what is needed, by hand.

A push stops the older runs of the same branch. If a run matters, wait for it or use `[skip ci]`.

## 7. Giving out a version

1. Raise `MARKETING_VERSION` in `ios/Config/AnoLife.xcconfig`. Small repairs raise the last number, new things the middle one.
2. All tests must pass **on exactly this commit**: a push without a `[test: …]` tag, or Make IPA with tests.
3. Look at the screenshots of everything that changed. Send new designs to the owner first.
4. `python3 scripts/check-ipa.py <file> <version>` must say that everything is as it should be. Make IPA does this by itself.
5. Write in `CHANGELOG.md` what is new.
6. Tell the owner: make a backup, install over the old app with the same Apple ID, what is new, what to check, what is not perfect.

## 8. What no test here can check

Say so and ask the owner to try it on the iPhone: Face ID, recording a voice note, finding a place, real posters from TMDB, a real
answer from AnoAI, widgets on a real Home Screen, reminders at the right time, how smooth it feels, backups in iCloud Drive.

## 9. State of the project

See the table in [README.md](README.md) and the newest entries in [CHANGELOG.md](CHANGELOG.md). Open wishes are in
[docs/ROADMAP.md](docs/ROADMAP.md). Keep these three up to date: they are the memory of the project. A chat is forgotten, a file is not.
