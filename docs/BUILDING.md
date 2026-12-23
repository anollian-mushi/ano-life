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

Tests run on three simulated iPhones side by side: iPhone 12 (`iphone12`, the main target
device), iPhone 17 Pro Max (`big`) and iPhone SE (`small`). Pictures of the screens are in
the matching `screenshots-*` artifacts.

Download a `test-results-*` artifact and open the `.xcresult` in Xcode; `test.log` has
the full compiler output.
