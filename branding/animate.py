#!/usr/bin/env python3
"""Films the logo: the pocket is sewn on, the tick goes in and pops out.

Needs ffmpeg and rsvg-convert. branding/animate.py [--stills]
"""
import math
import pathlib
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = pathlib.Path(__file__).parent
sys.argv, args = sys.argv[:1], sys.argv[1:]
src = (HERE / "build.py").read_text().split("# --- Logos")[0]
exec(compile(src, str(HERE / "build.py"), "exec"))

FPS, SECONDS = 30, 5
OUTLINE = inset(2.6), inset(4.6)
A, V, Z = (27.5, 57), (40.5, 70), (82, 13)
L1, L2 = math.dist(A, V), math.dist(V, Z)


def ease(t, a, b):
    t = min(1, max(0, (t - a) / (b - a)))
    return 1 - (1 - t) ** 3


def spring(t, a):
    t = t - a
    return 0 if t <= 0 else 1 - math.exp(-9 * t) * math.cos(15 * t)


def frame(t, w, h):
    s = twill(.07, 1.3) + f'<rect width="{w}" height="{h}" fill="url(#tw)"/>'
    art = 640
    cy = h * .5 - 140
    k = art / 100
    drop = spring(t, .1)
    thread = f'fill="none" stroke="{MARIGOLD}" stroke-width=".8" stroke-linecap="round"'
    b = fill(d(pocket), SEAM)
    # Stitches appear one by one along the seam.
    sew = ease(t, .45, 1.5)
    if sew > 0:
        for i, o in enumerate(OUTLINE):
            b += (
                f'<mask id="m{i}"><path d="{o}" fill="none" stroke="#fff" stroke-width="3" '
                f'stroke-dasharray="{300 * sew:.2f} 400"/></mask>'
                f'<path d="{o}" {thread} stroke-dasharray="2.5 1.7" mask="url(#m{i})"/>'
            )
    # One stroke: down into the pocket, then up and out past the top.
    run = ease(t, 1.45, 1.75) * L1 + ease(t, 1.7, 2.25) * L2
    if run > 0:
        pts = f"M{A[0]},{A[1]}L{V[0]},{V[1]}L{Z[0]},{Z[1]}"
        dash = f'fill="none" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="{run:.2f} 300"'
        b += f'<clipPath id="in"><path d="{d(pocket)}"/></clipPath>'
        b += f'<path d="{pts}" stroke="{SEAM}" stroke-width="14.5" {dash} clip-path="url(#in)"/>'
        b += f'<path d="{pts}" stroke="{MARIGOLD}" stroke-width="11.5" {dash}/>'
    kick = 1 + .05 * math.sin(math.pi * min(1, max(0, (t - 2.05) / .35)))
    k *= (.6 + .4 * drop) * kick
    y = cy + (1 - drop) * 120
    s += g(w / 2 - CX * k, y - CY * k, k, b, f'opacity="{min(1, max(0, (t - .1) / .15)):.3f}"')

    def rise(body, a):
        e = ease(t, a, a + .5)
        return f'<g opacity="{e:.3f}" transform="translate(0 {26 * (1 - e):.2f})">{body}</g>'

    s += rise(say("tickpocket", w / 2, cy + 418, 150, WHITE, B, "m"), 2.25)
    s += rise(say(TAG, w / 2, cy + 494, 50, MARIGOLD, B, "m"), 2.6)
    s += rise(say(BY, w / 2, cy + 562, 21, WASH, MONO, "m", .06), 2.95)
    return doc(w, h, s, INDIGO)


def film(name, w, h):
    out = HERE / "video"
    out.mkdir(exist_ok=True)
    tmp = out / f"{name}.part.mp4"
    ff = subprocess.Popen(
        ["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", str(FPS), "-i", "-",
         "-vf", f"tpad=stop_mode=clone:stop_duration={SECONDS - 3.6}", "-c:v", "libx264", "-crf", "16", "-preset", "medium",
         "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(tmp)], stdin=subprocess.PIPE)
    with ThreadPoolExecutor(2) as pool:
        for im in pool.map(lambda n: raster(frame(n / FPS, w, h)).convert("RGB").tobytes(), range(round(3.6 * FPS))):
            ff.stdin.write(im)
    ff.stdin.close()
    if ff.wait() == 0:
        tmp.rename(out / f"{name}.mp4")


if args == ["--stills"]:
    sheet = Image.new("RGB", (4 * 480, 2 * 480))
    for n, t in enumerate([.25, .6, 1.0, 1.6, 1.85, 2.1, 2.7, 3.6]):
        sheet.paste(raster(frame(t, 1080, 1080)).convert("RGB").resize((480, 480)), (n % 4 * 480, n // 4 * 480))
    sheet.save("/tmp/stills.png")
else:
    film("logo-square-1080", 1080, 1080)
    film("logo-vertical-1080x1920", 1080, 1920)
