#!/usr/bin/env python3
"""Puts the page for the Mac into one file that works without internet: build/AnoLife.html

With --demo it also makes build/AnoLife-Demo.html, which opens invented data. Only for tests and pictures.
"""
import base64, json, pathlib, re, sys

HERE = pathlib.Path(__file__).resolve().parent
IOS = HERE.parent / "ios"


def data(path, kind):
    return f"data:{kind};base64," + base64.b64encode(path.read_bytes()).decode()


def quotes():
    """The same quotations in the same order as Quotes.swift."""
    text = (IOS / "AnoCore/Sources/AnoCore/QuoteTexts.swift").read_text("utf-8")
    lists = [[line.strip().split("|") for line in block.strip().split("\n")] for block in re.findall(r'"""\n(.*?)"""', text, re.S)]
    everyday, scripture = lists
    count = min(len(everyday), len(scripture))
    return [quote for pair in zip(everyday, scripture) for quote in pair] + everyday[count:] + scripture[count:], scripture


fonts = "".join(f"@font-face{{font-family:{name};font-weight:{weight};src:url({data(IOS / 'AnoLifeShared/Fonts' / file, 'font/ttf')})}}"
                for name, weight, file in (("Unbounded", 700, "Unbounded-Bold.ttf"), ("Unbounded", 800, "Unbounded-ExtraBold.ttf"), ('"Grenze Gotisch"', 500, "GrenzeGotisch-Medium.ttf")))
brand = data(IOS / "AnoLife/Resources/Assets.xcassets/BrandLockup.imageset/BrandLockup.png", "image/png")
mixed, scripture = quotes()
constants = f"const QUOTES = {json.dumps(mixed, ensure_ascii=False)}, SCRIPTURE = {json.dumps(scripture, ensure_ascii=False)}, BRAND = {json.dumps(brand)};"
(HERE / "build").mkdir(exist_ok=True)


def write(name, files, ending):
    scripts = "\n".join((HERE / "src" / file).read_text("utf-8") for file in files)
    code = f"'use strict';{constants}\n{scripts}\n{ending}".replace("</script", "<\\/script")
    page = f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><title>AnoLife</title><meta name="viewport" content="width=device-width">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data: blob:; media-src blob:; font-src data:">
<style>{fonts}{(HERE / 'src/app.css').read_text('utf-8')}</style></head><body><script>{code}</script></body></html>"""
    (HERE / "build" / name).write_text(page, "utf-8")
    print(f"build/{name}, {len(page) / 1e6:.1f} MB")


parts = ["palette.js", "art.js", "files.js", "data.js", "app.js", "write.js", "start.js"]
write("AnoLife.html", parts, "start();")
if "--demo" in sys.argv:
    write("AnoLife-Demo.html", parts + ["demo.js"], """
const query = new URLSearchParams(location.search), now = new Date(query.get('now') || Date.now());
const base = check(demoDocument(now)); Object.assign(state, { now, base, doc: base, linked: query.has('linked'), section: query.get('s') || 'home', tab: query.get('tab') || 'notes', query: query.get('q') || '', movie: query.get('movie') });
state.doc.settings.appearance = query.has('dark') ? 'dark' : 'light'; if (query.has('p')) state.doc.settings.palette = query.get('p');
render(); if (query.has('new')) writeDialog(query.get('new') || undefined);""")
