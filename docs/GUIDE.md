# AnoLife: your guide

Everything you need to install, update, protect and repair AnoLife. Written for version 0.8.0.

## The three rules

1. **Never delete AnoLife to fix or update it.** Deleting the app deletes your data.
2. **Always install with the same Apple ID.** With another one, iOS adds a second, empty AnoLife.
3. **Make a backup every week,** and before every update.

## Install or update

You need your computer with Sideloadly, a cable and the IPA file.

1. In AnoLife, make a backup first (see below). Skip this the very first time.
2. Connect the iPhone and unlock it. Tap **Trust** if it asks.
3. In Sideloadly, choose the IPA and your iPhone, enter your Apple ID, and press **Start**.
   Leave the other options as they are, above all the bundle ID and anything about app extensions.
4. Open AnoLife and check that your tasks and money are there.

**The first time only,** on the iPhone:

- Settings → General → VPN & Device Management → your Apple ID → **Trust**
- Settings → Privacy & Security → **Developer Mode** → on, then restart

### Every 7 days

With a free Apple ID, AnoLife stops opening 7 days after you installed it. Your data is still there.
Install the same IPA again the same way, and it opens again. Keep the IPA in iCloud Drive so you always have it.

## Back up

**Settings → Backup and restore → Back up now.** Choose a folder in iCloud Drive the first time. Every
backup is a new file, so older ones stay.

- **Set a password** there if you like. New backups are then locked. Write the password down: without it
  nobody can open them, not even AnoLife.
- **After a backup,** open the Files app and look for the file. AnoLife cannot see whether iCloud has finished
  uploading it.

**In the backup:** tasks, plans, goals, money, loans, notes, flashcards, movies, AnoFaith, the words of
your diary, your name, theme, colours, currency and Home layout.

**The diary's photos, videos and voice notes have their own backup:** Settings → Backup and restore → **Photos and
voice notes**. It uses the same folder and copies only what is new. On a new iPhone, restore the normal backup first,
then get the missing files there.

**Not in the backup:** your TMDB key, AnoAI's server and access code, your weather town and your reminder and
widget settings. Enter those again on a new iPhone.

## Restore, or move to a new iPhone

1. Install AnoLife on the iPhone.
2. **Settings → Backup and restore → Restore from a backup**, and choose the newest file.
3. Check the date it shows, then tap **Replace**.

Restoring replaces everything in the app. If it was the wrong file, tap **Undo last restore**.

## Set up the extras

| | Where |
|---|---|
| Movies | AnoCinema → sliders icon → enter your TMDB key. Rate at least 3 movies to get suggestions |
| Weather | Home → **Weather** beside the greeting → choose your town |
| Prayer | Top of Home. Tap a practice to tick it, or **AnoFaith** to open everything. Switch it off in Settings → AnoFaith |
| Colours | Settings → **Colours** for the set, and Light, Dark or System above it |
| Diary | Home → **Diary** to write, AnoMind → **Diary** to read. Lock and evening question: Settings → AnoDiary |
| Notes | Home → **Note** to write, AnoMind → **Notes** to read |
| Money in widgets | Settings → Widgets. Off until you turn it on |
| Home Screen widgets | Hold an empty place on the Home Screen → Edit → Add Widget → AnoLife |
| Lock Screen widgets | Hold the Lock Screen → Customise → Lock Screen → tap the date line or the area below the clock |
| AnoAI | Sparkle button → sliders icon → enter your server and access code |

**Reminders:** weather, prayer and flashcard reminders depend on AnoLife being opened. Open it at least once a
week for prayer and flashcard reminders, and more often for fresh weather.

## AnoAI's server

It runs on your own VPS. Log in there as root for these commands.

**Lost your phone, or someone saw the code?** This cancels every old code and shows a new one:

```bash
cd /opt/anolife/app && runuser -u anolife -- php8.3 artisan anolife:connect owner@example.com --revoke
```

**Is it working?** Open `https://YOUR-SERVER-ADDRESS:8443/api/v1/health` in Safari. It should say `{"status":"ok"}`.

**Is the certificate being renewed?** This lists the last and next check. It runs twice a day:

```bash
systemctl list-timers anolife-daily.timer
```

**Change an AI key:** edit `/opt/anolife/app/.env`, then run:

```bash
cd /opt/anolife/app && php8.3 artisan config:cache && chown root:anolife bootstrap/cache/config.php && chmod 640 bootstrap/cache/config.php && systemctl reload php8.3-fpm
```

**Remove it completely:**

```bash
ANOLIFE_VERSION=x bash /root/anolife-install.sh --remove
```

Never send your AI keys or access code to anyone.

## When something goes wrong

| What you see | What to do |
|---|---|
| AnoLife does not open, or "no longer available" | The 7 days are over. Install it again, over the old one |
| "Untrusted Developer" | Trust your Apple ID again, as described for the first time |
| AnoLife opens empty | Do not delete anything. You probably used another Apple ID. Install with the first one, or restore a backup |
| Widget says "Open AnoLife to set up this widget" | Open AnoLife once. If it stays, Sideloadly removed the widget's access; look at Settings → Widgets |
| No reminders | Settings → Reminders in AnoLife, then iPhone Settings → Notifications → AnoLife |
| No movies | Check the internet, then the TMDB key in AnoCinema's settings |
| AnoAI "did not accept the access code" | Make a new code on the VPS and enter it again |
| AnoAI "can't be reached" | Open the health address above in Safari. If that fails too, the VPS or its firewall is the problem |
| "Your data could not be opened" | Do not delete the app. Your data has been left untouched. Ask for help and say what you did just before |

Everything except AnoAI, movie search, weather, trivia and the daily article works without internet.
