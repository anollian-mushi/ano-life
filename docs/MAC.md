# AnoLife on your Mac

A page that shows everything from your iPhone on the big screen: plans, tasks, money, notes, flashcards, movies, series, diary and prayer.
**It only shows.** You still write on your iPhone. Writing on the Mac is the next step, see [ROADMAP.md](ROADMAP.md).

## Set it up once

You need **Google Chrome** on the Mac, and the same Apple ID for iCloud on Mac and iPhone.

1. **On the iPhone:** AnoLife → Settings → Backup and restore → **Back up now**. The folder must be in iCloud Drive.
2. **On the Mac:** open **Finder → iCloud Drive** and look for that folder. Click it with the right button and choose **Keep Downloaded**, so that new backups arrive by themselves.
3. Put the file **AnoLife.html** somewhere you will find it, for example in Documents. It does not need internet.
4. Click it with the right button → **Open With → Google Chrome**.
5. Click **Choose the folder**, and choose the folder of your backups. Chrome asks whether the page may see it: **Allow**.
6. If your backup has a password, type it.

Next time: open the file and click **Open "…"**. Chrome may ask again whether the page may see the folder.

**To see something new:** make a backup on the iPhone. The page looks for a newer one every minute, and when you come back to it. iCloud can need some minutes.

## Good to know

- **Search everything:** ⌘F, or the field at the left.
- **Photos and voice notes** of the diary appear when you have also made a media backup (Backup and restore → Photos and voice notes) in the same folder.
- **Posters** are not shown, because they are not in your backup. Movies have a coloured card with their name.
- **Colours** follow your iPhone: the palette, and light or dark. With "System" the Mac decides.
- **Safari** cannot open folders. There you can only open a single backup file each time.

## Is it safe?

- The page sends nothing. It is not even allowed to contact the internet, and Chrome enforces that.
- It cannot change your backups: it asks only for reading.
- **Your diary has no Face ID here.** Everybody who can use your Mac account can open the folder. Set a backup password in AnoLife, and do not let the Mac remember it if others use it.
- "Remember it on this Mac" keeps the password in Chrome in a form that cannot be read out, but that can open your backups. Other pages that you open from files on this Mac could use it too.

## When something does not work

| What you see | What to do |
|---|---|
| "There is no backup in this folder" | Choose the folder that the iPhone uses: AnoLife → Settings → Backup and restore shows its name |
| "still in the cloud" or "has not downloaded" | In Finder, click the cloud beside the newest backup, wait, then open the page again |
| "That password does not open this backup" | Use the backup password from AnoLife, not your Apple ID or Mac password |
| "comes from a newer AnoLife" | Get a new AnoLife.html, see below |
| It shows old things | Look at the bottom left which backup is open. Make a new one on the iPhone |
| Only one button, "Open a single backup file" | You are in Safari or another browser. Use Google Chrome |

## Get a new version of the page

GitHub → **Actions → Mac page** → the newest green line → Artifacts → **AnoLife-for-Mac**.

---

# For developers

Everything is in `mac/`. No packages and no framework: plain JavaScript, put into one file by Python.

    python3 mac/build.py            # build/AnoLife.html
    python3 mac/build.py --demo     # also build/AnoLife-Demo.html with invented data
    node mac/tests/test.mjs         # tests; needs Playwright with Chromium

| File | What |
|---|---|
| `src/palette.js` | The colours of `Palette.swift`. A test compares them |
| `src/art.js` | The rose window and the art of the sections, drawn like on the iPhone |
| `src/files.js` | Folder, newest backup, password, media. The formats are those of `BackupLock.swift` and `MediaBackup.swift` |
| `src/data.js` | Dates, money, streak, search. The rules of AnoCore again |
| `src/app.js` | All pages |
| `src/start.js` | First page, password, looking for newer backups |
| `src/demo.js` | Invented data in the format of a backup. Never in the real page |

- **Two languages, one truth:** `tests/test.mjs --write` writes `demo.json` and `expected.json`; `MacPageTests` in AnoCore reads them and must find the same amounts, streak and quotes.
  Change a rule on both sides.
- **A new backup version** (`BackupDocument.currentVersion`) also needs `NEWEST_FORMAT` in `files.js`. Otherwise the page refuses the new backups.
- **Text from a backup** is always set as text (`h()`), never as HTML.
- The page's security policy forbids every connection. Do not loosen it without asking the owner.
- Open the demo with `?s=funds&dark&p=cathedral&now=2026-12-25T11:20`.
