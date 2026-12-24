# Discover

| Source | Needs internet | Licence |
|---|---|---|
| Learning packs (`Resources/Packs/*.json`) | No | Written for AnoLife |
| Trivia, [Open Trivia Database](https://opentdb.com) | Yes; spare questions are kept | CC BY-SA 4.0, credited in the app |
| Article of the day and On this day, Wikipedia | Yes; the last page is kept | CC BY-SA 4.0, credited in the app and in saved notes |
| Decks imported by the user | No | Belongs to its author; not distributed with AnoLife |

Requests carry no personal information, cookies or identifiers.

## Packs

Each pack has lessons, cards, a quiz and sources. On 2026-12-24 the Catechism numbers in the faith pack
were compared with the Vatican's online text, and the main dates in the history pack with Wikipedia
(Ghana's independence with the [Ghana Independence Act 1957](https://www.legislation.gov.uk/ukpga/Eliz2/5-6/6)).
The other packs were written from general knowledge and have not been reviewed by an expert. `LearningPack.problems` is
tested for every pack. Identifiers are derived from the pack, so adding one twice never makes copies.
To add a pack, put a JSON file in the folder; do not reorder cards in an existing one, because their
position is part of their identifier.

New cards are spread over days (10 a day unless changed).

## Decks

`.apkg` and `.colpkg` in Anki's older format, and text files with tabs, semicolons or commas. Pictures
and sound are dropped; cloze deletions become one card per gap. Anki's newest format is compressed with
Zstandard, which iOS cannot read, so the user is asked to export with “Support older Anki versions”.
Files are treated as hostile: sizes are limited and checked, and the database is opened read-only.
