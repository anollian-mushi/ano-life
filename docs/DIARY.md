# AnoDiary

A private diary for someone who does not like writing diaries: one line, one photo or a short voice note is enough.

- **An entry** has a moment and any of: text, mood, photos, videos, voice notes (up to 10 minutes) and a place.
- **A question** starts every entry. Questions about the user's own day come first (tasks done, a film watched, a goal
  reached), then one of 60 general ones. Nothing is sent anywhere to make them.
- **Reminder:** offered after the first entry, off until accepted; one question each evening, only on days without an entry,
  planned a week ahead.
- **Looking back:** calendar, search, "On this day" and the last seven days. No streaks and no scores.

## Privacy

- Locked with Face ID, Touch ID or the iPhone's passcode, on by default, and closed again when the app goes to the
  background. Without a passcode on the iPhone it opens without asking. New entries can be written without unlocking.
- Widgets and notifications get the question and the days with an entry, never what was written. AnoAI gets nothing.
- The place is looked up once, only when asked. Apple turns the position into a name.
- Photos are chosen in the system picker, so AnoLife never sees the rest of the library.
- Files are in `Application Support/Diary`, unreadable while the iPhone is locked. Photos are kept at up to 2560 pixels.

## Two backups

| | Holds | How |
|---|---|---|
| Normal backup | All words, moods, places, and a list of the media | One small JSON file each time (format 9) |
| Media backup | Photos, videos and voice notes | Folder `AnoLife Media` in the backup folder; only new files are copied |

With a backup password, media files are locked too: AES-256-GCM in pieces of 4 MB, each tied to its file, position and
whether it is the last, with the key made as for normal backups. Deleting an entry does not delete its copy in the backup.
To move to a new iPhone, restore the normal backup first, then get the missing files.
