# Security and privacy

## Current state

- Data stays on the device. The app contacts only Open Trivia DB, Wikipedia, Open-Meteo and TMDB, without
  cookies and without sending any of the user's records. TMDB sees searches; see [CINEMA.md](CINEMA.md).
- AnoAI, when the user has set it up, sends the question and what was attached to the user's own server, which passes it to
  the chosen AI company. See [AI.md](AI.md).
- The diary is locked with Face ID, Touch ID or the passcode. See [DIARY.md](DIARY.md).
- The user's own TMDB key is kept in the keychain ([decision 0007](decisions/0007-tmdb-key-in-the-keychain.md)).
- The database uses the `completeUntilFirstUserAuthentication` file-protection class, so
  widgets and background sync can read it after the first unlock.
- No analytics, tracking or third-party code. Privacy manifest declares UserDefaults only.
- Widgets get a copy of task titles and dates through the App Group. Lock Screen
  widgets show task titles and reminders, never amounts. Names in reminders can be hidden.
- The app writes no user content to logs.
- Device backups made by iOS include the database. AnoLife's own backup files
  can be locked with a password: AES-256-GCM, key from PBKDF2-SHA256 with 600,000 rounds and a random
  salt. Without a password they are plain JSON, and the Backup screen says so. The password is kept in
  the keychain of this iPhone and cannot be recovered. CSV exports are never locked.
- Copies made before a restore stay inside the app and are not locked.
- The Money widget shows nothing until the user turns it on; the figures are not shared before that.

## Rules

- Never commit keys, certificates, provisioning profiles or `.env` files (see `.gitignore`).
- AI keys live on the backend only. No key of any kind is built into the app.
- Use synthetic data in tests and screenshots; this repository is public.
- App files made by GitHub Actions can be downloaded by others too. `scripts/check-ipa.py` looks for keys and certificates in them.
- If a secret was committed, replace it at once. Removing it from the newest version does not remove it from the history.
