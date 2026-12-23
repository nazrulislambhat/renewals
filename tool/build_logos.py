#!/usr/bin/env python3
"""Rebuilds assets/logos from open icon sets. Needs rsvg-convert and Pillow.

  npm pack simple-icons @iconify-json/logos @lobehub/icons-static-svg
  (unpack each, then) tool/build_logos.py <folder holding the unpacked packages>

brands.tsv columns: kind, slug, title, hex, aliases (a|b), data, popular (1 or empty)
  p  one-colour glyph on the brand's colour; data is an SVG path in a 24 box
  c  full-colour logo; the image is color/<slug>.png
  w  no open logo; data is the website the app asks for one
"""
import glob
import io
import json
import pathlib
import re
import subprocess
import sys

from PIL import Image

SRC = pathlib.Path(sys.argv[1])
OUT = pathlib.Path("assets/logos")


def norm(s):
    return re.sub(r"[^a-z0-9]", "", s.lower().replace("+", "plus").replace("&", "and"))


def one(pattern):
    return pathlib.Path(sorted(glob.glob(str(SRC / pattern)))[-1])


# Shown in full colour when an open colour version exists.
POPULAR = """netflix spotify youtube youtubemusic google googledrive googleplay gmail
googlegemini googlecloud googlemeet googlephotos googlecalendar figma notion dropbox
discord slack github gitlab trello asana jira linear zapier shopify wix wordpress
webflow framer patreon medium twitch telegram whatsapp evernote todoist airtable
duolingo coursera udemy codecademy grammarly mailchimp hubspot stripe visa mastercard
cloudflare digitalocean vercel netlify supabase firebase sanity perplexity claude
postman bitwarden 1password lastpass uber strava soundcloud adobe openai microsoft
linkedin aws""".split()

ALIASES = {
    "youtube": ["YouTube Premium", "YT Premium"],
    "openai": ["ChatGPT", "ChatGPT Plus", "ChatGPT Go", "Chat GPT", "GPT Plus"],
    "claude": ["Claude Pro", "Claude Max", "Claude AI"],
    "microsoft": ["Microsoft 365", "Office 365", "MS Office", "MS 365", "OneDrive"],
    "adobe": ["Adobe Creative Cloud", "Creative Cloud", "Adobe CC"],
    "aws": ["Amazon Web Services"],
    "googleone": ["Google Storage"],
    "googlegemini": ["Gemini", "Gemini Advanced", "Google AI Pro"],
    "icloud": ["iCloud Plus", "Apple Storage"],
    "appletv": ["Apple TV Plus"],
    "airtel": ["Airtel Fiber", "Airtel Xstream", "Airtel Black"],
    "jio": ["JioFiber", "Jio AirFiber", "Reliance Jio"],
    "swiggy": ["Swiggy One"],
    "zomato": ["Zomato Gold"],
    "playstation": ["PlayStation Plus", "PS Plus", "PSN"],
    "github": ["GitHub Pro"],
    "linkedin": ["LinkedIn Premium"],
    "x": ["Twitter", "X Premium", "Twitter Blue"],
    "hbomax": ["Max"],
}

# No open logo exists for these, so the app fetches one from the site.
WEB = """
Google One=one.google.com
Amazon Prime|Amazon Prime Membership=amazon.in
Prime Video|Amazon Prime Video=primevideo.com
JioHotstar|Hotstar|Disney Hotstar|Disney+ Hotstar=hotstar.com
Disney+|Disney Plus=disneyplus.com
SonyLIV|Sony LIV=sonyliv.com
ZEE5|Zee 5=zee5.com
Hulu=hulu.com
Peacock|Peacock TV=peacocktv.com
Lionsgate Play=lionsgateplay.com
Sun NXT=sunnxt.com
aha|aha video=aha.video
Hoichoi=hoichoi.tv
ALTT|ALTBalaji=altt.co.in
Discovery+|Discovery Plus=discoveryplus.in
FanCode=fancode.com
JioSaavn|Saavn=jiosaavn.com
Gaana=gaana.com
Wynk Music=wynk.in
Kuku FM=kukufm.com
Pocket FM=pocketfm.com
Vi|Vodafone Idea|Vi Postpaid=myvi.in
BSNL|BSNL Fiber=bsnl.co.in
ACT Fibernet|ACT|ACT Broadband=actcorp.in
Hathway=hathway.com
Tata Play|Tata Sky|Tata Play Fiber=tataplay.com
Dish TV=dishtv.in
d2h=d2h.com
Excitel=excitel.com
Flipkart|Flipkart Plus|Flipkart Black=flipkart.com
Myntra=myntra.com
Blinkit=blinkit.com
Zepto|Zepto Pass=zeptonow.com
BigBasket|bbstar=bigbasket.com
Nykaa=nykaa.com
Tata Neu=tataneu.com
Ola=olacabs.com
Rapido=rapido.bike
Cult.fit|Cultpass|Cult|Cure.fit=cult.fit
HealthifyMe|Healthify=healthifyme.com
Fittr=fittr.com
Times Prime=timesprime.com
Cred=cred.club
LIC|Life Insurance Corporation=licindia.in
Policybazaar=policybazaar.com
Digit Insurance=godigit.com
Acko=acko.com
Star Health|Star Health Insurance=starhealth.in
Niva Bupa=nivabupa.com
SBI|State Bank of India|SBI Card=sbi.co.in
BESCOM=bescom.co.in
Tata Power=tatapower.com
Adani Electricity=adanielectricity.com
Indane|Indane Gas=indane.co.in
Groww=groww.in
Upstox=upstox.com
Xbox|Xbox Game Pass|Game Pass=xbox.com
Nintendo Switch Online|Nintendo=nintendo.com
Canva|Canva Pro=canva.com
Kindle Unlimited|Kindle|Amazon Kindle=read.amazon.com
Calm=calm.com
The New York Times|New York Times|NYT=nytimes.com
The Economist=economist.com
Financial Times=ft.com
Wall Street Journal|WSJ=wsj.com
The Hindu=thehindu.com
The Ken=the-ken.com
Bloomberg=bloomberg.com
Everand=everand.com
Blinkist=blinkist.com
NordPass=nordpass.com
Leonardo AI=leonardo.ai
Physics Wallah|PW=pw.live
Unacademy=unacademy.com
BYJU'S|Byjus=byjus.com
Vedantu=vedantu.com
Scaler=scaler.com
GeeksforGeeks Premium=geeksforgeeks.org
Tinder|Tinder Gold=tinder.com
Bumble=bumble.com
Hinge=hinge.co
Shaadi.com|Shaadi=shaadi.com
Naukri=naukri.com
Truecaller=truecaller.com
Splitwise=splitwise.com
YNAB=ynab.com
Costco=costco.com
Walmart+|Walmart=walmart.com
Instacart=instacart.com
"""


def rasterise(svg, slug):
    """Centres a logo on a white tile, trimmed, at the padding icons use."""
    png = subprocess.run(
        ["rsvg-convert", "-h", "400", "--keep-aspect-ratio"],
        input=svg.encode(), capture_output=True,
    ).stdout
    if not png:
        return False
    im = Image.open(io.BytesIO(png)).convert("RGBA")
    box = im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    if not box:
        return False
    im = im.crop(box)
    if not 0.55 < im.width / im.height < 1.8:
        return False  # A wordmark: unreadable at 28 px.
    # White artwork would vanish on a white tile.
    small = im.resize((40, 40))
    ink = [p for p in small.get_flattened_data() if p[3] > 128]
    if not ink or sum(min(p[:3]) for p in ink) / len(ink) > 235:
        return False
    im.thumbnail((104, 104), Image.LANCZOS)
    tile = Image.new("RGB", (144, 144), "white")
    tile.paste(im, ((144 - im.width) // 2, (144 - im.height) // 2), im)
    tile.quantize(128).save(OUT / "color" / f"{slug}.png", optimize=True)
    return True


def pretty(slug):
    small = {"ai": "AI", "aws": "AWS", "ibm": "IBM", "tv": "TV", "vpn": "VPN", "openai": "OpenAI", "linkedin": "LinkedIn"}
    return " ".join(small.get(w, w[:1].upper() + w[1:]) for w in slug.split("-"))


for old in (OUT / "color").glob("*.png"):
    old.unlink()

rows, taken = {}, set()


def add(kind, title, hex_, aliases, data):
    slug = norm(title)
    if not slug or slug in rows:
        return False
    keep = []
    for a in [*aliases, *ALIASES.get(slug, [])]:
        if norm(a) and norm(a) != slug and norm(a) not in {norm(k) for k in keep}:
            keep.append(a.replace("|", " "))
    rows[slug] = [kind, slug, title, hex_, "|".join(keep), data]
    return True


# 1. Colour artwork available, by normalised name.
logos = json.loads(one("iconify-json-logos-*/package/icons.json").read_text())
colour = {}
for name, icon in logos["icons"].items():
    w = icon.get("width", logos.get("width", 256))
    h = icon.get("height", logos.get("height", 256))
    svg = (
        '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
        f'viewBox="{icon.get("left", 0)} {icon.get("top", 0)} {w} {h}" width="{w}" height="{h}" color="#111">{icon["body"]}</svg>'
    )
    base = name.removesuffix("-icon")
    # Prefer the "-icon" version over a wordmark.
    if name.endswith("-icon") or norm(base) not in colour:
        colour[norm(base)] = (pretty(base), svg)
lobe = one("lobehub-icons-static-svg-*/package") / "icons"
for f in sorted(lobe.glob("*.svg")):
    base = f.stem.removesuffix("-color")
    if re.search(r"-(text|brand|text-cn)(-|$)", f.stem) or norm(base) in colour:
        continue
    best = lobe / f"{base}-color.svg"
    colour[norm(base)] = (pretty(base), (best if best.exists() else f).read_text())

# 2. Simple Icons, in colour for the popular ones.
data = json.loads(one("simple-icons-*/package/data/simple-icons.json").read_text())
icons = one("simple-icons-*/package") / "icons"
subs = {"+": "plus", ".": "dot", "&": "and", "đ": "d", "ħ": "h", "ı": "i", "ĸ": "k", "ŀ": "l", "ł": "l", "ß": "ss", "ŧ": "t", "ø": "o"}
import unicodedata

for i in data if isinstance(data, list) else data["icons"]:
    slug = i.get("slug")
    if not slug:
        slug = "".join(subs.get(c, c) for c in i["title"].lower())
        slug = re.sub(r"[^a-z\d]", "", unicodedata.normalize("NFD", slug))
    path = re.search(r'<path d="([^"]+)"', (icons / f"{slug}.svg").read_text())[1]
    aka = i.get("aliases", {})
    aliases = [*aka.get("aka", []), *(d["title"] for d in aka.get("dup", []))]
    key = norm(i["title"])
    if key in POPULAR and key in colour and rasterise(colour[key][1], key):
        add("c", i["title"], "FFFFFF", aliases, "")
    else:
        add("p", i["title"], i["hex"], aliases, path)

# 3. Colour logos Simple Icons lacks.
for key, (title, svg) in colour.items():
    if key.startswith("aws") and key != "aws":
        continue  # Dozens of internal AWS products nobody subscribes to by name.
    if key not in rows and rasterise(svg, key):
        if not add("c", title, "FFFFFF", [], ""):
            (OUT / "color" / f"{key}.png").unlink()

# 4. Everything else worth knowing, by website.
for line in WEB.strip().splitlines():
    names, domain = line.rsplit("=", 1)
    title, *aliases = names.split("|")
    if not add("w", title, "", aliases, domain):
        print("already have", title)

for r in rows.values():
    known = r[0] == "w" or r[1] in POPULAR or r[1] in ALIASES
    r.append("1" if known else "")

# An alias must not shadow another service's real name.
for r in rows.values():
    r[4] = "|".join(a for a in r[4].split("|") if a and (norm(a) not in rows))
(OUT / "brands.tsv").write_text(
    "\n".join("\t".join(c.replace("\t", " ") for c in r) for r in rows.values()) + "\n"
)
print({k: sum(r[0] == k for r in rows.values()) for k in "pcw"})
print("popular without colour:", [p for p in POPULAR if rows.get(p, "x")[0] != "c"])
