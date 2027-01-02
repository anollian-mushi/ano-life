# Design

Everything comes from the AnoDomino logo.

- **The hinge.** Each section has a coloured top that ends in the pinched edge of the logo's panel (`HingeShape`).
- **Lettering.** Headings and figures use Unbounded, which is close to the lettering of ANODOMINO. Prayers and the diary's
  questions use Grenze Gotisch, after "beyond the limits". Quotations use Lora, a serif with some character that still stays
  easy to read. Everything else is the system font. The name and motto
  themselves are never typed: they are artwork (`BrandLockup`).
- **One strong colour per screen.** The top carries it; below it are plain cards. Red means over budget or important.
- **Each section is its own world:** a rose window for prayer, a sky for AnoDay, the balance on AnoFunds, a stack of cards for
  AnoMind, a poster for AnoCinema, a sunset for AnoDiary.
- **A window of one's own.** The letters of the user's name decide the panes and jewels of the rose window.

The approved pictures are the measure: a screen must look like them, not like a simpler version. There is no bar at the
top: a section's art goes on behind the clock (`reachingTheTop`), with a dim shadow behind the name, which takes the
section's colour when the page moves up under it. The bar at the bottom
(`BrandTabBar`) is drawn by the app, because the system's cannot fill the chosen tab with a colour.

## Palettes

`Palette.swift` holds five sets: Domino (default), Cathedral, Zanzibar, Kilimanjaro and Midnight. Each gives every section a
different colour. The choice is in Settings → Colours, in backups and in the widgets. Light and dark are chosen separately;
`adapted(toDark:)` makes the dark version of a set. Midnight is always dark, and so is the first page of AnoCinema.

`PaletteTests` checks contrast: 4.5 for coloured text on cards and for the balance, 3 for large white lettering on the tops, and
4.5 there in dark mode. A new set must pass these.

## Fonts

`AnoLifeShared/Fonts` holds fixed weights with Latin letters only, made from the variable fonts in Google Fonts. Both are under
the SIL Open Font License, which is beside them.
