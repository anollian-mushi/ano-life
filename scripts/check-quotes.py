#!/usr/bin/env python3
"""Finds every quotation of QuoteTexts.swift in the text it comes from (see quote-sources.json).

Usage: check-quotes.py [folder for the downloaded texts]
"""
import concurrent.futures, hashlib, html, json, pathlib, re, sys, tempfile, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = json.loads((ROOT / "scripts/quote-sources.json").read_text("utf-8"))
BIBLE = 1581
OLD_NAMES = {"Psalm": "psalms", "Isaiah": "isaias", "Jeremiah": "jeremias", "Micah": "micheas", "Joshua": "josue",
             "Sirach": "ecclesiasticus", "Revelation": "apocalypse"}
folder = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp())


def plain(text):
    """Only words and verse numbers count: editions differ in line breaks, capitals and punctuation."""
    text = re.sub(r"\{\d+\}|\[\[|\]\]|'''|_", "", text.replace("\u2019", "'").replace("\u2018", "'"))
    return " ".join(word.strip("'") for word in re.findall(r"[^\W_][\w']*(?::[0-9]+)?", text.lower()))


def fetch(source):
    number = isinstance(source, int)
    path = folder / (f"{source}.txt" if number else hashlib.sha1(source.encode()).hexdigest() + ".html")
    if not path.exists():
        url = f"https://www.gutenberg.org/cache/epub/{source}/pg{source}.txt" if number else source
        request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        path.write_bytes(urllib.request.urlopen(request, timeout=60).read())
    text = path.read_text("utf-8-sig", errors="replace")
    if not number:
        text = html.unescape(re.sub(r"<[^>]+>", " ", re.sub(r"<(script|style).*?</\1>", " ", text, flags=re.S)))
    return source, plain(text)


def in_verse(words, origin):
    """The words must stand in that verse of that book, not just anywhere in the Bible."""
    title, verse = re.match(r"(.+) (\d+:\d+)", origin).groups()
    chapter = f"{OLD_NAMES.get(title, plain(title))} chapter {verse.split(':')[0]} "
    bible = books[BIBLE]
    for match in re.finditer(re.escape(words), bible):
        numbers = re.findall(r"\d+:\d+", bible[max(0, match.start() - 3000):match.start()])
        heading = re.findall(r"(?:\b\d )?[a-z]+ chapter \d+ ", bible[max(0, match.start() - 60000):match.start()])
        if numbers and numbers[-1] == verse and heading and heading[-1].endswith(chapter):
            return True
    return False


swift = (ROOT / "ios/AnoCore/Sources/AnoCore/QuoteTexts.swift").read_text("utf-8")
quotes = re.findall(r"^    ([^/|\n]+)\|([^|\n]+)$", swift, re.M)
with concurrent.futures.ThreadPoolExecutor(6) as pool:
    books = dict(pool.map(fetch, {source for sources in SOURCES.values() for source in sources} | {BIBLE}))
failed = 0
for text, origin in quotes:
    words = plain(text)
    found = any(words in books[source] for source in SOURCES[origin]) if origin in SOURCES else in_verse(words, origin)
    if not found:
        failed += 1
        print("NOT FOUND:", text, "\u2014", origin)
print(f"{len(quotes)} quotations, {failed} not found")
sys.exit(1 if failed or not quotes else 0)
