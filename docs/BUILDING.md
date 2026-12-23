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
`com.anodomino.anolife` is provisional. `Local.xcconfig` (untracked) holds your team ID.

## Unsigned builds

`AnoLife-unsigned.ipa` is for inspection only. **It cannot be installed on an iPhone.**
To use the app now, run it from Xcode with your own Apple ID. Signed releases are
Milestone 10.

## UI test storage

Debug builds accept `-uiTestStore <name>` and use a temporary database, so UI tests do
not touch real tasks. Release builds ignore it. Settings such as theme are shared.

## Troubleshooting CI

Tests run on a simulated iPhone 12, the owner's model. To check another size, change `DEVICE`
in `ios-test.yml`. The layout was last checked on an iPhone SE (4.7-inch) for Milestone 1.
Pictures of the screens are in the `screenshots` artifact.

Download the `test-results` artifact and open the `.xcresult` in Xcode; `test.log` has
the full compiler output.
