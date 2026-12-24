#!/usr/bin/env python3
"""Takes the website's pictures of the calendar. Needs Playwright and Pillow.
Run `npm run pictures` again before the last month below is reached."""
import json, pathlib, subprocess, sys, time, os
from playwright.sync_api import sync_playwright
from PIL import Image
HERE = pathlib.Path(__file__).parent; SITE = HERE.parent / 'site'; OUT = SITE / 'img/cal'; OUT.mkdir(parents=True, exist_ok=True)
MONTHS, AHEAD = 13, 5
only = sys.argv[1:]
subprocess.run(['npx', 'esbuild', 'studio.js', '--bundle', '--format=esm', f'--outfile={SITE}/studio.js', '--log-level=error'], cwd=HERE, check=True)
(SITE / 'studio.html').write_text('<!doctype html><link rel="stylesheet" href="/style.css"><style>html,body{margin:0;background:transparent!important}canvas{position:static!important;opacity:1!important;display:block}</style><canvas></canvas><script type="module" src="/studio.js"></script>')
srv = subprocess.Popen([sys.executable, '-m', 'http.server', '8133', '--directory', str(SITE)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
info = {}
try:
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path=os.environ.get('CHROME') or None, args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        g = b.new_page(viewport=dict(width=1100, height=900), device_scale_factor=2)
        g.on('pageerror', lambda e: print('ERR', e)); g.goto('http://localhost:8133/studio.html'); g.evaluate('window.ready')
        def take(call):
            r = g.evaluate(f'(async()=>{{const r=studio.{call};window.png=document.querySelector("canvas").toDataURL("image/png");return r}})()')
            import base64, io
            return r, Image.open(io.BytesIO(base64.b64decode(g.evaluate('png').split(',')[1]))).convert('RGBA')
        def save(im, name, w=None, q=84):
            if w and im.width > w: im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
            im.save(OUT / f'{name}.webp', quality=q, method=6); return im
        def both(im, name, w, q=84): i = save(im, name, w, q); save(im, name + '-s', 900, q); return i
        want = lambda k: not only or k in only
        # Hero: one per month, all cut to the same frame.
        if want('hero'):
            shots = [take(f'hero({n})') for n in range(MONTHS)]; box = shots[0][1].getbbox(); W, H = shots[0][1].size; days = {}
            for r, im in shots:
                key = f"{r['y']}-{r['m'] + 1:02d}"; i = both(im.crop(box), 'hero-' + key, 1700)
                days[key] = [[round((x * W - box[0]) / (box[2] - box[0]) * 100, 2), round((y * H - box[1]) / (box[3] - box[1]) * 100, 2)] for x, y in r['days']]
            info['hero'] = dict(w=i.width, h=i.height, coin=round(320 / (box[2] - box[0]) * 100, 2), days=days)
            for d in range(1, 32): save(take(f'oneCoin({d})')[1], f'day-{d}', 200, 90)
        for k in ('close', 'back', 'phones', 'tile'):
            if want(k): im = take(k + '()')[1]; i = both(im.crop(im.getbbox()), k, 1700); info[k] = dict(w=i.width, h=i.height)
        if want('flat'):
            rect, bs = take("flat(0,'base')"); box = bs.getbbox(); box = (box[0], max(0, box[1] - 90), box[2], box[3]); i = both(bs.crop(box), 'base', 1500); W, H = bs.size
            save(take("flat(0,'rings')")[1].crop(box), 'rings', 1500, 90)
            (x0, y0), (x1, y1) = rect; px = [round(x0 * W), round(y0 * H), round(x1 * W), round(y1 * H)]; bw, bh = box[2] - box[0], box[3] - box[1]
            info['flat'] = dict(w=i.width, h=i.height, page=[round(v, 3) for v in ((px[0] - box[0]) / bw * 100, (px[1] - box[1]) / bh * 100, (px[2] - px[0]) / bw * 100, (px[3] - px[1]) / bh * 100)])
            for n in range(MONTHS + AHEAD):
                r = g.evaluate(f"(()=>{{const d=new Date();return [new Date(d.getFullYear(),d.getMonth()+{n},1).getFullYear(),new Date(d.getFullYear(),d.getMonth()+{n},1).getMonth()+1]}})()")
                save(take(f"flat({n},'page')")[1].crop(px), f'page-{r[0]}-{r[1]:02d}', 960)
        b.close()
finally:
    srv.terminate(); (SITE / 'studio.js').unlink(); (SITE / 'studio.html').unlink()
f = HERE / 'pictures.json'; old = json.loads(f.read_text()) if f.exists() else {}; old.update(info); f.write_text(json.dumps(old, separators=(',', ':')))
print({k: {a: v for a, v in x.items() if a != 'days'} for k, x in info.items()})
