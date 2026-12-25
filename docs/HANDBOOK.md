# Your handbook

How to look after AnoLife yourself, in simple words. You do not need to be a programmer.

**Using the app** is explained in [GUIDE.md](GUIDE.md). This book is about **the project**: where things are, how to change something, how to
get help from an AI, and what to do when something breaks.

1. [What you have](#1-what-you-have)
2. [The three safety rules](#2-the-three-safety-rules)
3. [Words you will see](#3-words-you-will-see)
4. [Find your way on GitHub](#4-find-your-way-on-github)
5. [Change something small yourself](#5-change-something-small-yourself)
6. [Let an AI change something](#6-let-an-ai-change-something)
7. [Get the new app](#7-get-the-new-app)
8. [Undo a change](#8-undo-a-change)
9. [When something is wrong](#9-when-something-is-wrong)
10. [What to do every week, month and year](#10-what-to-do-every-week-month-and-year)
11. [If you want to stop or start again](#11-if-you-want-to-stop-or-start-again)

## 1. What you have

| Part | Where it is | What happens if you lose it |
|---|---|---|
| **The app** | On your iPhone | Install it again from the IPA file |
| **Your data** | Only on your iPhone, and in your backups | **Gone for ever without a backup** |
| **The code** | This repository on GitHub | Everything else can be made from it |
| **AnoAI's server** | Your own VPS | Install it again; only AnoAI stops, the rest works |
| **Your keys** | TMDB key and access code in the iPhone; AI keys on the VPS | Make new ones |

The code and your data are two different things. **Your tasks, money and diary are not on GitHub.** Nobody can see them there.

## 2. The three safety rules

1. **Never delete the app** to repair or update it. Its data goes with it.
2. **Always install with the same Apple ID.** With another one you get a second, empty AnoLife.
3. **Make a backup before every update,** and every week.

And one for the code: **this repository is public.** Never put a password, a key, your address or your real money in it. If it happens
by mistake, deleting it is not enough, because old versions stay. Make a new key or password at once.

## 3. Words you will see

| Word | Meaning |
|---|---|
| Repository (repo) | The folder with all code and documents, on GitHub |
| Commit | One saved change, with a sentence that says what changed |
| Branch | A line of work. This project has one, and it is also the main one |
| Push | Sending commits to GitHub |
| Pull request | A proposal for a change that you can look at before you accept it |
| Actions, workflow, run | Work that GitHub does for you, such as making the app |
| Artifact | A file that a run made and that you can download |
| IPA | The app file for the iPhone |
| Unsigned | The IPA has no signature yet. Sideloadly signs it with your Apple ID |
| Sideloadly | The program on your computer that puts the IPA on the iPhone |
| VPS | Your own server on the internet |
| API key | A long password that lets a program use a service, such as TMDB |

## 4. Find your way on GitHub

Open the repository on github.com.

| Tab or folder | What you find |
|---|---|
| **Code** | All files. The first page shows README.md |
| **Actions** | Runs: making the app, tests. Green is good, red needs attention |
| **docs/** | All documents, also this one |
| **CHANGELOG.md** | What is new in every version |
| **ios/** | The app |
| **backend/** | AnoAI's server |

To look at an old state, open **Code** and tap the clock with the number of commits. Every change is there, with its date.

## 5. Change something small yourself

You can change a text, a quotation or a learning card on the website, also from the phone. GitHub then builds and tests the app by itself.

**The steps are always the same:**

1. Open the file on GitHub.
2. Tap the **pencil**. (If you do not see it, use the desktop site.)
3. Change only what you want to change. Leave quotes `"`, commas and brackets where they are.
4. Tap **Commit changes…**. Write in one sentence what you changed, then **Commit changes**.
5. Look at **Actions** after about 45 minutes. Green: [get the new app](#7-get-the-new-app). Red: [undo it](#8-undo-a-change).

**Where things are:**

| You want to change | File | Be careful |
|---|---|---|
| The version number | `ios/Config/AnoLife.xcconfig`, line `MARKETING_VERSION` | Never touch `APP_BUNDLE_ID` |
| A learning card, lesson or quiz question | `ios/AnoLife/Resources/Packs/` | Add new cards **at the end** of the list. Never change their order, or you lose what you learned |
| A question of the diary | `ios/AnoCore/Sources/AnoCore/Diary.swift` | |
| A colour | `ios/AnoLifeShared/Palette.swift` | Colours are written as `0x` and six signs, such as `0xE8A030`. A test checks that text can be read |
| A quotation | `ios/AnoCore/Sources/AnoCore/QuoteTexts.swift` | Better ask an AI: every quotation must be checked against its source |
| A text on a screen | Search for the text: open **Code**, press the search field at the top, type a part of it in quotes | Some tests look for texts. If a test turns red, the test needs the new text too |

**Example:** to change the text "Nothing planned. Tap + to add an activity.", search for `"Nothing planned. Tap"`, open the file it finds,
tap the pencil, change the words between the quotes and commit.

For anything bigger, let an AI do it.

## 6. Let an AI change something

Any good coding AI can work on this project: Claude Code, Codex, GitHub Copilot, Cursor and others. It needs access to the repository. The
file [AGENTS.md](../AGENTS.md) tells it all rules.

**Start every new chat with this:**

> This is my iPhone app AnoLife. Read AGENTS.md completely first, then the documents it names for this work. I am not a programmer, so
> explain things in simple English. Do not change anything until you have told me your plan.

**Then say what you want.** Good requests say what you see, what you want, and where:

| Instead of | Better |
|---|---|
| "The money page is bad" | "On AnoFunds the number is cut off when it has more than 7 digits. Here is a screenshot. It should always fit." |
| "Add sports" | "I want to write down my training: what, how long, how it felt. On which page would you put it? Show me a picture first." |
| "Fix it" | "Since version 0.10.0 the diary does not ask for Face ID. Find out why before you change something." |

**Ready texts to copy**

*Repair something:*
> Something is wrong: [what you did, what happened, what should happen]. My version is [Settings → About]. Find the cause first and tell me.
> Then repair it, add a test that would have found it, and look at the pictures of light and dark mode.

*Add something new:*
> I want: [what and why]. First ask me what is not clear. Then show me a picture of how it would look. Build it only when I say yes. Everything
> new must be in the backup, and my old data must stay.

*Get a new version:*
> Prepare a new version as AGENTS.md section 7 says. Tell me what is new, what you tested, what you could not test and what I should check.

*A second opinion:*
> Look at the last changes in this repository. Look for mistakes that could lose my data, show private things or break the app. Only report, do not change anything.

*After a new iOS or Xcode:*
> A new iOS version came out. Check whether AnoLife still builds and passes all tests with the newest Xcode on GitHub, and repair what does not work.

**Watch out for this.** Stop and ask if an AI

- wants to delete the app, the database or old model versions,
- wants to change the bundle ID,
- asks you to paste a key into the chat,
- switches tests off to make them green,
- says that something is finished but cannot tell you how it was tested.

## 7. Get the new app

Step by step in [MAKE-AN-IPA.md](MAKE-AN-IPA.md). In short: **Actions → Make IPA → Run workflow**, wait until it is green, download **AnoLife-IPA**, make a
backup in the app, install over the old app.

## 8. Undo a change

**On the website:** open the commit (Code → the clock → the commit) and tap **Revert** if you see it. If you do not see it, ask an AI:

> Undo the commit [its number or its sentence] with a new commit that turns it back. Do not delete history.

**The app on your iPhone:** install the last IPA that worked, over the new one. If the newer version had changed how data is stored, the older app shows
"Your data could not be opened". Do not delete it: your data is untouched. Install the newer version again.

That is why it is good to **keep the last two or three IPA files** in iCloud Drive.

## 9. When something is wrong

First look at the table in [GUIDE.md](GUIDE.md#when-something-goes-wrong). It has the usual problems with the app.

If that does not help:

1. **Do not delete the app.**
2. Make a backup, if the app still opens.
3. Take a screenshot.
4. Write down: what you did just before, the version (Settings → About), and whether it happens every time.
5. Give all of that to an AI, with the text "Repair something" above.

| Problem with the project | What to do |
|---|---|
| A run in Actions is red | See [When it is red](MAKE-AN-IPA.md#when-it-is-red) |
| The download is no longer there | Downloads end after 90 days. Make a new IPA |
| "Run workflow" is not there | You are not signed in, or you use GitHub's phone app. Use the browser |
| AnoAI does not answer | GUIDE.md, part "AnoAI's server" |

## 10. What to do every week, month and year

| When | What |
|---|---|
| **Every week** | Install the IPA again, because a free Apple ID lasts 7 days. Make a backup. Open the app at least once, so that reminders are planned |
| **Every month** | Media backup of the diary. Look whether the backup files are really in iCloud Drive. Update the VPS: `apt update && apt upgrade` |
| **Every half year** | Copy a backup to a second place, such as your computer. Do the checks in [TESTING.md](TESTING.md#checks-by-hand-on-the-iphone) |
| **In autumn** | A new iOS comes out. Wait some weeks before you update. Ask an AI to check the app with the newest Xcode |

## 11. If you want to stop or start again

- **Making the repository private** is a good idea when most work is done. Making app files then uses a small free amount each month: see
  [If the repository is private](MAKE-AN-IPA.md#if-the-repository-is-private).
- **The app keeps working** without any more changes, as long as you install it again every 7 days and iOS does not change too much.
- **With a paid Apple Developer account** the app would last a year instead of 7 days, and real syncing through iCloud would be possible. Nothing in the
  app needs it today.
- **After a long pause,** give an AI this text: "Read AGENTS.md, README.md, CHANGELOG.md and docs/ROADMAP.md. Tell me in simple English where the project stands and what
  you would check first."
- **To move to a new iPhone:** [GUIDE.md](GUIDE.md#restore-or-move-to-a-new-iphone).
