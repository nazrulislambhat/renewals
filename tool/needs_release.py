#!/usr/bin/env python3
"""Says whether Android has something new to get.

curl -fsSL .../update.json | python3 tool/needs_release.py
Prints true when assets/whats_new.json has a version for Android that is later
than the one already published. Entries marked "web": true don't count.
"""
import json
import pathlib
import sys


def number(version):
    return [int(x) for x in version.split(".")]


notes = json.loads(pathlib.Path("assets/whats_new.json").read_text())
newest = next(n["version"] for n in notes if not n.get("web"))
published = json.load(sys.stdin)["version"]
print("true" if number(newest) > number(published) else "false")
