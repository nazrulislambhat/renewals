#!/usr/bin/env python3
"""Builds assets/icons/things.json from tool/things.txt and Phosphor Icons.

Get the icons with `npm pack @phosphor-icons/core`, unpack them, then:
  python3 tool/build_things.py path/to/package
"""
import json, re, sys
from pathlib import Path

pkg, here = Path(sys.argv[1]), Path(__file__).parent
rows, paths, group = [], {}, ""
for line in (here / "things.txt").read_text().splitlines():
    if line.startswith("#"):
        group = line[1:].strip()
    elif line.strip():
        name, icon, words = (line.split("|") + [""])[:3]
        rows.append([group, name, icon, [w.strip().lower() for w in words.split(",") if w.strip()]])
for icon in [r[2] for r in rows] + ["tag"]:
    # Some shapes only read well as outlines.
    weight, name = ("bold", icon[5:]) if icon.startswith("bold:") else ("fill", icon)
    svg = (pkg / f"assets/{weight}/{name}-{weight}.svg").read_text()
    paths[icon] = " ".join(re.findall(r'\bd="([^"]+)"', svg))
out = here.parent / "assets/icons/things.json"
out.write_text(json.dumps({"rows": rows, "paths": paths}, ensure_ascii=False, separators=(",", ":")))
print(len(rows), "things,", len(paths), "icons")
