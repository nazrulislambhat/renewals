#!/usr/bin/env python3
"""Writes the homepage, site/index.html, with its icons from assets/icons/things.json.
Run `python3 site-src/home.py` after changing the words or icons here, then
`python3 site-src/pages.py`, which stamps the files for browsers."""
import html
import json
import pathlib

ROOT = pathlib.Path(__file__).parent.parent
things = json.loads((ROOT / 'assets/icons/things.json').read_text())
ICON = {name: icon for _, name, icon, _ in things['rows']}
MARK = '<symbol id="mark" viewBox="8 4 84 92"><path class="pocket" d="M12.00,37.00C12.00,34.24 14.24,32.00 17.00,32.00L61.05,32.00L39.81,61.18L31.57,52.93Q29.88,51.25 27.50,51.25Q25.12,51.25 23.43,52.93Q21.75,54.62 21.75,57.00Q21.75,59.38 23.43,61.07L36.43,74.07Q38.12,75.75 40.50,75.75Q42.88,75.75 44.57,74.07Q44.88,73.75 45.15,73.38L74.34,33.28C75.36,34.20 76.00,35.52 76.00,37.00L76.00,70.88C76.00,74.05 74.33,76.99 71.59,78.62L48.59,92.27C45.76,93.95 42.24,93.95 39.41,92.27L16.41,78.62C13.67,76.99 12.00,74.05 12.00,70.88Z"/><path class="tick" d="M75.28,32.00L61.05,32.00L77.35,9.62Q78.75,7.69 81.11,7.32Q83.46,6.95 85.38,8.35Q87.31,9.75 87.68,12.11Q88.05,14.46 86.65,16.38L75.28,32.00Z"/></symbol>'
ANDROID = 'M207.06,88.67A111.24,111.24,0,0,0,190,77.44l19.6-19.61a8,8,0,0,0-11.32-11.32L175.64,69.18a111,111,0,0,0-95.28,0L57.66,46.51A8,8,0,0,0,46.34,57.83L66,77.46A111.42,111.42,0,0,0,16,170.65V184a16,16,0,0,0,16,16H224a16,16,0,0,0,16-16V168A111.25,111.25,0,0,0,207.06,88.67ZM92,160a12,12,0,1,1,12-12A12,12,0,0,1,92,160Zm72,0a12,12,0,1,1,12-12A12,12,0,0,1,164,160Z'
IPHONE = 'M176,16H80A24,24,0,0,0,56,40V216a24,24,0,0,0,24,24h96a24,24,0,0,0,24-24V40A24,24,0,0,0,176,16ZM128,216a12,12,0,1,1,12-12A12,12,0,0,1,128,216Z'

# What the page asks about, in turn: price in rupees, days left, and whether it
# is something to keep or cancel, or a bill to pay.
QUESTIONS = [('Gym', 1499, 3, 'keep'), ('Rent', 18000, 1, 'pay'), ('Music', 119, 5, 'keep')]

# How each icon on the wall moves, like in the app. Phones show the first 30.
WALL = '''House help|ring, Electricity|flicker, Rent|land, Gym|lift, Car loan|drive, Films|ring, School fees|land, Broadband|flicker,
Health insurance|beat, Milk|drip, Petrol|land, Music|bob, Domain name|spin, Day care|beat, Mobile recharge|ring, Gas cylinder|land,
Water|drip, Dog|beat, Medicine|spin, Games|bob, Passport|turn, Haircut|ring, Flights|drive, Temple|beat, Mosque|land, Church|land,
Newspaper|turn, Pizza|spin, Cloud storage|bob, Tuition|land, Savings|lift, Laundry|bob, Dentist|beat, Metro card|drive, Coffee|drip,
Credit card bill|turn, Swimming pool|bob, Parking|turn, Gift|bob, Warranty|spin, Garbage|ring, Tailor|ring, EV charging|flicker,
Podcasts|ring, Photography|flicker, Flowers|spin, AC service|spin, Bike loan|drive'''


def shape(path, extra=''):
    return f'<svg viewBox="0 0 256 256" aria-hidden="true"{extra}><path d="{path}"/></svg>'


def icon(name, extra=''):
    return shape(things['paths'][ICON[name]], extra)


wall = '\n'.join(
    f'<li data-move="{move}">{icon(name)}<span>{html.escape(name)}</span></li>'
    for name, move in (x.strip().split('|') for x in WALL.replace('\n', '').split(','))
)
data = json.dumps(
    [dict(name=n, price=p, days=d, ask=a, path=things['paths'][ICON[n]]) for n, p, d, a in QUESTIONS],
    separators=(',', ':'),
)
note = lambda title, line: f'<div class="note"><i>{icon("Gym")}</i><p><b>{title}</b>{line}</p></div>'

(ROOT / 'site/index.html').write_text(f'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>TickPocket: never miss a renewal</title>
<meta name="description" content="TickPocket asks before every payment, while you can still say no. Subscriptions, rent, EMI and bills. Coming soon to Android and iPhone.">
<meta name="theme-color" content="#C5161D">
<meta name="color-scheme" content="light">
<link rel="canonical" href="https://tickpocket.com/">
<meta property="og:url" content="https://tickpocket.com/">
<meta property="og:type" content="website">
<meta property="og:title" content="TickPocket: never miss a renewal">
<meta property="og:description" content="It asks before every payment, while you can still say no.">
<meta property="og:image" content="https://tickpocket.com/img/link-preview-2.jpg">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="A dumbbell on red, and the words: 3 days until Gym takes ₹1,499">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="/favicon.ico" sizes="32x32">
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="preload" href="/fonts/instrument-sans-600.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/style.css">
</head>
<body>
<svg width="0" height="0" style="position:absolute" aria-hidden="true">{MARK}</svg>
<a class="skip" href="#main">Skip to the page</a>
<header class="top">
  <a class="brand" href="/" aria-label="TickPocket home"><svg id="pocket" aria-hidden="true"><use href="#mark"/></svg>TickPocket</a>
  <a class="web" href="https://app.tickpocket.com">Web app</a>
</header>

<main id="main">
<section class="ask" id="ask" data-view="ask" aria-label="Try it">
  <h1>TickPocket asks before every payment, while you can still say no.</h1>
  <div class="picture">
    <div id="icon">{icon('Gym')}</div>
    <svg id="done" viewBox="0 0 24 24" aria-hidden="true"><path pathLength="1" d="M4 13.2l5 5L20 6"/></svg>
  </div>
  <div class="answer" aria-live="polite">
    <div class="question">
      <p class="days"><span class="number"><span id="number">3</span><span class="flaps" aria-hidden="true"><i></i><i></i><i></i><i></i></span></span> <span class="lines" id="lines"><span>days until </span><span>Gym takes </span><span>₹1,499</span></span></p>
      <p class="small" id="why">₹17,988 a year. Still using it?</p>
      <div class="buttons"><button type="button" id="no">Cancel</button><button type="button" id="yes">Keep</button></div>
    </div>
    <div class="result" hidden>
      <h2><span id="saved">₹17,988</span> <span id="stays">a year stays in your pocket</span></h2>
      <p class="small" id="then">You send one message, and we remind you to check.</p>
      <button type="button" id="next">Next: Rent</button>
    </div>
  </div>
  <div id="sheet" aria-hidden="true"></div>
</section>

<section class="cancel">
  <div>
    <h2>Press Cancel and we write the message.</h2>
    <p>We can’t cancel it for you. So you get the words to send, and we keep asking until it’s really gone.</p>
  </div>
  <div class="thread">
    <p class="message">Hello, please cancel my gym subscription before <span id="date">the next payment</span> and don’t charge me again. Please reply to confirm. Thank you.</p>
    <h3>The next day</h3>
    {note('Did Gym confirm?', 'Not yet? We’ll ask again tomorrow.')}
    <h3>On the day</h3>
    {note('Gym shouldn’t charge you today', 'Check that nothing was taken.')}
  </div>
</section>

<section class="things">
  <h2>Rent. EMI. School fees. The gym.</h2>
  <p>240 everyday payments with their own icons, and over 4,500 company logos. It only asks and reminds. It never connects to your bank or makes payments.</p>
  <ul id="wall">
{wall}
  </ul>
</section>

<section class="last" id="soon">
  <h2>Coming to your pocket soon</h2>
  <div>
    <ul class="stores">
      <li>{shape(ANDROID)}<p><b>Android</b>Coming soon</p></li>
      <li>{shape(IPHONE)}<p><b>iPhone</b>Coming soon</p></li>
    </ul>
    <p>TickPocket is in the very early stages of development. It might go live in 12 to 16 weeks, around March or April 2027.</p>
  </div>
</section>
</main>

<footer class="foot">
  <p>A <a href="https://stacknothing.com">StackNothing</a> product</p>
  <nav aria-label="Get TickPocket, help and policies">
    <a href="https://app.tickpocket.com">Web app</a>
    <a href="https://github.com/nazrulislambhat/tickpocket/releases/latest/download/tickpocket.apk">Android test version</a>
    <a href="/privacy">Privacy</a>
    <a href="/terms">Terms</a>
    <a href="/delete-account">Delete account</a>
    <a href="/support">Support</a>
  </nav>
</footer>
<script type="application/json" id="questions">{data}</script>
<script type="module" src="/app.js"></script>
</body>
</html>
''')
