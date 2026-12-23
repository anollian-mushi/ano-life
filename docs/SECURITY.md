# Security and privacy

## Current state

- Data stays on the device. The app makes no network requests.
- The database uses the `completeUntilFirstUserAuthentication` file-protection class, so
  widgets and background sync can read it after the first unlock.
- No analytics, tracking or third-party code. Privacy manifest declares UserDefaults only.
- Widgets get a copy of task titles and dates through the App Group. There are no Lock Screen
  widgets. Reminders can hide task names.
- The app writes no user content to logs.
- Device backups made by iOS include the database. AnoLife's own backup files
  can be locked with a password: AES-256-GCM, key from PBKDF2-SHA256 with 600,000 rounds and a random
  salt. Without a password they are plain JSON, and the Backup screen says so. The password is kept in
  the keychain of this iPhone and cannot be recovered. CSV exports are never locked.
- Copies made before a restore stay inside the app and are not locked.
- The Money widget shows nothing until the user turns it on; the figures are not shared before that.

## Rules

- Never commit keys, certificates, provisioning profiles or `.env` files (see `.gitignore`).
- AI and TMDB keys will live on the backend only.
- Use synthetic data in tests and screenshots; this repository is public.
