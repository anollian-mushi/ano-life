#!/usr/bin/env python3
"""Puts the page for the Mac into one file that works without internet: build/AnoLife.html"""
import base64, json, pathlib, re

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
scripts = "\n".join((HERE / "src" / name).read_text("utf-8") for name in ("palette.js", "art.js", "data.js", "demo.js", "app.js"))
mixed, scripture = quotes()
constants = f"const QUOTES = {json.dumps(mixed, ensure_ascii=False)}, SCRIPTURE = {json.dumps(scripture, ensure_ascii=False)}, BRAND = {json.dumps(brand)};"
page = f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><title>AnoLife</title>
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data: blob:; font-src data:">
<style>{fonts}{(HERE / 'src/app.css').read_text('utf-8')}</style></head><body><script>'use strict';{(constants + chr(10) + scripts).replace('</script', '<' + chr(92) + '/script')}</script></body></html>"""
(HERE / "build").mkdir(exist_ok=True)
(HERE / "build/AnoLife.html").write_text(page, "utf-8")
print(f"build/AnoLife.html, {len(page) / 1e6:.1f} MB")
