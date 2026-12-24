# Building

## Requirements

Xcode 16 or later (project format 77). CI uses Xcode 26.6 on `macos-26`.

## Commands

    swift test --package-path ios/AnoCore   # domain logic, also works on Linux
    scripts/test-ios.sh                     # all tests on a simulator (macOS)
    scripts/build-ios.sh                    # unsigned archive and IPA (macOS)

`DESTINATION` and `SCHEME` environment variables override the defaults.

## Configuration

`ios/Config/AnoLife.xcconfig` holds the bundle identifier and version numbers.
`com.anodomino.anolife` is final: changing it would make iOS treat AnoLife as a new, empty app. `Local.xcconfig` (untracked) holds your team ID.

## Unsigned builds

`AnoLife-unsigned.ipa` **cannot be installed as it is.** Sign it with Sideloadly
([INSTALLING.md](INSTALLING.md)) or run the app from Xcode. The build attaches an ad hoc
signature only so that signing tools can see the App Group. Signed releases are Milestone 10.

## UI test storage

Debug builds accept `-uiTestStore <name>` and use a temporary database, so UI tests do
not touch real tasks. Release builds ignore it. Settings such as theme are shared.

## Which tests run

Every push runs all groups of `ios-test.yml`, unless the last commit message names some, for example
`[test: core screens-2]`. Use that only while working: a version is given out only after a full run.
A new UI test must be added to a group there.

## Troubleshooting CI

Tests run on a simulated iPhone 12, the owner's model. To check another size, change `DEVICE`
in `ios-test.yml`. The layout was last checked on an iPhone SE (4.7-inch) for Milestone 1.
Pictures of the screens are in the `screenshots` artifact.

Download the `test-results` artifact and open the `.xcresult` in Xcode; `test.log` has
the full compiler output.
