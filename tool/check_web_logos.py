#!/usr/bin/env python3
"""Reports which services listed by website still offer a usable logo.

Follows the same order as Logos.fromWebsite. Needs Pillow.
"""
import concurrent.futures
import io
import pathlib
import urllib.request

from PIL import Image


def check(row):
    title, domain = row[2], row[5]
    best = (31, "NONE")
    for source, url in (
        ("site", f"https://www.{domain}/apple-touch-icon.png"),
        ("site", f"https://{domain}/apple-touch-icon.png"),
        ("google", f"https://www.google.com/s2/favicons?domain={domain}&sz=128"),
        ("google", f"https://www.google.com/s2/favicons?domain=www.{domain}&sz=128"),
    ):
        try:
            req = urllib.request.Request(url, headers={"Accept": "image/png,image/*", "User-Agent": "Dart/3.14 (dart:io)"})
            with urllib.request.urlopen(req, timeout=8) as r:
                if not r.headers.get_content_type().startswith("image/"):
                    continue
                size = Image.open(io.BytesIO(r.read(1 << 20))).size
            if min(size) > best[0]:
                best = (min(size), f"{source} {size[0]}x{size[1]}")
            if best[0] >= 96:
                break
        except Exception:
            pass
    return title, domain, best[1]


rows = [l.split("\t") for l in pathlib.Path("assets/logos/brands.tsv").read_text().splitlines()]
web = [r for r in rows if r[0] == "w"]
with concurrent.futures.ThreadPoolExecutor(12) as pool:
    results = list(pool.map(check, web))
for title, domain, found in sorted(results, key=lambda r: r[2] != "NONE"):
    print(f"{found:18} {title} ({domain})")
print(f"{sum(r[2] != 'NONE' for r in results)} of {len(results)} have a logo")
