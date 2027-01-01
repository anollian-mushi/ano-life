# AnoFaith

An optional, private section: daily practices with reminders, prayer intentions, journal, reflections
and spiritual reading. **Settings → AnoFaith** switches it off, which hides it from Home and stops its
reminders. What was written is kept. It does not replace liturgical apps and gives no Church teaching.

- Everything stays on the iPhone and in backups. Widgets and the Lock Screen never get intentions or
  journal entries. A practice's name can appear in its reminder, unless names are turned off there.
- Reminders are scheduled for the coming seven days, and days already done are skipped.
- It shows which of the last seven days were done, and no scores.

## Quotations

`QuoteTexts.swift` holds 362 quotations from philosophers, theologians, leaders and writers, and 336 Bible verses, 93 of them
from Sirach. Mixed, they last almost two years without a repeat. They appear on Home, the AnoFaith page and the quote widget;
small places leave out the longer ones.

They were copied by script from the texts in `scripts/quote-sources.json`: mostly public-domain books from Project Gutenberg,
and for Steve Jobs and the African leaders their published speeches and letters. The Bible is Douay-Rheims (Challoner), which
numbers most Psalms one lower than modern Bibles, so the usual number follows in brackets.

`scripts/check-quotes.py` downloads the sources and compares every quotation, ignoring punctuation and capitals, and checks that
each verse stands under its own chapter and verse. All 698 were found on 2026-12-24. Some begin or end inside a longer
sentence. Names of plays and essays were checked by reading, not by the script. **Never add a quotation from memory.**

### Topics for the quote every hour

`QuoteCategories.swift` holds about 8,700 more quotations, by topic, for the quote every hour alone (not for Home or
AnoFaith). They were copied from LifeMino's own `app/src/main/assets/quotes/*.tsv`, where they had already been checked
against their sources; `scripts/check-quotes.py` does not cover this file, and the Quran's Arabic text was not carried
over, only the English translation.
