#!/usr/bin/env python3
"""Draws the whole tickpocket brand kit into this folder.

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
import pathops
from mark import LineCap, LineJoin, Path, d, inner, mark, pocket, tail, text
from mark import tick as whole_tick

INDIGO, MARIGOLD, WASH, MIDNIGHT, WHITE = "#2B2FA8", "#FFB52E", "#E3E8FF", "#14153D", "#FFFFFF"
SEAM = "#3A3FC2"  # Pocket on indigo cloth.
B, M, MONO = "familjen-grotesk-latin-700-normal", "familjen-grotesk-latin-500-normal", "space-mono-latin-700-normal"
CX, CY = 49.88, 50.39  # Optical centre of the mark.
TAG = "Never miss a renewal."
LINE = ["Subscriptions, bills, domains and", "recurring payments — all in one pocket."]
BY = "PRODUCT BY STACKNOTHING"

# Stitch line: the pocket's edge moved inwards.
def inset(by):
    edge = Path(pocket)
    edge.stroke(by * 2, LineCap.BUTT_CAP, LineJoin.MITER_JOIN, 4)
    edge.convertConicsToQuads()
    return d(pathops.op(pocket, edge, pathops.PathOp.DIFFERENCE))





def g(x, y, k, body, extra=""):
    return f'<g transform="translate({x:.2f} {y:.2f}) scale({k:.4f})" {extra}>{body}</g>'


def fill(path, colour, extra=""):
    return f'<path d="{path}" fill="{colour}" {extra}/>'


def logo(p=INDIGO, i=None):
    """The mark. Without [i] the tick is a real hole."""
    if i is None:
        return fill(d(mark), p)
    return fill(d(pocket), p) + fill(d(inner), i) + fill(d(tail), p)


def at(cx, cy, size, body):
    """Centres mark artwork on a point; size is its 100-unit box."""
    k = size / 100
    return g(cx - CX * k, cy - CY * k, k, body)


def say(s, x, y, size, colour, font=B, anchor="l", track=None):
    path, w = text(s, font, size, track if track is not None else (-0.03 if font == B else -0.01 if font == M else 0))
    return g(x - {"l": 0, "m": w / 2, "r": w}[anchor], y, 1, fill(path, colour))


def width(s, size, font=B, track=-0.03):
    return text(s, font, size, track)[1]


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
        im.save(out.with_name(f"{out.name}{f'-{w}' if len(widths) > 1 else ''}.png"))


def twill(op, k=1.0, colour="#fff"):
    """Denim's diagonal weave."""
    s = 9 * k
    return (
        f'<defs><pattern id="tw" width="{s}" height="{s}" patternUnits="userSpaceOnUse" patternTransform="rotate(-58)">'
        f'<rect width="{s}" height="{s * .42}" fill="{colour}" opacity="{op}"/></pattern></defs>'
    )


def sewn(size, cloth, thread, tick, tail_colour=None, weave=True):
    """The mark as a real pocket: woven cloth, two rows of stitches, rivets."""
    k = size / 100
    st = f'fill="none" stroke="{thread}" stroke-width=".75" stroke-linecap="round" stroke-dasharray="2.5 1.7"'
    s = fill(d(pocket), cloth)
    if weave:
        # Same thread as the background, leaning the other way like a sewn-on patch.
        t = max(size * .0125, 7) / k
        s += (
            f'<defs><pattern id="pw" width="{t}" height="{t}" patternUnits="userSpaceOnUse" patternTransform="rotate(58)">'
            f'<rect width="{t}" height="{t * .42}" fill="#fff" opacity=".085"/></pattern></defs>'
        ) + fill(d(pocket), "url(#pw)")
    s += f'<path d="{inset(2.6)}" {st}/><path d="{inset(4.6)}" {st}/>'
    # The cloth shows round the tick, so stitches never touch it.
    s += f'<path d="{d(inner)}" fill="{cloth}" stroke="{cloth}" stroke-width="3" clip-path="url(#pk)"/>'
    # In one colour, draw the tick whole so no seam shows at the pocket's edge.
    s += fill(d(inner), tick) + fill(d(tail), tail_colour) if tail_colour not in (None, tick) else fill(d(whole_tick), tick)
    return f'<defs><clipPath id="pk"><path d="{d(pocket)}"/></clipPath></defs>' + s


def lockup(x, y, size, ink, p=INDIGO, i=None):
    """Mark and name on one line; y is the baseline, size the type size."""
    k = size * 1.02
    body = g(x - k * .12, y - k * .82, k / 100, logo(p, i)) + say("tickpocket", x + k * .92, y, size, ink)
    return body, k * .92 + width("tickpocket", size)


# --- Logos ------------------------------------------------------------------
SKINS = {"colour": (MIDNIGHT, INDIGO), "indigo": (INDIGO, INDIGO), "black": ("#000000", "#000000"), "white": (WHITE, WHITE)}
for skin, (ink, p) in SKINS.items():
    save(f"logo/mark-{skin}", doc(100, 100, g(50 - CX, 50 - CY, 1, logo(p))), (2048, 512), True)
    body, w = lockup(20, 128, 130, ink, p)
    save(f"logo/horizontal-{skin}", doc(round(w + 40), 190, body), (3000, 1200), True)
    s = at(300, 170, 260, logo(p)) + say("tickpocket", 300, 400, 110, ink, anchor="m")
    save(f"logo/stacked-{skin}", doc(600, 450, s), (2000,), True)
    s += say(TAG, 300, 462, 36, ink, M, "m") + say(BY, 300, 520, 17, ink, MONO, "m", .06)
    save(f"logo/full-{skin}", doc(600, 550, s), (2000,), True)
    save(f"logo/name-{skin}", doc(round(width("tickpocket", 130)) + 20, 170, say("tickpocket", 10, 125, 130, ink)), (2000,), True)


# --- App icons --------------------------------------------------------------
def icon(radius=0, scale=.70, bg=MARIGOLD, p=INDIGO, i=WHITE):
    rect = f'<rect width="100" height="100" rx="{radius}" fill="{bg}"/>' if bg else ""
    return doc(100, 100, rect + at(50, 50, 100 * scale, logo(p, i)))


save("app-icons/icon-square", icon(), (1024, 512, 192, 180), True, opaque=True)
save("app-icons/icon-rounded", icon(23), (1024, 512, 192), True)
save("app-icons/icon-circle", icon(50, .60), (1024, 512), True)
save("app-icons/icon-indigo", icon(0, .70, INDIGO, WHITE, INDIGO), (1024,), True, opaque=True)
save("app-icons/icon-midnight", icon(0, .70, MIDNIGHT, MARIGOLD, MIDNIGHT), (1024,), True, opaque=True)
save("app-icons/play-store-512", icon(), (512,), opaque=True)
save("app-icons/android-foreground-432", icon(0, .57, None), (432,))
save("app-icons/android-monochrome-432", icon(0, .57, None, WHITE, None), (432,))
fav = icon(20, .86)
save("favicon/favicon", fav, (16, 32, 48), True)
save("favicon/apple-touch-icon", icon(), (180,), opaque=True)
save("favicon/maskable", icon(0, .58), (192, 512), opaque=True)
raster(fav, 256).save(HERE / "favicon/favicon.ico", sizes=[(16, 16), (32, 32), (48, 48)])


# --- Social -----------------------------------------------------------------
def header(w, h, x, base, size, art, art_size, sub=True, by=True):
    """Name on the left, a big sewn pocket running off the edge on the right."""
    s = twill(.07, 1.1) + f'<rect width="{w}" height="{h}" fill="url(#tw)"/>'
    s += at(*art, art_size, sewn(art_size, SEAM, MARIGOLD, MARIGOLD))
    body, _ = lockup(x, base, size, WHITE, WHITE)
    s += body
    if sub:
        s += say(TAG, x, base + size * .72, size * .42, MARIGOLD, B)
    if by:
        s += say(BY, x, base + size * 1.22, size * .15, WASH, MONO, track=.06)
    return doc(w, h, s, INDIGO)


save("social/profile-1024", icon(0, .60), (1024,), opaque=True)
save("social/profile-indigo-1024", icon(0, .60, INDIGO, WHITE, INDIGO), (1024,), opaque=True)
save("social/x-header-1500x500", header(1500, 500, 390, 235, 112, (1270, 262), 440), opaque=True)
save("social/linkedin-company-1128x191", header(1128, 191, 300, 88, 66, (1010, 120), 270, by=False), opaque=True)
save("social/linkedin-personal-1584x396", header(1584, 396, 520, 180, 100, (1400, 240), 470), opaque=True)
save("social/facebook-cover-1640x624", header(1640, 624, 250, 300, 130, (1310, 360), 680), opaque=True)
save("social/youtube-banner-2560x1440", header(2560, 1440, 560, 700, 150, (1790, 760), 760), opaque=True)
save("social/link-preview-1200x630", header(1200, 630, 64, 290, 108, (955, 345), 540), opaque=True)


def poster(w, h, bg, cloth, thread, tick, tail_c, ink, sub_ink, cy, art, y, k=1.0, weave="#fff"):
    s = twill(.07, 1.3, weave) + (f'<rect width="{w}" height="{h}" fill="url(#tw)"/>' if bg != MARIGOLD else "")
    s += at(w / 2, cy, art, sewn(art, cloth, thread, tick, tail_c))
    s += say(TAG, w / 2, y, 96 * k, ink, B, "m")
    for n, l in enumerate(LINE):
        s += say(l, w / 2, y + (72 + 50 * n) * k, 38 * k, sub_ink, M, "m")
    body, lw = lockup(0, 0, 56 * k, ink, ink)
    s += g((w - lw) / 2, y + 236 * k, 1, body)
    s += say(BY, w / 2, y + 292 * k, 19 * k, sub_ink, MONO, "m", .06)
    return doc(w, h, s, bg)


GOLD = (MARIGOLD, INDIGO, MARIGOLD, WHITE, INDIGO, MIDNIGHT, MIDNIGHT)
BLUE = (INDIGO, SEAM, MARIGOLD, MARIGOLD, MARIGOLD, WHITE, WASH)
save("social/post-square-1080", poster(1080, 1080, *GOLD, 350, 560, 740), opaque=True)
save("social/post-portrait-1080x1350", poster(1080, 1350, *BLUE, 470, 740, 960), opaque=True)
save("social/story-1080x1920", poster(1080, 1920, *GOLD, 720, 860, 1330), opaque=True)

# --- Wallpapers -------------------------------------------------------------
NIGHT = "#0C0D26"
for name, (bg, cloth, thread, tick, tail_c, weave) in {
    "denim": (INDIGO, SEAM, MARIGOLD, MARIGOLD, MARIGOLD, .08),
    "marigold": (MARIGOLD, INDIGO, MARIGOLD, WHITE, INDIGO, .07),
    "wash": (WASH, "#C6D0FF", INDIGO, INDIGO, INDIGO, .28),
    "midnight": (NIGHT, MIDNIGHT, "#5A60E0", MARIGOLD, MARIGOLD, .035),
}.items():
    for size, w, h, cx, cy, art in [
        # Low on phones, clear of the clock; to the right on desktops, clear of icons.
        ("phone-1440x3200", 1440, 3200, 700, 2230, 1500),
        ("tablet-2048x2732", 2048, 2732, 1024, 1800, 1650),
        ("desktop-3840x2160", 3840, 2160, 2720, 1230, 1950),
    ]:
        s = twill(weave, 2.2)
        if bg != MARIGOLD:
            s += f'<rect width="{w}" height="{h}" fill="url(#tw)" opacity=".8"/>'
        s += at(cx, cy, art, sewn(art, cloth, thread, tick, tail_c))
        save(f"wallpapers/{name}-{size}", doc(w, h, s, bg), opaque=True)

# --- One-page guide -----------------------------------------------------------
GW, GH = 1600, 2260
s = twill(.07, 1.3) + f'<rect width="{GW}" height="640" fill="{INDIGO}"/><rect width="{GW}" height="640" fill="url(#tw)"/>'
s += at(1240, 330, 640, sewn(640, SEAM, MARIGOLD, MARIGOLD))
body, _ = lockup(100, 300, 130, WHITE, WHITE)
s += body + say(TAG, 100, 390, 54, MARIGOLD) + "".join(say(l, 100, 460 + 40 * n, 31, WASH, M) for n, l in enumerate(LINE))
s += say(BY, 100, 560, 17, WASH, MONO, track=.06)


def para(lines, x, y, size=27, colour=MIDNIGHT):
    return "".join(say(l, x, y + size * 1.42 * n, size, colour, M) for n, l in enumerate(lines) if l)


s += say("The mark", 100, 750, 46, MIDNIGHT)
s += para(["A pocket with a tick in it. Inside the pocket the tick is", "cut out; where it leaves the pocket it turns solid. That", "flip is the idea, so it works in a single colour.", "",
           "Leave space around it equal to the height of the tick's", "tail. Smallest size: 16 px. The stitched version is for", "large pictures only, 300 px and up."], 100, 805)
for n, (bg, p, i) in enumerate([(MARIGOLD, INDIGO, WHITE), (INDIGO, WHITE, INDIGO), (MIDNIGHT, MARIGOLD, MIDNIGHT), (WASH, INDIGO, WASH)]):
    x, y = 900 + (n % 2) * 310, 710 + (n // 2) * 200
    s += f'<rect x="{x}" y="{y}" width="290" height="180" rx="14" fill="{bg}"/>' + at(x + 145, y + 90, 140, logo(p, i))

s += say("Colours", 100, 1230, 46, MIDNIGHT)
for n, (name, c, use, ink) in enumerate([
    ("Pocket indigo", INDIGO, "Logo, buttons, today", WHITE), ("Stitch marigold", MARIGOLD, "App icon, highlights", MIDNIGHT),
    ("Midnight", MIDNIGHT, "Text, dark pictures", WHITE), ("Wash", WASH, "Soft backgrounds", MIDNIGHT),
]):
    x = 100 + n * 355
    s += f'<rect x="{x}" y="1270" width="335" height="250" rx="14" fill="{c}"/>'
    s += say(name, x + 24, 1410, 32, ink) + say(c, x + 24, 1450, 25, ink, M) + say(use, x + 24, 1488, 23, ink, M)
s += para(["Marigold is never text on white: it is too pale to read. Put it on indigo or midnight."], 100, 1575)

s += say("Type", 100, 1690, 46, MIDNIGHT)
s += say("Familjen Grotesk Bold", 100, 1775, 66, MIDNIGHT) + para(["The name and headlines. The name is always lowercase."], 100, 1820)
s += say("Familjen Grotesk Medium", 100, 1910, 44, MIDNIGHT, M) + para(["Short supporting lines. Inside the app, text is set in Inter."], 100, 1955)
s += say(BY, 100, 2045, 30, MIDNIGHT, MONO, track=.06) + para(["Space Mono Bold, borrowed from StackNothing, for this line only."], 100, 2090)

s += say("Please don't", 1000, 1690, 46, MIDNIGHT)
s += para(["Tilt, stretch or outline the mark", "Fill the tick and tail in different", "  colours from the versions above", "Write Tickpocket or TickPocket", "Put the logo on a busy photo"], 1000, 1745)
guide = doc(GW, GH, s, WHITE)
save("brand-guide", guide, (1600,), opaque=True)
subprocess.run(["rsvg-convert", "--unlimited", "-f", "pdf", "-o", str(HERE / "brand-guide.pdf")], input=guide.encode(), check=True)

# --- Store pictures from real app screens ------------------------------------
shots = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else None


def phone(name, w):
    """A screenshot in a plain dark phone body."""
    im = Image.open(shots / f"{name}.png").convert("RGB")
    h = round(im.height * w / im.width)
    im = im.resize((w, h), Image.LANCZOS)
    b, r = round(w * .028), round(w * .11)
    big = Image.new("L", ((w + 2 * b) * 2, (h + 2 * b) * 2), 0)
    ImageDraw.Draw(big).rounded_rectangle((0, 0, big.width - 1, big.height - 1), (r + b) * 2, fill=255)
    body = Image.new("RGBA", (w + 2 * b, h + 2 * b), MIDNIGHT)
    body.putalpha(big.resize(body.size, Image.LANCZOS))
    m = Image.new("L", (w * 2, h * 2), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, w * 2 - 1, h * 2 - 1), r * 2, fill=255)
    body.paste(im, (b, b), m.resize((w, h), Image.LANCZOS))
    return body


if shots:
    s = twill(.07) + '<rect width="1024" height="500" fill="url(#tw)"/>'
    body, _ = lockup(64, 220, 88, WHITE, WHITE)
    s += body + say(TAG, 64, 290, 42, MARIGOLD) + "".join(say(l, 64, 346 + 34 * n, 25, WASH, M) for n, l in enumerate(LINE))
    s += say(BY, 64, 440, 13, WASH, MONO, track=.06)
    base = raster(doc(1024, 500, s, INDIGO)).convert("RGBA")
    p = phone("home", 290)
    base.alpha_composite(p.crop((0, 0, p.width, 500 - 52)), (664, 52))
    (HERE / "store").mkdir(exist_ok=True)
    base.convert("RGB").save(HERE / "store/feature-graphic-1024x500.png")

    for n, (shot, bg, ink, lines) in enumerate([
        ("home", MARIGOLD, MIDNIGHT, ["See what's left", "to pay this month"]),
        ("turn_1", INDIGO, WHITE, ["Flip to next month,", "like a real calendar"]),
        ("editor", WASH, MIDNIGHT, ["Get reminded weeks,", "days or hours before"]),
        ("dark", MIDNIGHT, WHITE, ["Easy on the eyes", "at night"]),
    ], 1):
        s = "".join(say(l, 540, 190 + 92 * i, 88, ink, B, "m") for i, l in enumerate(lines))
        base = raster(doc(1080, 1920, s, bg)).convert("RGBA")
        p = phone(shot, 760)
        if bg == MIDNIGHT:  # Keep the phone's edge visible.
            ring = Image.new("RGBA", (p.width + 8, p.height + 8), "#5A60E0")
            ring.putalpha(p.getchannel("A").resize(ring.size))
            base.alpha_composite(ring.crop((0, 0, ring.width, 1920 - 376)), ((1080 - ring.width) // 2, 376))
        base.alpha_composite(p.crop((0, 0, p.width, 1920 - 380)), ((1080 - p.width) // 2, 380))
        base.convert("RGB").save(HERE / f"store/screenshot-{n}-1080x1920.png")
print("done")
