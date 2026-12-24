import { ITEMS, MONTHS, money } from "./data.js";
import pictures from "./pictures.json";
const $ = (s) => document.querySelector(s), root = document.documentElement, today = new Date(), calm = matchMedia("(prefers-reduced-motion: reduce)");
const month = (n) => { const d = new Date(today.getFullYear(), today.getMonth() + n, 1); return { m: d.getMonth(), key: `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}` }; };

// --- First screen: this month's calendar, with today's coin on it ---------------------------
{ const { key } = month(0), days = pictures.hero.days[key];
  if (days) {
    const img = $("#now"); if (!img.src.includes(`hero-${key}`)) { img.srcset = `/img/cal/hero-${key}-s.webp 900w, /img/cal/hero-${key}.webp 1700w`; img.src = `/img/cal/hero-${key}.webp`; }
    const d = today.getDate(), busy = ITEMS.some((i) => i.day === d && (i.month === undefined || i.month === today.getMonth()));
    if (!busy) { const c = $("#today"), [x, y] = days[d - 1]; c.src = `/img/cal/day-${d}.webp`; c.style.cssText = `left:${x}%;top:${y}%;width:${pictures.hero.coin}%`; c.hidden = false; }
  } }

// --- Reminders: the sentence is the control -------------------------------------------------
let hop = () => { };
function reminders() {
  const renews = new Date(today.getFullYear(), 0, 14, 9); if (renews - 14 * 864e5 < today) renews.setFullYear(renews.getFullYear() + 1);
  if (root.classList.contains("live")) renews.setFullYear(today.getFullYear(), today.getMonth() + 1, 14);
  const long = new Intl.DateTimeFormat("en-GB", { weekday: "long", day: "numeric", month: "long" }), clock = (d) => d.toLocaleTimeString("en-GB", { hour: "numeric", minute: "2-digit", hour12: true });
  const tell = () => {
    const on = [...document.querySelectorAll(".early button[aria-pressed=true]")];
    $("#when").replaceChildren(...(on.length ? on : [null]).map((b) => {
      const li = document.createElement("li"); if (!b) { li.textContent = "No reminder. It would slip by."; return li; }
      const d = new Date(renews - b.dataset.h * 36e5); for (const t of [long.format(d), clock(d)]) li.append(Object.assign(document.createElement("span"), { textContent: t })); return li;
    }));
  };
  document.querySelectorAll(".early button").forEach((b) => b.addEventListener("click", () => { b.setAttribute("aria-pressed", b.getAttribute("aria-pressed") !== "true"); tell(); hop(); }));
  tell();
}

// --- Without 3D: the page flip ---------------------------------------------------------------------------
// A page is a chain of strips, each hinged to the one above. Only their angles are animated, so
// the browser can run the whole turn on its own thread and nothing is painted while it moves.
function still() {
  hop = () => calm.matches || $("#tile").animate([{ transform: "none" }, { transform: "translateY(-22px) rotate(-3deg)", offset: .35, easing: "cubic-bezier(.4,0,.6,1)" }, { transform: "none" }], { duration: 520, easing: "cubic-bezier(.2,.7,.3,1)" });
  const box = $("#flip"), LAST = 5, STRIPS = 14, TIME = 1050, under = $("#under"), [x, y, w, h] = pictures.flat.page;
  const spot = `left:${x}%;top:${y}%;width:${w}%;height:${h}%`, src = (n) => `/img/cal/page-${month(n).key}.webp`;
  const total = (n) => ITEMS.filter((i) => i.month === undefined || i.month === month(n).m).reduce((a, i) => a + i.price, 0);
  under.style.cssText = spot;
  const sheet = document.createElement("div"); sheet.className = "sheet"; sheet.style.cssText = spot; sheet.hidden = true;
  const strips = []; let into = sheet;
  for (let i = 0; i < STRIPS; i++) {
    const s = document.createElement("div"); s.className = "strip"; s.style.cssText = i ? "top:100%;height:100%" : `top:0;height:${100 / STRIPS}%`;
    const f = document.createElement("i"), b = document.createElement("b"); f.append(document.createElement("u")); b.append(document.createElement("u"));
    if (i === STRIPS - 1) b.className = "end"; s.append(f, b); into.append(s); into = s; strips.push([s, f, b]);
  }
  under.after(sheet);
  const smooth = (t) => { t = Math.min(1, Math.max(0, t)); return t * t * (3 - 2 * t); }, END = 292, LAG = .34, STEPS = 40;
  // The foot of the page leads and the top follows, which is what bends the paper.
  const angle = (t, v) => END * smooth(t * (1 + LAG) - LAG * (1 - v));
  const turnOf = strips.map((_, i) => Array.from({ length: STEPS + 1 }, (_, k) => { const t = k / STEPS, a = angle(t, i / (STRIPS - 1)) - (i ? angle(t, (i - 1) / (STRIPS - 1)) : 0); return { transform: `rotateX(${a.toFixed(3)}deg)` }; }));
  // Paper turned away from the light gets a little darker.
  const shadeOf = strips.map((_, i) => Array.from({ length: STEPS + 1 }, (_, k) => ({ opacity: (.15 * Math.abs(Math.sin(angle(k / STEPS, i / (STRIPS - 1)) * Math.PI / 180)) ** 1.5).toFixed(3) })));
  let at = 0, busy = false, touched = false;
  const words = () => { $("#sum").textContent = money(total(at)); $("#cap").textContent = `due in ${MONTHS[month(at).m]}`; $("#prev").disabled = at === 0; $("#next").disabled = at === LAST; };
  const ready = (n) => { const i = new Image(); i.src = src(n); return i.decode().catch(() => { }); };
  async function go(step) {
    const to = at + step; if (busy || to < 0 || to > LAST) return; busy = true;
    const top = step > 0 ? at : to; await Promise.all([ready(at), ready(to)]);
    if (calm.matches) { under.src = src(to); at = to; words(); busy = false; return; }
    sheet.style.visibility = "hidden"; sheet.hidden = false;
    const { clientWidth: pw, clientHeight: ph } = sheet; strips.forEach(([, f], i) => { f.style.background = `url(${src(top)}) 0 ${-i * ph / STRIPS}px / ${pw}px ${ph}px no-repeat`; });
    await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
    const how = { duration: TIME, direction: step > 0 ? "normal" : "reverse", fill: "both", easing: "linear" };
    const runs = strips.flatMap(([s, f, b], i) => [s.animate(turnOf[i], how), f.firstChild.animate(shadeOf[i], how), b.firstChild.animate(shadeOf[i], how)]);
    if (step > 0) under.src = src(to); sheet.style.visibility = "";
    at = to; setTimeout(words, TIME * .4); await Promise.all(runs.map((r) => r.finished));
    if (step < 0) { under.src = src(to); await under.decode().catch(() => { }); }
    sheet.hidden = true; runs.forEach((r) => r.cancel()); busy = false; words(); ready(Math.min(LAST, at + 1));
  }
  under.src = src(0); words();
  $("#next").addEventListener("click", () => { touched = true; go(1); }); $("#prev").addEventListener("click", () => { touched = true; go(-1); });
  // It turns once by itself, the first time it is properly in view.
  const seen = new IntersectionObserver(([e]) => { if (!e.isIntersecting) return; seen.disconnect(); setTimeout(() => { if (!touched && !calm.matches) go(1); }, 500); }, { threshold: .7 }); seen.observe(box);
  const near = new IntersectionObserver(([e]) => { if (e.isIntersecting) { near.disconnect(); ready(1); } }, { rootMargin: "100% 0px" }); near.observe(box);
}

// --- With 3D: one calendar that follows the scroll, spins when dragged and answers a tap ----------
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), lerp = (a, b, t) => a + (b - a) * t;
const ease = (t) => { t = clamp(t); return t * t * t * (t * (6 * t - 15) + 10); };
async function live() {
  const canvas = $("#stage"), tag = $("#tag"), YEAR = 3, TURNS = 5, force = /[?&]3d/.test(location.search);
  const base = { yaw: 0, tilt: .12, far: 16, x: 0, y: 2.1, sx: 0, sy: 0, cal: 0, phone: 14, night: 0, lift: 0, tiles: 1, month: 0 };
  // One camera position per section. Tall screens keep the object below the words.
  const WIDE = [
    { yaw: -.5, tilt: .15, far: 17.5, sx: .2, sy: .01 },
    { yaw: .42, tilt: .3, far: 17, sx: -.2, sy: .01, month: 1 },
    { yaw: -.3, tilt: .1, far: 16, sx: .21, y: 2.3, month: 1, lift: 1 },
    { yaw: 0, tilt: .1, far: 20.5, sy: .19, month: 1 },
    { yaw: -.12, tilt: .06, far: 18, sx: .2, y: 2.3, cal: -14, phone: 0, month: 1 + TURNS },
    { yaw: .62, tilt: .05, far: 18, sx: -.2, y: 2.3, month: 1 + TURNS, night: 1 },
    { yaw: -.34, tilt: .12, far: 23, sy: .22, month: 1 + TURNS },
  ].map((s) => ({ ...base, ...s }));
  const TALL = [{ far: 34, sy: .19, yaw: -.42 }, { far: 34, sy: .19, yaw: .36 }, { far: 33, sy: .24, yaw: -.26, y: 2.3 }, { far: 35, sy: .18 }, { far: 32, sy: .2, yaw: -.1 }, { far: 35, sy: .2, yaw: .5 }, { far: 36, sy: .22 }].map((s, i) => ({ ...WIDE[i], sx: 0, ...s }));
  const total = (n) => ITEMS.filter((i) => i.month === undefined || i.month === month(n).m).reduce((a, i) => a + i.price, 0);
  const parts = [...document.querySelectorAll("main > section")];
  let edges = [], tall = false, W = 0, H = 0, stage = null, raf = 0, last = 0, ratio = 1, slow = 0;

  // Springs without overshoot: a mouse wheel moves in jumps, these turn the jumps into one glide.
  const spring = (stiff) => ({ x: 0, v: 0, to: 0, stiff, step(dt) { const w = this.stiff, d = this.x - this.to, k = (this.v + w * d) * dt, e = Math.exp(-w * dt); this.v = (this.v - w * k) * e; this.x = this.to + (d + k) * e; const still = Math.abs(this.x - this.to) < 2e-4 && Math.abs(this.v) < 2e-3; if (still) { this.x = this.to; this.v = 0; } return !still; } });
  const t = spring(13), q = spring(13), px = spring(7), py = spring(7), spin = spring(7), nod = spring(7), kick = spring(16); const all = [t, q, px, py, spin, nod, kick];
  const jump = ITEMS.map(() => 0);

  function measure() {
    W = innerWidth; H = canvas.clientHeight || innerHeight; tall = W / H < .95; edges = parts.map((p) => p.getBoundingClientRect().top + scrollY);
    ratio = Math.min(devicePixelRatio || 1, tall ? 2 : 1.5, Math.sqrt(3.2e6 / (W * H))); stage?.size(W, H, ratio); aim(); wake();
  }
  function aim() {
    let a = 0; for (let i = 1; i < edges.length; i++) a += ease((scrollY - (edges[i] - H * .95)) / (H * .9));
    const y0 = edges[YEAR], y1 = edges[YEAR + 1] - H; q.to = clamp((scrollY - y0) / Math.max(1, y1 - y0)); t.to = a;
    parts.forEach((p, i) => { const y = edges[i] - scrollY, end = (edges[i + 1] ?? 1e9) - scrollY; p.firstElementChild.style.opacity = Math.min(i ? clamp(((tall ? .11 : .3) - y / H) / (tall ? .09 : .22)) : 1, clamp((end / H - .74) / .2)).toFixed(3); });
  }
  function state() {
    const set = tall ? TALL : WIDE, i = Math.min(set.length - 2, Math.max(0, Math.floor(t.x))), f = t.x - i, a = set[i], b = set[i + 1], s = {}; for (const k in a) s[k] = lerp(a[k], b[k], f);
    // Pages rest between turns, so each month can be read.
    if (t.x > YEAR - .02 && t.x < YEAR + 1.02) { const n = q.x * TURNS, k = Math.floor(n); s.month = Math.min(1 + TURNS, 1 + k + ease((n - k - .2) / .8)); }
    s.yaw += px.x * .1 + spin.x; s.tilt = clamp(s.tilt + py.x * .05 + nod.x, .02, .9); return s;
  }
  let said = "";
  function words(s) {
    const n = clamp(s.month, 1, 1 + TURNS), k = Math.floor(n), sum = money(lerp(total(k), total(Math.min(k + 1, 1 + TURNS)), ease(n - k))), near = Math.round(n);
    if (said !== sum + near) { said = sum + near; $("#sum").textContent = sum; $("#cap").textContent = `due in ${MONTHS[month(near).m]}`; $("#prev").disabled = near === 1; $("#next").disabled = near === 1 + TURNS; }
    const d = s.night.toFixed(3); if (words.d !== d) { words.d = d; $(".ground").firstElementChild.style.opacity = d; root.classList.toggle("dark", s.night > .5); }
  }
  let tagged = -1, tagUntil = 0;
  function frame(ts) {
    raf = 0; const gap = ts - last, dt = Math.min(.034, gap / 1000 || .016); last = ts; let go = false;
    for (const s of all) go = s.step(dt) || go;
    for (let k = 0; k < jump.length; k++) if (jump[k]) { jump[k] = Math.max(0, jump[k] - dt / .55); stage?.hop(k, Math.sin(Math.PI * jump[k])); go = true; }
    const s = state(); words(s);
    if (stage) {
      stage.draw(s, kick.x);
      if (tagged >= 0) { const p = ts < tagUntil && stage.where(tagged); if (p) { tag.style.transform = `translate(${clamp(p[0] * W, tag.offsetWidth / 2 + 12, W - tag.offsetWidth / 2 - 12).toFixed(1)}px,${(p[1] * H).toFixed(1)}px) translate(-50%,-100%)`; go = true; } else { tag.classList.remove("on"); tagged = -1; } }
      // If a device still can't keep up, lower the sharpness rather than the frame rate.
      if (go && gap < 120) { slow = slow * .95 + (gap > 24 ? .05 : 0); if (slow > .5 && ratio > .7) { ratio = Math.max(.7, ratio * .75); slow = 0; stage.size(W, H, ratio); } }
    }
    if (go) wake();
  }
  const wake = () => { if (!raf) raf = requestAnimationFrame(frame); };

  // Drag to spin, tap a tile to hear about it.
  let hold = null; const free = (e) => !e.target.closest?.("a,button");
  addEventListener("pointerdown", (e) => { if (!stage || !free(e) || e.button) return; const hit = stage.pick(e.clientX / W, e.clientY / H); if (!hit) return; hold = { x: e.clientX, y: e.clientY, from: spin.to, tip: nod.to, hit, moved: false }; if (e.pointerType === "mouse") e.preventDefault(); });
  addEventListener("pointermove", (e) => {
    if (hold) { const dx = e.clientX - hold.x, dy = e.clientY - hold.y; if (Math.hypot(dx, dy) > 6) hold.moved = true; if (hold.moved) { spin.stiff = nod.stiff = 26; spin.to = clamp(hold.from - dx / Math.min(W, 900) * 3.4, -3.3, 3.3); nod.to = clamp(hold.tip + dy / H * 1.2, -.2, .7); root.classList.add("grabbing"); wake(); } return; }
    if (e.pointerType !== "mouse") return; px.to = e.clientX / W - .5; py.to = e.clientY / H - .5; wake();
    if (stage) root.classList.toggle("can-grab", free(e) && !!stage.pick(e.clientX / W, e.clientY / H));
  }, { passive: true });
  const drop = (e) => {
    if (!hold) return; const { hit, moved } = hold; hold = null; root.classList.remove("grabbing"); spin.stiff = nod.stiff = 5; spin.to = nod.to = 0;
    if (!moved && e.type === "pointerup" && hit.tile !== undefined) { const i = ITEMS[hit.tile], nth = i.day + (i.day % 10 === 1 && i.day !== 11 ? "st" : i.day % 10 === 2 && i.day !== 12 ? "nd" : i.day % 10 === 3 && i.day !== 13 ? "rd" : "th"); jump[hit.tile] = 1; tagged = hit.tile; tagUntil = performance.now() + 2600; tag.textContent = `${i.name}, ${money(i.price)} on the ${nth}`; tag.classList.add("on"); }
    wake();
  };
  addEventListener("pointerup", drop); addEventListener("pointercancel", drop);
  hop = () => { kick.v += 9; wake(); };
  const turn = (d) => { const now = clamp(Math.round(q.to * TURNS) + d, 0, TURNS), y0 = edges[YEAR], y1 = edges[YEAR + 1] - H; scrollTo({ top: y0 + (y1 - y0) * Math.min(.999, now / TURNS) + (now ? 0 : 1), behavior: "smooth" }); };
  $("#next").addEventListener("click", () => turn(1)); $("#prev").addEventListener("click", () => turn(-1));
  addEventListener("scroll", () => { aim(); wake(); }, { passive: true }); addEventListener("resize", () => { if (innerWidth !== W || Math.abs(canvas.clientHeight - H) > 1) measure(); });
  measure(); document.fonts.ready.then(measure);

  const { build } = await import("./scene.js"); await Promise.all(["500", "600"].map((w) => document.fonts.load(`${w} 40px "Instrument Sans"`)));
  const st = await build(canvas, tall, true), first = { ...base, ...(tall ? TALL : WIDE)[0] };
  const give = (ms) => { root.dataset.ms = ms.toFixed(1); st.gl.dispose(); throw new Error(`3D takes ${ms.toFixed(0)} ms a frame here`); };
  // A quick look before the real preparation, so a device with no graphics chip gets the still version soon.
  st.size(W, H, ratio); const quick = st.time(first, 3); if (quick > 100 && !force) give(quick);
  await st.warm(1 + TURNS);
  // Try it on this device first: trim the sharpness if it is slow, and use the still version if it is hopeless.
  st.size(64, 64, 1); for (const s of WIDE) { st.draw({ ...s, month: s.month + .5 }); st.draw(s); await new Promise((r) => setTimeout(r)); }
  st.size(W, H, ratio); let ms = st.time(first); for (let i = 0; i < 3 && ms > 9; i++) { if (i) { ratio = Math.max(.75, ratio * .8); st.size(W, H, ratio); } await new Promise((r) => setTimeout(r, 30)); ms = Math.min(ms, st.time(base)); }
  root.dataset.ms = ms.toFixed(1); if (ms > 40 && !force) give(ms);
  stage = st; const cap = ratio; measure(); if (cap < ratio) { ratio = cap; stage.size(W, H, ratio); }
  for (const s of [t, q]) { s.x = s.to; s.v = 0; } stage.draw(state(), 0); root.classList.add("ready");
  Object.defineProperty(stage, "dirty", { set() { wake(); } });
  canvas.addEventListener("webglcontextlost", () => location.reload());
}

if (root.classList.contains("live")) {
  ITEMS.find((i) => i.name === "Domain name").month = month(1).m; reminders();
  live().catch((e) => { console.info("Still version:", e.message); const i = [...document.querySelectorAll("main > section")].findLast((s) => s.getBoundingClientRect().top < innerHeight / 2); document.querySelectorAll("main > section > :first-child").forEach((w) => { w.style.opacity = ""; }); root.classList.remove("live", "dark"); ITEMS.find((x) => x.name === "Domain name").month = 0; if (scrollY > 40) i?.scrollIntoView({ behavior: "instant" }); $("#next").replaceWith($("#next").cloneNode(true)); $("#prev").replaceWith($("#prev").cloneNode(true)); still(); });
} else { reminders(); still(); }
