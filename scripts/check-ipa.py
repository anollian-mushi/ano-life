#!/usr/bin/env python3
"""Checks an AnoLife IPA before it is given to anyone. Works on any computer.

Usage: check-ipa.py path/to/AnoLife.ipa [expected version]

It fails when something is missing that the app needs, or when something is inside that must never be there.
"""
import pathlib, plistlib, re, sys, zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUNDLE_ID = "com.anodomino.anolife"
APP = "Payload/AnoLife.app/"
WIDGETS = APP + "PlugIns/AnoLifeWidgets.appex/"
# Shapes of keys that are easy to recognise. This finds mistakes, it does not prove that there are none.
SECRETS = {
    "Google key": rb"AIza[0-9A-Za-z_\-]{35}",
    "OpenRouter key": rb"sk-or-v1-[0-9a-f]{20,}",
    "Other API key": rb"sk-[A-Za-z0-9]{40,}",
    "GitHub token": rb"gh[pousr]_[A-Za-z0-9]{36}",
    "Private key": rb"-----BEGIN [A-Z ]*PRIVATE KEY",
}
problems = []


def check(is_right, text):
    print(("  ok    " if is_right else "  WRONG ") + text)
    if not is_right:
        problems.append(text)


path = pathlib.Path(sys.argv[1])
ipa = zipfile.ZipFile(path)
names = set(ipa.namelist())
print(f"{path.name}, {path.stat().st_size / 1e6:.1f} MB")
check(APP + "AnoLife" in names, "The app is inside")
check(WIDGETS + "AnoLifeWidgets" in names, "The widgets are inside")

app, widgets = ({}, {})
if APP + "Info.plist" in names:
    app = plistlib.loads(ipa.read(APP + "Info.plist"))
if WIDGETS + "Info.plist" in names:
    widgets = plistlib.loads(ipa.read(WIDGETS + "Info.plist"))
version, build = app.get("CFBundleShortVersionString"), app.get("CFBundleVersion")
print(f"  Version {version}, build {build}, needs iOS {app.get('MinimumOSVersion')}")
check(app.get("CFBundleIdentifier") == BUNDLE_ID, f"The bundle ID is {BUNDLE_ID}, so the data on the iPhone stays")
check(widgets.get("CFBundleIdentifier") == BUNDLE_ID + ".widgets", "The widgets belong to the same app")
check(widgets.get("CFBundleShortVersionString") == version, "App and widgets have the same version")
if len(sys.argv) > 2 and sys.argv[2]:
    check(version == sys.argv[2], f"The version is {sys.argv[2]}")

for where, info in ((APP, app), (WIDGETS, widgets)):
    fonts = info.get("UIAppFonts", [])
    check(bool(fonts) and all(where + font in names for font in fonts), f"The fonts are in {where.split('/')[-2]}")
current = plistlib.loads((ROOT / "ios/AnoLife/Core/Database/AnoLife.xcdatamodeld/.xccurrentversion").read_bytes())
model = current["_XCCurrentVersionName"].removesuffix(".xcdatamodel")
models = {pathlib.PurePosixPath(name).stem for name in names if name.endswith(".mom")}
wanted = {folder.stem for folder in (ROOT / "ios/AnoLife/Core/Database/AnoLife.xcdatamodeld").glob("*.xcdatamodel")}
check(wanted <= models, f"All {len(wanted)} versions of the database are inside, the newest is {model}")
check(any(name.startswith(APP) and name.endswith("faith.json") for name in names), "The learning packs are inside")

forbidden = [name for name in names if re.search(r"\.(p12|p8|cer|mobileprovision)$|/\.env", name)]
check(not forbidden, "No certificates, profiles or .env files" + "".join(f"\n          {name}" for name in forbidden))
for title, pattern in SECRETS.items():
    found = [name for name in names if re.search(pattern, ipa.read(name))]
    # The name of the file only: the key itself must not end up in a log.
    check(not found, f"No {title}" + "".join(f"\n          in {name}" for name in found))

if problems:
    sys.exit(f"\n{len(problems)} problem(s). Do not install this file.")
print("\nEverything is as it should be.")
