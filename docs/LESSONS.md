# Lessons

Mistakes that were made in this project and what is done instead. Read it before you change the part. Add to it when you find a new one.

## SwiftUI and the design

| What happened | Why | Do this |
|---|---|---|
| Buttons were hidden behind the bottom bar | `safeAreaInset` around a `NavigationStack` does not reach the screens inside it | `TabBarRoom` sets `additionalSafeAreaInsets` on the navigation controller |
| A white strip behind the bottom bar | The background ended at the safe area | `PageBackground` ignores the safe area. Use it for every list and page |
| White at the left and right while searching | A `ScrollView` is only as wide as its content, and a loading wheel is narrow | `.frame(maxWidth: .infinity)`, and a background with `ignoresSafeArea()` |
| Movie pages stayed white in light mode | `overrideUserInterfaceStyle` does not reach pushed screens | `.inCinema()` on every destination, `.cinemaSheet()` on every sheet |
| Section names were cut ("An…") | A navigation bar gives its items too little room | `SectionBar` measures the text and sets the width |
| Black clock on a dark picture | iOS uses the colour scheme of a bar only while the bar is visible | A visible bar with a clear background, not a hidden one |
| A test could not find a tile | Lazy grids do not make what is off the screen | `TileLayout` for few items |
| The back arrow stood behind the name | The toolbar item that is added last stands first | `.brandBack` after `.sectionBar` |
| A menu lost the circle of its icon | Menus ignore the label's background in bars | `BarItem` sets `.menuStyle(.button)` |
| The number under the weekday was wrong | The reason was not proved; probably a fetch did not report a changed attribute | The header listens to `NSManagedObjectContextObjectsDidChange` |
| The app stayed on yesterday when left open | `@State` keeps its first value | `.followingToday($date)` |
| "Dull brown" in dark mode | Warm colours mixed with the dark blue turn brown | Dark AnoFunds is navy with gold |
| "This is not what you showed me" | The first version was a simpler copy of the approved picture | Compare with the picture side by side, element by element |

## Data

| What happened | Why | Do this |
|---|---|---|
| A movie and a series have the same number on TMDB | It counts them separately | A series has its number below zero (`Movie.id`) |
| An activity after 23:00 went to the next day | "Now plus one hour" | `ActivityEditorView.defaultStart` stays on the chosen day |
| Amounts with small errors | Floating point | Decimals, stored as text |
| Backup test failed by chance | A fetch without order | Sort lists before writing them |
| The diary could stay locked for ever | An iPhone without a passcode cannot unlock anything | It opens when iOS says that no passcode is set |
| A due date moved to another day after travelling | Midnight in another time zone | Due days are stored as noon |

## Widgets and signing

| What happened | Why | Do this |
|---|---|---|
| Widgets had no data on the owner's iPhone | With a free Apple ID the App Group did not work | `SharedContainer` uses a shared keychain group instead |
| Signing tools did not see the App Group | An unsigned file has no entitlements | The build adds an ad hoc signature |
| The app stops after 7 days | Apple's limit for free accounts | Install again over it. The data stays |

## Building and testing

| What happened | Why | Do this |
|---|---|---|
| A full run took 90 minutes | Nine groups each built the app and started a simulator | Build once, five groups. About 35 minutes |
| Tests stopped without a reason | A slow Mac needed 25 minutes only to start the simulator | The limit is 70 minutes. Run failed jobs again **once** |
| "All passed" although nothing had run | A script counted zero unfinished jobs | Check that the expected number of jobs finished |
| A test tapped "More" instead of "Back" | `buttons.firstMatch` | Find buttons by name |
| A test saw the movies of the test before | Lists are kept in the caches folder | The app clears them when a test starts it |
| Erased marks stayed on a PDF page | PDFKit keeps showing an annotation after `removeAnnotation`, also with `annotationsChanged` | Marks are drawn by the app's own view for each page (`pageOverlayViewProvider`) |
| Typing went nowhere | The cursor was not there yet | `type(_:into:)` waits for it |
| `swipeUp()` did not scroll a form, and strange words appeared | The keyboard was open, so the swipe pressed its keys | Drag from the middle of the form upwards |
| A push stopped a run that was almost ready | Runs of a branch replace each other | `[skip ci]`, or wait |
| Could the simulator run on Linux? | There are projects for it (x86Sim, xtool) | Not used: Apple allows its simulator and SDK only on Apple computers, and xtool could not yet build widgets when this was checked in December 2026 |

## Working with the owner

- One good app file is better than three quick ones: every install needs a cable.
- A screenshot often shows a second problem next to the one that is named. Look for it.
- When something was promised and not finished, say so before they find it.
