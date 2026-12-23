# Security and privacy

## Current state

- Data stays on the device. The app makes no network requests.
- The database uses the `completeUntilFirstUserAuthentication` file-protection class, so
  widgets and background sync can read it after the first unlock.
- No analytics, tracking or third-party code. Privacy manifest declares UserDefaults only.
- The app writes no user content to logs.
- Device backups made by iOS include the database. AnoLife's own backup files
  are plain JSON, **not encrypted**; the Backup screen says so. Encryption with a password is
  planned before My Money stores data.

## Rules

- Never commit keys, certificates, provisioning profiles or `.env` files (see `.gitignore`).
- AI and TMDB keys will live on the backend only.
- Use synthetic data in tests and screenshots; this repository is public.
