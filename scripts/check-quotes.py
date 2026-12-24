#!/usr/bin/env python3
"""Finds every quotation of Quotes.swift in the Project Gutenberg text it comes from.

Usage: check-quotes.py [folder for the downloaded books]
"""
import pathlib, re, sys, tempfile, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
BOOKS = {"Thoreau": 205, "Emerson": 2944, "Epictetus": 45109, "Washington": 2376, "Shakespeare": 100, "Franklin": 148,
         "Marcus Aurelius": 2680, "Socrates": 1656, "Whitman": 1322, "Kempis": 1653}
BIBLE = 1581
folder = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp())


def plain(text):
    """Only words and verse numbers count: editions differ in line breaks, capitals and quotation marks."""
    text = text.replace("’", "'").replace("‘", "'")
    return " ".join(re.findall(r"[a-z0-9']+(?::[0-9]+)?", text.lower().replace("_", "")))


def book(number, cache={}):
    if number not in cache:
        path = folder / f"{number}.txt"
        if not path.exists():
            request = urllib.request.Request(f"https://www.gutenberg.org/cache/epub/{number}/pg{number}.txt", headers={"User-Agent": "Mozilla/5.0"})
            path.write_bytes(urllib.request.urlopen(request, timeout=60).read())
        cache[number] = plain(path.read_text("utf-8-sig"))
    return cache[number]


def in_verse(words, origin):
    """The words must stand in that verse of that book, not just anywhere in the Bible."""
    title, verse = re.match(r"(.+) (\d+:\d+)", origin).groups()
    chapter = f"{plain(title).replace('psalm', 'psalms').replace('isaiah', 'isaias')} chapter {verse.split(':')[0]} "
    bible = book(BIBLE)
    for match in re.finditer(re.escape(words), bible):
        before = bible[:match.start()]
        numbers = re.findall(r"\d+:\d+", before[-3000:])
        if numbers and numbers[-1] == verse and re.findall(r"(?:\d )?[a-z]+ chapter \d+ ", before[-60000:])[-1:] == [chapter]:
            return True
    return False


source = (ROOT / "ios/AnoCore/Sources/AnoCore/Quotes.swift").read_text("utf-8")
quotes = re.findall(r'^        \("(.+?)", "(.+?)"\),$', source, re.M)
failed = 0
for text, origin in quotes:
    name = next((n for n in BOOKS if n in origin), None)
    words = plain(text)
    found = words in book(BOOKS[name]) if name else in_verse(words, origin)
    if not found:
        failed += 1
        print("NOT FOUND:", text, "—", origin)
print(f"{len(quotes)} quotations, {failed} not found")
sys.exit(1 if failed or not quotes else 0)
