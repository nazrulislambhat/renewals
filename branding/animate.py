#!/usr/bin/env python3
"""Films the logo: a calendar page lands, the pocket appears, the tick goes in
and pops out red.

Needs ffmpeg and rsvg-convert. branding/animate.py [--stills]
"""
import math
import pathlib
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = pathlib.Path(__file__).parent
sys.path.insert(0, str(HERE))
from build import *

FPS, SECONDS, MOVES = 30, 5, 3.4
A, V, Z = (27.5, 57), (40.5, 70), (82, 13)  # The tick, as in mark.py.
L1, L2 = math.dist(A, V), math.dist(V, Z)


def ease(t, a, b):
    t = min(1, max(0, (t - a) / (b - a)))
    return 1 - (1 - t) ** 3


def spring(t, a):
    t -= a
    return 0 if t <= 0 else 1 - math.exp(-9 * t) * math.cos(13 * t)


def frame(t, w, h):
    c, art = LIGHT, 600
    cy = h * .5 - 170
    # The page drops onto its shadow.
    land = ease(t, 0, .55)
    s = f'<g opacity="{min(1, t / .2):.3f}" transform="translate(0 {-140 * (1 - land):.2f})">{page(w / 2, cy, art, c, marked=False)}</g>'
    pop = spring(t, .5)
    if pop > 0:
        run = ease(t, 1.0, 1.25) * L1 + ease(t, 1.2, 1.7) * L2
        b = fill(d(pocket), GRAPHITE)
        if run > 0:
            pts = f"M{A[0]},{A[1]}L{V[0]},{V[1]}L{Z[0]},{Z[1]}"
            dash = f'fill="none" stroke-width="11.5" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="{run:.2f} 300"'
            # White inside the pocket, red above its edge, as in the mark.
            b += '<clipPath id="in"><rect x="-50" y="32" width="200" height="120"/></clipPath><clipPath id="out"><rect x="-50" y="-50" width="200" height="82"/></clipPath>'
            b += f'<path d="{pts}" stroke="{PAPER}" {dash} clip-path="url(#in)"/><path d="{pts}" stroke="{RED}" {dash} clip-path="url(#out)"/>'
        kick = 1 + .05 * math.sin(math.pi * min(1, max(0, (t - 1.45) / .35)))
        k = art * .74 / 100 * (.5 + .5 * pop) * kick
        s += g(w / 2 - CX * k, cy + art * .035 - CY * k, k, b, f'opacity="{min(1, (t - .5) / .12):.3f}"')

    def rise(body, a):
        e = ease(t, a, a + .5)
        return f'<g opacity="{e:.3f}" transform="translate(0 {26 * (1 - e):.2f})">{body}</g>'

    s += rise(say(NAME, w / 2, cy + 490, 140, GRAPHITE, B, "m"), 1.7)
    s += rise(say(TAG, w / 2, cy + 564, 48, GRAPHITE, M, "m"), 2.05)
    s += rise(say(BY, w / 2, cy + 628, 30, QUIET, M, "m"), 2.4)
    return doc(w, h, s, PORCELAIN)


def film(name, w, h):
    out = HERE / "video"
    out.mkdir(exist_ok=True)
    tmp = out / f"{name}.part.mp4"
    ff = subprocess.Popen(
        ["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", str(FPS), "-i", "-",
         "-vf", f"tpad=stop_mode=clone:stop_duration={SECONDS - MOVES}", "-c:v", "libx264", "-crf", "16", "-preset", "medium",
         "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(tmp)], stdin=subprocess.PIPE)
    with ThreadPoolExecutor(2) as pool:
        for im in pool.map(lambda n: raster(frame(n / FPS, w, h)).convert("RGB").tobytes(), range(round(MOVES * FPS))):
            ff.stdin.write(im)
    ff.stdin.close()
    if ff.wait() == 0:
        tmp.rename(out / f"{name}.mp4")


if sys.argv[1:] == ["--stills"]:
    sheet = Image.new("RGB", (4 * 480, 2 * 480))
    for n, t in enumerate([.2, .55, .7, 1.1, 1.35, 1.6, 2.1, 3.3]):
        sheet.paste(raster(frame(t, 1080, 1080)).convert("RGB").resize((480, 480)), (n % 4 * 480, n // 4 * 480))
    sheet.save("/tmp/stills.png")
else:
    film("logo-square-1080", 1080, 1080)
    film("logo-vertical-1080x1920", 1080, 1920)
