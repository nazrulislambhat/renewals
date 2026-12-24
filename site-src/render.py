#!/usr/bin/env python3
"""Takes the website's still pictures. Needs Playwright and Pillow.
Run `npm run pictures` again before the last month below is reached."""
import base64, io, json, os, pathlib, subprocess, sys, time
from playwright.sync_api import sync_playwright
from PIL import Image
HERE = pathlib.Path(__file__).parent; SITE = HERE.parent / 'site'; OUT = SITE / 'img/cal'; OUT.mkdir(parents=True, exist_ok=True)
MONTHS, AHEAD = 13, 5
subprocess.run(['npx', 'esbuild', 'studio.js', '--bundle', '--format=esm', f'--outfile={SITE}/studio.js', '--log-level=error'], cwd=HERE, check=True)
(SITE / 'studio.html').write_text('<!doctype html><link rel="stylesheet" href="/style.css"><canvas></canvas><script type="module" src="/studio.js"></script>')
srv = subprocess.Popen([sys.executable, '-m', 'http.server', '8133', '--directory', str(SITE)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
try:
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path=os.environ.get('CHROME') or None, args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        g = b.new_page(); g.on('pageerror', lambda e: print('ERR', e)); g.goto('http://localhost:8133/studio.html'); g.evaluate('window.ready')
        def take(call):
            r, u = g.evaluate(f'(()=>{{const r=studio.{call};return [r,document.querySelector("canvas").toDataURL("image/png")]}})()')
            return r, Image.open(io.BytesIO(base64.b64decode(u.split(',')[1]))).convert('RGBA')
        def save(im, name, w=None, q=84):
            if w and im.width > w: im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
            im.save(OUT / f'{name}.webp', quality=q, method=6); return im
        hero = []
        for tall in (0, 1):
            for n in range(MONTHS):
                key, im = take(f'room(0,{tall},{n})'); im = im.convert('RGB'); save(im, f'hero-{"tall" if tall else "wide"}-{key}', q=80)
                if not tall: hero.append(key); save(im, f'hero-wide-{key}-s', 1620, 78)
            im = take(f'room(1,{tall})')[1].convert('RGB'); save(im, f'day-{"tall" if tall else "wide"}', q=80)
        take('link()')[1].convert('RGB').resize((1200, 630), Image.LANCZOS).save(SITE / 'img/link-preview.jpg', quality=88)
        rect, bs = take("flat(0,'base')"); box = bs.getbbox(); box = (box[0], max(0, box[1] - 90), box[2], box[3]); i = save(bs.crop(box), 'base', 1500); W, H = bs.size
        save(take("flat(0,'rings')")[1].crop(box), 'rings', 1500, 90)
        (x0, y0), (x1, y1) = rect; px = [round(x0 * W), round(y0 * H), round(x1 * W), round(y1 * H)]; bw, bh = box[2] - box[0], box[3] - box[1]
        flat = dict(w=i.width, h=i.height, page=[round(v, 3) for v in ((px[0] - box[0]) / bw * 100, (px[1] - box[1]) / bh * 100, (px[2] - px[0]) / bw * 100, (px[3] - px[1]) / bh * 100)])
        for n in range(MONTHS + AHEAD):
            key = g.evaluate(f'(()=>{{const d=new Date(),m=new Date(d.getFullYear(),d.getMonth()+{n},1);return `${{m.getFullYear()}}-${{String(m.getMonth()+1).padStart(2,"0")}}`}})()')
            save(take(f"flat({n},'page')")[1].crop(px), f'page-{key}', 960)
        b.close()
finally:
    srv.terminate(); (SITE / 'studio.js').unlink(); (SITE / 'studio.html').unlink()
(HERE / 'pictures.json').write_text(json.dumps(dict(hero=hero, flat=flat), separators=(',', ':')))
print(flat, hero[0], hero[-1])
