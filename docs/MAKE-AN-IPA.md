# How to make an app file (IPA)

An **IPA** is the file that Sideloadly puts on your iPhone. GitHub makes it for you. You do not need Xcode, and you can start it from
your phone. It costs nothing while this repository is public. For a private one, see [below](#if-the-repository-is-private).

## Make one

1. Open the repository on **github.com** and sign in. On a phone, use the browser. If you do not see everything, ask the browser
   for the desktop site.
2. Tap **Actions** at the top.
3. In the list on the left, tap **Make IPA**. On a phone the list is behind **All workflows**.
4. Tap **Run workflow** on the right. A small window opens:

   | Question | What to choose |
   |---|---|
   | Use workflow from | Leave it as it is |
   | Run all tests too | Leave it **on**, unless you only want to try something quickly |
   | New version number | Leave it empty, or write one such as `0.10.1`. It is used for this file only |
   | Keep it for good under Releases | Leave it off. See below |

5. Tap the green **Run workflow** button. After some seconds a new line appears. Tap it to follow it.

**How long?** The file is ready after about 10 minutes. The tests need about 30 minutes more.

| Sign | Meaning |
|---|---|
| Yellow, turning | It is working |
| Green tick | It worked |
| Red cross | Something is wrong. See [When it is red](#when-it-is-red) |

## Download it

1. Open the finished run (Actions → Make IPA → the newest line).
2. Scroll down to **Artifacts** and tap **AnoLife-IPA**. You must be signed in.
3. You get a **zip** file. Open it. Inside are:
   - `AnoLife-0.10.0-build46.ipa`: the app file
   - `Build-Information.txt`: version, date and the exact state of the code
   - `Checks.txt`: what was checked inside the file

The download stays for **90 days**. Save the IPA in iCloud Drive: with a free Apple ID you need it again every 7 days.

## Install it

1. In AnoLife: **Settings → Backup and restore → Back up now**.
2. Install with Sideloadly **over the old app**, with the **same Apple ID**. Never delete the old app first.

All steps are in [INSTALLING.md](INSTALLING.md).

## Do I have to wait for the tests?

No, but you should. The tests tap through the whole app and find most mistakes before you do. If you install without them, make a
backup first. An older IPA can bring back the old app, but not always the old data: a newer version may have changed how data is
stored, and an older app cannot read that.

## Keep it under Releases

If you turn this on, the file is also saved under **Releases** (on the first page of the repository, on the right), without an end date.

**Everybody on the internet can download it there,** because this repository is public. There are no keys and none of your data in the
file, but it has your logo and design. The artifact from the normal way can also be downloaded by anyone who is signed in to GitHub and
finds it, but it disappears after 90 days.

## If the repository is private

GitHub's Macs are free for public repositories. A private one gets a small amount for free each month, and Macs use it up quickly.

| | About |
|---|---|
| Free each month (GitHub Free, seen in December 2026) | $12 |
| One minute on a Mac | $0.062 |
| One IPA without tests, 10 minutes | $0.60, so about 19 a month |
| One full run of all tests, about 140 Mac minutes | $9, so one a month |

Prices change: look at [GitHub's page](https://docs.github.com/en/billing/concepts/product-billing/github-actions). Without a payment method GitHub stops when the free amount is used up,
so there is no surprise bill. Then nothing works until the next month.

What to do:
- Nothing starts by itself any more in a private repository. That is already set up. Start it by hand when you need it.
- Collect several changes, and run the tests once for all of them.
- On **your own Mac** it is free, if its macOS can run a new enough Xcode: `./scripts/build-ios.sh`.
- For a time with much work, make the repository public again, and private when you are done.

**Before you change it:** Settings → General → at the bottom, **Change visibility**. Private also hides the releases. What somebody copied while it was public stays with them.

## It also happens by itself

While the repository is public: every time code of the app changes, GitHub makes an IPA and runs the tests. So often you do not need the button: look at
**Actions → Make IPA**, and the newest green line has your file.

## When it is red

Look at which part has the red cross.

| Part | What it means | What to do |
|---|---|---|
| **Make the IPA → Check the version number** | The number was written in a wrong way | Write it like `0.10.1` and start again |
| **Make the IPA → Build** | The code has a mistake, so no app could be made | Use the text below with an AI |
| **Make the IPA → Name and check the file** | The file was made, but something in it is wrong | Do not install it. Use the text below with an AI |
| **Tests** | The app was made, but does something wrong, or a test machine was too slow | Open the run and tap **Re-run jobs → Re-run failed jobs** once. If it is red again, use the text below |
| Nothing starts for a long time | GitHub's Macs are busy | Wait. Sometimes it takes an hour |

**Text for an AI.** Give the AI access to the repository, or a link to the red run, and write:

> In my repository, the newest run of "Make IPA" on GitHub Actions is red. Read AGENTS.md first. Find out why it failed, repair the
> cause without switching off any test, and tell me in simple English what was wrong.

## For developers

- Workflow: `.github/workflows/ios-build.yml`. It runs `scripts/build-ios.sh` (needs a Mac) and `scripts/check-ipa.py` (runs anywhere).
- The build number is the number of the run, so it always goes up. The version is `MARKETING_VERSION` in
  `ios/Config/AnoLife.xcconfig`, unless one was typed.
- The file has only an ad hoc signature. It shows signing tools that the app and its widgets share an App Group. iOS refuses it
  until Sideloadly signs it. No certificate is on GitHub, and none may be added to this public repository.
- On a Mac with Xcode: `VERSION=0.10.1 BUILD_NUMBER=99 ./scripts/build-ios.sh`, then look in `build/output`.
- By command: `gh workflow run ios-build.yml -f tests=true`.
- The Xcode version is written in both iOS workflows (`DEVELOPER_DIR`). When GitHub removes it, the first step fails with a message
  about a missing folder. Choose one from the [list of the machine](https://github.com/actions/runner-images) and change both.
