# How flashcards are scheduled

The schedule is a simplified SM-2 (`CardSchedule` in AnoCore). Each card keeps three numbers:
the answers known in a row (streak), the days until it returns (interval) and how fast that grows
(ease, starting at 2.5 and kept between 1.3 and 3.5).

| Rating | Ease | First time | Second time | Later |
|---|---|---|---|---|
| Again | −0.20 | today, streak back to 0 | same | same |
| Hard | −0.15 | 1 day | 3 days | interval × 1.2 |
| Good | unchanged | 1 day | 6 days | interval × ease |
| Easy | +0.15 | 3 days | 8 days | interval × ease × 1.3 |

A known card always waits at least one day longer than before, up to the user's limit (365 days
unless changed). Always answering "Good" gives 1, 6, 15 and 37 days. Cards are due by day. A card
rated "Again" also returns at the end of the current round.

Settings: the longest wait and how many cards are shown at once (Flashcards → Schedule).

The **streak** counts days in a row with a study session, a review or a finished quiz, and survives
until the end of the next day. The **daily challenge** picks one of the user's own notes, cards or
quizzes, the same one all day, without AI or internet.
