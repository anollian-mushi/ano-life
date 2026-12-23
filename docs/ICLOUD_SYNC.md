# iCloud

## What exists

Backups to a folder the user picks, which can be in iCloud Drive. No iCloud entitlement or
paid account is involved ([decision 0004](decisions/0004-backups-to-icloud-drive-without-paid-account.md)).

- Format: one JSON file, defined in `BackupDocument` (AnoCore), with a format version.
  Older versions must stay readable; files from newer versions are refused.
- Writing: a new dated file each time, read back and compared after writing.
- Restoring: the file is fully checked, then a copy of the current data goes to
  `Application Support/Before Restore`, then all records are replaced in a single save.
- The app says "saved", never "synced": it cannot see whether iOS has uploaded the file.

Attachments are inside the file ([decision 0006](decisions/0006-single-json-backup-with-attachments.md)).

## What does not exist

CloudKit sync and an app-owned iCloud container. Both need the paid Apple Developer Program.
The data model follows CloudKit's rules so this can be added.

## To check on a real iPhone

The owner confirmed backup to iCloud Drive, restore, and step 2 on an iPhone 12 with version
0.1.0 (build 5) on 2026-12-24. Steps 3 to 5 have not been reported.

1. Choose a folder in iCloud Drive and back up; find the file in the Files app.
2. Restart the iPhone and back up again without choosing the folder.
3. Back up in Airplane Mode, reconnect, and check that the file appears on icloud.com.
4. Restore a file that is still in the cloud (cloud icon in Files).
5. Delete the folder and back up: the app should ask for a folder again.
