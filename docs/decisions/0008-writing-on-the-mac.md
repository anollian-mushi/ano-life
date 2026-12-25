# 0008: Mac and iPhone meet in a folder, and only the iPhone writes the data

Without a paid developer account there is no CloudKit, and the owner does not want a server for private data. The backup folder in iCloud Drive is
already on both devices.

- **One file for each change, never a shared one.** The page writes `Change-….json`, the app writes `From iPhone.json`. Two devices never write to the same file,
  so iCloud cannot make conflicting copies.
- **The iPhone decides.** Its database stays the only truth. A change goes through the same stores and checks as typing on the iPhone. What cannot be used is
  renamed and kept, not deleted.
- **Nothing is lost when both changed something.** Every change says how old the data was that the Mac showed (`seen`). A note that the iPhone changed later is kept
  twice. A tick is only used when the task was not touched since.
- **Nothing is taken over twice.** New things keep the identity from the Mac, and the app remembers the last 1000 changes.
- **With a backup password only locked changes are accepted.** Otherwise anyone who can write into the folder could add things.
- **Deleting is not possible from the Mac.** A mistake there would be the most expensive one.
- **It is off until the user switches it on,** because the file for the Mac holds everything.

The price: something arrives only when AnoLife is opened on the iPhone, and as fast as iCloud is.
