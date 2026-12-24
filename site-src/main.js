import { MONTHS, money } from "./data.js";
import { ITEMS } from "./data.js";
import pictures from "./pictures.json";
const $ = (s) => document.querySelector(s), today = new Date(), calm = matchMedia("(prefers-reduced-motion: reduce)");
const month = (n) => { const d = new Date(today.getFullYear(), today.getMonth() + n, 1); return { m: d.getMonth(), key: `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}` }; };

// --- First screen: this month's calendar, with today's coin on it ---------------------------
{ const { key } = month(0), days = pictures.hero.days[key];
  if (days) {
    const img = $("#now"); if (!img.src.includes(`hero-${key}`)) { img.srcset = `/img/cal/hero-${key}-s.webp 900w, /img/cal/hero-${key}.webp 1700w`; img.src = `/img/cal/hero-${key}.webp`; }
    const d = today.getDate(), busy = ITEMS.some((i) => i.day === d && (i.month === undefined || i.month === today.getMonth()));
    if (!busy) { const c = $("#today"), [x, y] = days[d - 1]; c.src = `/img/cal/day-${d}.webp`; c.style.cssText = `left:${x}%;top:${y}%;width:${pictures.hero.coin}%`; c.hidden = false; }
  } }

// --- Reminders: the sentence is the control -------------------------------------------------
{ const renews = new Date(today.getFullYear(), 0, 14, 9); if (renews - 14 * 864e5 < today) renews.setFullYear(renews.getFullYear() + 1);
  const long = new Intl.DateTimeFormat("en-GB", { weekday: "long", day: "numeric", month: "long" }), clock = (d) => d.toLocaleTimeString("en-GB", { hour: "numeric", minute: "2-digit", hour12: true });
  const tell = () => {
    const on = [...document.querySelectorAll(".early button[aria-pressed=true]")];
    $("#when").replaceChildren(...(on.length ? on : [null]).map((b) => {
      const li = document.createElement("li"); if (!b) { li.textContent = "No reminder. It would slip by."; return li; }
      const d = new Date(renews - b.dataset.h * 36e5); for (const t of [long.format(d), clock(d)]) li.append(Object.assign(document.createElement("span"), { textContent: t })); return li;
    }));
  };
  const hop = () => calm.matches || $("#tile").animate([{ transform: "none" }, { transform: "translateY(-22px) rotate(-3deg)", offset: .35, easing: "cubic-bezier(.4,0,.6,1)" }, { transform: "none" }], { duration: 520, easing: "cubic-bezier(.2,.7,.3,1)" });
  document.querySelectorAll(".early button").forEach((b) => b.addEventListener("click", () => { b.setAttribute("aria-pressed", b.getAttribute("aria-pressed") !== "true"); tell(); hop(); }));
  tell(); }

// --- The page flip ---------------------------------------------------------------------------
// A page is a chain of strips, each hinged to the one above. Only their angles are animated, so
// the browser can run the whole turn on its own thread and nothing is painted while it moves.
{ const box = $("#flip"), LAST = 5, STRIPS = 14, TIME = 1050, under = $("#under"), [x, y, w, h] = pictures.flat.page;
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
  const near = new IntersectionObserver(([e]) => { if (e.isIntersecting) { near.disconnect(); ready(1); } }, { rootMargin: "100% 0px" }); near.observe(box); }
