#!/usr/bin/env python3
"""Draws the whole TickPocket brand kit into this folder.

  pip install skia-pathops uharfbuzz pillow      (and rsvg-convert)
  branding/build.py [folder with app screenshots]
"""
import io
import pathlib
import subprocess
import sys

from PIL import Image, ImageDraw

HERE = pathlib.Path(__file__).parent
sys.path.insert(0, str(HERE / "src"))
from mark import body as cut_pocket
from mark import d, inner, mark, pocket, tail, text

PORCELAIN, PAPER, GRAPHITE, RED, QUIET = "#ECEEEF", "#FFFFFF", "#16181A", "#C81E25", "#5B6167"
NIGHT, NIGHT_PAPER, SNOW, NIGHT_RED, NIGHT_QUIET = "#121416", "#1E2124", "#F1F3F4", "#E5484D", "#A6ADB3"
B, S, M = 700, 600, 500
# Where the mark looks centred. The pocket is much heavier than the tick, so this
# is close to the middle of the pocket, not the middle of the outline (49.9, 50.4).
CX, CY = 46, 55
NAME = "TickPocket"
TAG = "Never miss a renewal."
LINE = ["Subscriptions, bills, domains and", "recurring payments, all in one pocket."]
BY = "A product by Nazrul Islam"


def g(x, y, k, body, extra=""):
    return f'<g transform="translate({x:.2f} {y:.2f}) scale({k:.4f})" {extra}>{body}</g>'


def fill(path, colour, extra=""):
    return f'<path d="{path}" fill="{colour}" {extra}/>'


def logo(p=GRAPHITE, t=RED, i=None):
    """The mark. Without [i] the tick inside the pocket is a real hole."""
    if p == t and i is None:
        return fill(d(mark), p)
    pocket_ = fill(d(cut_pocket), p) if i is None else fill(d(pocket), p) + fill(d(inner), i)
    return pocket_ + fill(d(tail), t)


def at(cx, cy, size, body):
    """Centres mark artwork on a point; size is its 100-unit box."""
    k = size / 100
    return g(cx - CX * k, cy - CY * k, k, body)


def say(s, x, y, size, colour, font=B, anchor="l"):
    path, w = text(s, font, size, TRACK[font])
    return g(x - {"l": 0, "m": w / 2, "r": w}[anchor], y, 1, fill(path, colour))


TRACK = {B: -.04, S: -.03, M: -.01}


def width(s, size, font=B):
    return text(s, font, size, TRACK[font])[1]


def doc(w, h, body, bg=None):
    rect = f'<rect width="{w}" height="{h}" fill="{bg}"/>' if bg else ""
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">{rect}{body}</svg>'


def raster(svg, w=None):
    cmd = ["rsvg-convert", "--unlimited"] + (["-w", str(w)] if w else [])
    return Image.open(io.BytesIO(subprocess.run(cmd, input=svg.encode(), capture_output=True, check=True).stdout))


def save(name, svg, widths=(None,), keep_svg=False, opaque=False):
    out = HERE / name
    out.parent.mkdir(parents=True, exist_ok=True)
    if keep_svg:
        out.with_suffix(".svg").write_text(svg)
    for w in widths:
        im = raster(svg, w)
        im = im.convert("RGB") if opaque else im
        im.save(out.with_name(f"{out.name}{f'-{w}' if len(widths) > 1 else ''}.png"), optimize=True)


# Colours of a scene: ground, page, page edges, rings, pocket, tick, text, quiet text, accent text, shadow
LIGHT = dict(bg=PORCELAIN, page=PAPER, edges=("#E1E4E6", "#D3D7D9"), ring="#8E959A", p=GRAPHITE, t=RED, ink=GRAPHITE, quiet=QUIET, hot=RED, sh=.26)
DARK = dict(bg=NIGHT, page=NIGHT_PAPER, edges=("#191B1E", "#16181A"), ring="#7E868D", p=SNOW, t=NIGHT_RED, ink=SNOW, quiet=NIGHT_QUIET, hot="#FF8A84", sh=.7)
HOT = dict(bg=RED, page=PAPER, edges=("#F2D5D6", "#E3B1B3"), ring="#F1C4C6", p=GRAPHITE, t=RED, ink=PAPER, quiet="#FBE3E4", hot=PAPER, sh=.4)


def page(cx, cy, w, c, marked=True, n=9):
    """A calendar page on its rings. The mark sits on it and the tick pokes out
    of the pocket."""
    h, r, x, y = w * 1.02, w * .075, cx - w / 2, cy - w * .51
    s = (
        f'<defs><filter id="soft" x="-30%" y="-30%" width="160%" height="170%"><feGaussianBlur stdDeviation="{w * .05:.1f}"/></filter></defs>'
        f'<rect x="{x + w * .05}" y="{y + w * .12}" width="{w * .9}" height="{h * .95}" rx="{r}" fill="#0A0C0E" opacity="{c["sh"]}" filter="url(#soft)"/>'
    )
    for i in (2, 1):
        e = w * .018 * i
        s += f'<rect x="{x + e}" y="{y + h * .5}" width="{w - 2 * e}" height="{h * .5 + e}" rx="{r}" fill="{c["edges"][i - 1]}"/>'
    s += f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{c["page"]}"/>'
    rw, rh, inset = w * .017, w * .068, w * .12
    for i in range(n):
        rx = x + inset + (w - 2 * inset) * i / (n - 1)
        s += f'<rect x="{rx - rw / 2:.2f}" y="{y - rh * .48:.2f}" width="{rw:.2f}" height="{rh:.2f}" rx="{rw / 2:.2f}" fill="{c["ring"]}"/>'
    return s + (at(cx, cy + w * .035, w * .74, logo(c["p"], c["t"])) if marked else "")


def lockup(x, y, size, c=LIGHT, p=None, t=None):
    """Mark and name on one line; y is the baseline, size the type size."""
    k = size * 1.06
    body = g(x - k * .12, y - k * .845, k / 100, logo(p or c["p"], t or c["t"])) + say(NAME, x + k * .93, y, size, c["ink"])
    return body, k * .93 + width(NAME, size)


if __name__ == "__main__":
    # --- Logos ------------------------------------------------------------------
    one = lambda c: dict(LIGHT, p=c, t=c, ink=c, quiet=c, hot=c)
    for skin, c in {"colour": LIGHT, "on-dark": DARK, "black": one("#000000"), "white": one("#FFFFFF")}.items():
        art = logo(c["p"], c["t"])
        save(f"logo/mark-{skin}", doc(100, 100, g(50 - CX, 50 - CY, 1, art)), (2048, 512), True)
        body, w = lockup(20, 128, 130, c)
        save(f"logo/horizontal-{skin}", doc(round(w + 40), 172, body), (3000, 1200), True)
        s = at(300, 160, 260, art) + say(NAME, 300, 385, 108, c["ink"], anchor="m")
        save(f"logo/stacked-{skin}", doc(600, 420, s), (2000,), True)
        s += say(TAG, 300, 446, 36, c["ink"], M, "m") + say(BY, 300, 502, 23, c["quiet"], M, "m")
        save(f"logo/full-{skin}", doc(600, 530, s), (2000,), True)
        save(f"logo/name-{skin}", doc(round(width(NAME, 130)) + 20, 130, say(NAME, 10, 112, 130, c["ink"])), (2000,), True)

    # --- App icons --------------------------------------------------------------
    def icon(radius=0, scale=.70, bg=PAPER, p=GRAPHITE, t=RED):
        rect = f'<rect width="100" height="100" rx="{radius}" fill="{bg}"/>' if bg else ""
        return doc(100, 100, rect + at(50, 50, 100 * scale, logo(p, t)))

    save("app-icons/icon-square", icon(), (1024, 512, 192, 180), True, opaque=True)
    save("app-icons/icon-rounded", icon(23), (1024, 512, 192), True)
    save("app-icons/icon-circle", icon(50, .60), (1024, 512), True)
    save("app-icons/icon-dark", icon(0, .70, GRAPHITE, SNOW, NIGHT_RED), (1024,), True, opaque=True)
    save("app-icons/icon-red", icon(0, .70, RED, PAPER, PAPER), (1024,), True, opaque=True)
    save("app-icons/play-store-512", icon(), (512,), opaque=True)
    save("app-icons/android-foreground-432", icon(0, .53, None), (432,))
    save("app-icons/android-monochrome-432", icon(0, .53, None, PAPER, PAPER), (432,))
    # Before Android 8 there is no adaptive icon, only these.
    for name, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        raster(icon(23), size).save(HERE.parent / f"android_overlay/res/mipmap-{name}/ic_launcher.png", optimize=True)

    def vector(path, size, view, k, *parts):
        """The same artwork as an Android vector drawable."""
        x, y = view / 2 - CX * k, view / 2 - CY * k
        (HERE.parent / "android_overlay/res" / path).write_text(
            f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="{size}dp" android:height="{size}dp"
    android:viewportWidth="{view}" android:viewportHeight="{view}">
''' + "".join(f'    <path android:fillColor="{c}" android:pathData="{d(p, k, x, y)}"/>\n' for p, c in parts) + "</vector>\n")

    vector("drawable/ic_launcher_foreground.xml", 108, 108, .53, (pocket, GRAPHITE), (inner, PAPER), (tail, RED))
    vector("drawable/ic_launcher_monochrome.xml", 108, 108, .53, (mark, PAPER))
    for folder, p, bg, t in [("drawable", GRAPHITE, PORCELAIN, RED), ("drawable-night", SNOW, NIGHT, NIGHT_RED)]:
        vector(f"{folder}/splash_icon.xml", 108, 108, .53, (pocket, p), (inner, bg), (tail, t))
        vector(f"{folder}/splash_mark.xml", 132, 100, 1, (pocket, p), (inner, bg), (tail, t))

    fav = icon(20, .84)
    save("favicon/favicon", fav, (16, 32, 48), True)
    save("favicon/apple-touch-icon", icon(), (180,), opaque=True)
    save("favicon/maskable", icon(0, .58), (192, 512), opaque=True)
    raster(fav, 256).save(HERE / "favicon/favicon.ico", sizes=[(16, 16), (32, 32), (48, 48)])

    # --- Social -----------------------------------------------------------------
    def header(w, h, x, base, size, art, art_size, c=LIGHT, by=True):
        """Name on the left, the calendar page on the right."""
        body, _ = lockup(x, base, size, c)
        s = page(*art, art_size, c) + body + say(TAG, x, base + size * .72, size * .42, c["ink"], M)
        if by:
            s += say(BY, x, base + size * 1.2, size * .24, c["quiet"], M)
        return doc(w, h, s, c["bg"])

    save("social/profile-1024", icon(0, .60), (1024,), opaque=True)
    save("social/profile-dark-1024", icon(0, .60, GRAPHITE, SNOW, NIGHT_RED), (1024,), opaque=True)
    save("social/profile-red-1024", icon(0, .60, RED, PAPER, PAPER), (1024,), opaque=True)
    save("social/profile-red-black-1024", icon(0, .60, RED, GRAPHITE, PAPER), (1024,), opaque=True)
    save("social/x-header-1500x500", header(1500, 500, 390, 235, 112, (1300, 280), 310), opaque=True)
    save("social/linkedin-company-1128x191", header(1128, 191, 300, 92, 64, (1000, 122), 168, by=False), opaque=True)
    save("social/linkedin-personal-1584x396", header(1584, 396, 520, 180, 100, (1400, 225), 250), opaque=True)
    save("social/facebook-cover-1640x624", header(1640, 624, 250, 300, 130, (1360, 350), 420), opaque=True)
    save("social/youtube-banner-2560x1440", header(2560, 1440, 560, 700, 150, (1790, 740), 330), opaque=True)
    save("social/link-preview-1200x630", header(1200, 630, 64, 300, 104, (930, 345), 400), opaque=True)

    def poster(w, h, c, cy, art, y, k=1.0):
        s = page(w / 2, cy, art, c) + say(TAG, w / 2, y, 96 * k, c["ink"], B, "m")
        for n, l in enumerate(LINE):
            s += say(l, w / 2, y + (72 + 50 * n) * k, 38 * k, c["quiet"], M, "m")
        body, lw = lockup(0, 0, 54 * k, c, c["ink"], c["ink"] if c is HOT else None)
        s += g((w - lw) / 2, y + 236 * k, 1, body) + say(BY, w / 2, y + 286 * k, 25 * k, c["quiet"], M, "m")
        return doc(w, h, s, c["bg"])

    save("social/post-square-1080", poster(1080, 1080, LIGHT, 345, 480, 750), opaque=True)
    save("social/post-portrait-1080x1350", poster(1080, 1350, DARK, 470, 640, 975), opaque=True)
    save("social/story-1080x1920", poster(1080, 1920, HOT, 720, 740, 1330), opaque=True)

    # --- Wallpapers -------------------------------------------------------------
    for name, c in {
        "porcelain": LIGHT,
        "graphite": DARK,
        "red": dict(HOT, page=RED, p="#B0161D", t=PAPER, edges=(RED, RED)),
    }.items():
        for size, w, h, cx, cy, art in [
            # Low on phones, clear of the clock; to the right on desktops, clear of icons.
            ("phone-1440x3200", 1440, 3200, 720, 2150, 940),
            ("tablet-2048x2732", 2048, 2732, 1024, 1720, 1050),
            ("desktop-3840x2160", 3840, 2160, 2720, 1130, 1180),
        ]:
            art_ = at(cx, cy, art * 1.25, logo(c["p"], c["t"])) if name == "red" else page(cx, cy, art, c)
            save(f"wallpapers/{name}-{size}", doc(w, h, art_, c["bg"]), opaque=True)

    # --- One-page guide -----------------------------------------------------------
    GW, GH = 1600, 2330
    s = f'<rect width="{GW}" height="640" fill="{PORCELAIN}"/>' + page(1240, 350, 420, LIGHT)
    s += lockup(100, 290, 124)[0] + say(TAG, 100, 380, 52, GRAPHITE, S)
    s += "".join(say(l, 100, 450 + 40 * n, 30, QUIET, M) for n, l in enumerate(LINE)) + say(BY, 100, 560, 26, QUIET, M)

    def para(lines, x, y, size=27, colour=GRAPHITE):
        return "".join(say(l, x, y + size * 1.42 * n, size, colour, M) for n, l in enumerate(lines) if l)

    s += say("The mark", 100, 750, 46, GRAPHITE, S)
    s += para(["A pocket with a tick in it. Inside the pocket the tick is", "cut out; where it leaves the pocket it turns red.", "",
               "In one colour, the tick stays the colour of the pocket.", "Leave space around it equal to the height of the red", "part. Smallest size: 16 px. The calendar page is for", "large pictures only, 300 px and up."], 100, 805)
    for n, (bg, p, t) in enumerate([(PAPER, GRAPHITE, RED), (GRAPHITE, SNOW, NIGHT_RED), (RED, PAPER, PAPER), (PORCELAIN, GRAPHITE, RED)]):
        x, y = 900 + (n % 2) * 310, 710 + (n // 2) * 200
        s += f'<rect x="{x}" y="{y}" width="290" height="180" rx="22" fill="{bg}" stroke="#D5D9DB" stroke-width="{2 if bg == PAPER else 0}"/>' + at(x + 145, y + 90, 140, logo(p, t))

    s += say("The name", 100, 1190, 46, GRAPHITE, S) + say(NAME, 100, 1300, 104, GRAPHITE)
    s += para(["Capital T, capital P, no space, in one colour.", "Web address, social handles and code: tickpocket"], 720, 1255)

    s += say("Colours", 100, 1430, 46, GRAPHITE, S)
    for n, (name, c, use, ink) in enumerate([
        ("Porcelain", PORCELAIN, "Backgrounds", GRAPHITE), ("Paper", PAPER, "Pages, app icon", GRAPHITE),
        ("Graphite", GRAPHITE, "Logo, text, buttons", PAPER), ("Calendar red", RED, "The tick, today, due", PAPER),
    ]):
        x = 100 + n * 355
        s += f'<rect x="{x}" y="1470" width="335" height="230" rx="22" fill="{c}" stroke="#D5D9DB" stroke-width="{2 if c == PAPER else 0}"/>'
        s += say(name, x + 24, 1592, 32, ink, S) + say(c, x + 24, 1632, 25, ink, M) + say(use, x + 24, 1670, 23, ink, M)
    s += para(["Red is for one thing at a time. On dark backgrounds use #E5484D for the tick and #FF8A84 for red text."], 100, 1755)

    s += say("Type", 100, 1870, 46, GRAPHITE, S)
    s += say("Instrument Sans Bold", 100, 1955, 66, GRAPHITE) + para(["The name and big headlines."], 100, 2002)
    s += say("Instrument Sans SemiBold", 100, 2085, 46, GRAPHITE, S) + para(["Totals, headings and buttons."], 100, 2130)
    s += say("Instrument Sans Medium", 100, 2208, 38, GRAPHITE, M) + para(["Supporting lines."], 100, 2252)
    s += say("Please don't", 1000, 1870, 46, GRAPHITE, S)
    s += para(["Tilt, stretch or outline the mark", "Colour one half of the name", "Write tickpocket, Tickpocket or", "  Tick Pocket in a sentence", "Shorten it to TP or T&P", "Put the logo on a busy photo"], 1000, 1925)
    guide = doc(GW, GH, s, PAPER)
    save("brand-guide", guide, (1600,), opaque=True)
    subprocess.run(["rsvg-convert", "--unlimited", "-f", "pdf", "-o", str(HERE / "brand-guide.pdf")], input=guide.encode(), check=True)

    # --- Store pictures from real app screens ------------------------------------
    shots = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else None

    def phone(name, w, edge=GRAPHITE):
        """A screenshot in a plain phone body."""
        im = Image.open(shots / f"{name}.png").convert("RGB")
        h = round(im.height * w / im.width)
        im = im.resize((w, h), Image.LANCZOS)
        b, r = round(w * .024), round(w * .11)
        big = Image.new("L", ((w + 2 * b) * 2, (h + 2 * b) * 2), 0)
        ImageDraw.Draw(big).rounded_rectangle((0, 0, big.width - 1, big.height - 1), (r + b) * 2, fill=255)
        body = Image.new("RGBA", (w + 2 * b, h + 2 * b), edge)
        body.putalpha(big.resize(body.size, Image.LANCZOS))
        m = Image.new("L", (w * 2, h * 2), 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, w * 2 - 1, h * 2 - 1), r * 2, fill=255)
        body.paste(im, (b, b), m.resize((w, h), Image.LANCZOS))
        return body

    if shots:
        s = lockup(64, 220, 84)[0] + say(TAG, 64, 290, 40, GRAPHITE, S)
        s += "".join(say(l, 64, 344 + 34 * n, 25, QUIET, M) for n, l in enumerate(LINE)) + say(BY, 64, 436, 21, QUIET, M)
        base = raster(doc(1024, 500, s, PORCELAIN)).convert("RGBA")
        p = phone("home", 290)
        base.alpha_composite(p.crop((0, 0, p.width, 500 - 52)), (664, 52))
        (HERE / "store").mkdir(exist_ok=True)
        base.convert("RGB").save(HERE / "store/feature-graphic-1024x500.png")

        for n, (shot, bg, ink, lines) in enumerate([
            ("home", PORCELAIN, GRAPHITE, ["See what's left", "to pay this month"]),
            ("turn_1", RED, PAPER, ["Turn the page to see", "what comes next"]),
            ("editor_reminders", PAPER, GRAPHITE, ["Get reminded weeks,", "days or hours before"]),
            ("everything_plain", PORCELAIN, GRAPHITE, ["Everything you pay for,", "in one list"]),
            ("dark", GRAPHITE, PAPER, ["Easy on the eyes", "at night"]),
        ], 1):
            s = "".join(say(l, 540, 190 + 92 * i, 84, ink, S, "m") for i, l in enumerate(lines))
            base = raster(doc(1080, 1920, s, bg)).convert("RGBA")
            p = phone(shot, 760, "#4A5056" if bg == GRAPHITE else GRAPHITE)
            base.alpha_composite(p.crop((0, 0, p.width, 1920 - 380)), ((1080 - p.width) // 2, 380))
            base.convert("RGB").save(HERE / f"store/screenshot-{n}-1080x1920.png")
    print("done")
