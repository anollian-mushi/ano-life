# 0004: Back up to iCloud Drive through the Files picker

The owner has no paid Apple Developer Program membership, so the app cannot have the iCloud
entitlement: no CloudKit sync and no iCloud container of its own.

M2 therefore uses Apple's document picker, which needs no entitlement:

- **Back up now** exports a versioned backup file to a place the user picks, such as
  iCloud Drive.
- **Backup folder**: the user picks a folder once. The app keeps a security-scoped bookmark
  and writes later backups there, as new dated files; it never overwrites the only backup.
- **Restore** reads a chosen file, validates it, and saves a copy of the current data first.

Limits: this is backup, not live sync. Backups run while the app is in use, not on a
guaranteed schedule. Writing the file does not prove that iOS has uploaded it, so the app
must say "saved to the folder", not "synced". The folder bookmark can become invalid, for
example after reinstalling; the app then asks for the folder again. Needs testing on a
real iPhone with iCloud Drive.

CloudKit stays possible later; the data model already follows its rules.
