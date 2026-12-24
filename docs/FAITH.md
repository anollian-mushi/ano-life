# AnoFaith

An optional, private section: daily practices with reminders, prayer intentions, journal, reflections
and spiritual reading. **Settings → AnoFaith** switches it off, which hides it from Home and stops its
reminders. What was written is kept. It does not replace liturgical apps and gives no Church teaching.

- Everything stays on the iPhone and in backups. Widgets and the Lock Screen never get intentions or
  journal entries. A practice's name can appear in its reminder, unless names are turned off there.
- Reminders are scheduled for the coming seven days, and days already done are skipped.
- It shows which of the last seven days were done, and no scores.

## Quotations

`Quotes.swift` holds 30 quotations from writers and 26 Bible verses, used by the quote widget and the
AnoFaith page. Each was compared with a public-domain text from Project Gutenberg:

| Source | Translation | Gutenberg number |
|---|---|---|
| Bible | Douay-Rheims (Challoner) | 1581 |
| Marcus Aurelius, Meditations | Casaubon | 2680 |
| Epictetus, Enchiridion | Higginson | 45109 |
| Plato, Apology | Jowett | 1656 |
| Thomas à Kempis, The Imitation of Christ | Benham | 1653 |
| Shakespeare; Franklin; Emerson; Thoreau; Whitman; Washington | – | 100; 148; 2944; 205; 1322; 2376 |

Run `scripts/check-quotes.py` after changing them. It compares the words, ignoring punctuation and
capitals, and checks that every verse stands under the chapter and verse given. The names of the plays
and essays were checked by reading, not by the script. Douay-Rheims numbers most Psalms one lower than
modern Bibles, so the usual number follows in brackets.
