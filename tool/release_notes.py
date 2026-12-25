#!/usr/bin/env python3
"""Writes what a release needs, from assets/whats_new.json.

python3 tool/release_notes.py BUILD APK APK_URL OUT_DIR
update.json is what installed apps read to find out about the new build.
"""
import json
import pathlib
import sys

build, apk, url, out = int(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3], pathlib.Path(sys.argv[4])
notes = json.loads(pathlib.Path("assets/whats_new.json").read_text())
# People on Android don't need to hear about changes to the web app.
notes = [n for n in notes if not n.get("web")]
out.mkdir(parents=True, exist_ok=True)
(out / "update.json").write_text(
    json.dumps(
        {"build": build, "version": notes[0]["version"], "size": apk.stat().st_size, "url": url, "notes": notes[:12]},
        ensure_ascii=False,
    )
)
lines = ["Open this page on your phone and tap tickpocket.apk.", ""]
for key, title in (("added", "New"), ("improved", "Better"), ("fixed", "Fixed"), ("removed", "Removed")):
    if notes[0].get(key):
        lines += [f"**{title}**", "", *(f"- {x}" for x in notes[0][key]), ""]
(out / "notes.md").write_text("\n".join(lines))
