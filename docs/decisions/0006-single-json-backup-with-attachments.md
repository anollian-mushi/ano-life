# 0006: Backups stay one JSON file, attachments included

The specification asks for ZIP backups, and ICLOUD_SYNC.md planned one for attachments. A ZIP
library would be the first third-party dependency, or several hundred lines of our own code in
the part of the app where mistakes cost the most.

Attachments are stored inside the JSON instead. To keep files manageable, one attachment can be
10 MB and all together 50 MB, checked when adding. The file can also be locked with a password.
If larger attachments are needed, a ZIP container can become the next format version.
