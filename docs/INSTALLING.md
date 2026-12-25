# Installing on an iPhone with Sideloadly

How to get the file: [MAKE-AN-IPA.md](MAKE-AN-IPA.md). It is not signed yet. Sideloadly signs it with your own Apple ID while installing.
You need a computer (Windows or Mac), a cable, and iOS 17 or later.

1. Open the zip file from GitHub. Inside is the IPA, for example `AnoLife-0.10.0-build46.ipa`.
2. Connect the iPhone, unlock it, and tap **Trust** if asked.
3. In Sideloadly, choose the IPA and your iPhone, enter your Apple ID, and press **Start**.
4. First time only, on the iPhone:
   - Settings → General → VPN & Device Management → your Apple ID → **Trust**.
   - Settings → Privacy & Security → **Developer Mode** → on, then restart.

## Updating without losing data

- Install the new IPA **over** the old app. Do not delete AnoLife first: that erases its data.
- Always use the **same Apple ID** and leave the bundle ID setting unchanged. Otherwise iOS
  treats it as a different app with empty data.
- Make a backup in AnoLife first (Settings → Backup and restore).

## Limits of a free Apple ID (set by Apple)

- The app stops opening after 7 days until it is installed again the same way. The data stays.
- Only a few sideloaded apps can be active on one iPhone at a time (commonly three).

Installing this way was confirmed on an iPhone 12 with version 0.1.0.

## Widgets

Keep app extensions when signing: an option that removes them also removes the widgets. If a
widget keeps saying "Open AnoLife to set up this widget" after opening the app, the signing
removed the App Group. The app and its data are not affected.
