import { MONTHS, month, money, total } from "./data.js";
const $ = (s) => document.querySelector(s), root = document.documentElement;
const calm = matchMedia("(prefers-reduced-motion: reduce)");
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), lerp = (a, b, t) => a + (b - a) * t;
const ease = (t) => { t = clamp(t); return t * t * t * (t * (6 * t - 15) + 10); };

// --- Reminders: the sentence is the control --------------------------------------
const next = month(1), renews = new Date(next.y, next.m, 14, 9), says = new Intl.DateTimeFormat("en-GB", { weekday: "long", day: "numeric", month: "long" });
const clock = (d) => d.toLocaleTimeString("en-GB", { hour: "numeric", minute: "2-digit", hour12: true });
let hop = 0;
function tell() {
  const on = [...document.querySelectorAll(".early button[aria-pressed=true]")];
  $("#when").replaceChildren(...(on.length ? on : [null]).map((b) => {
    const li = document.createElement("li"); if (!b) { li.textContent = "No reminder. It would slip by."; return li; }
    const d = new Date(renews - b.dataset.h * 36e5); li.innerHTML = "<span></span><span></span>"; li.children[0].textContent = says.format(d); li.children[1].textContent = clock(d); return li;
  }));
}
document.querySelectorAll(".early button").forEach((b) => b.addEventListener("click", () => { b.setAttribute("aria-pressed", b.getAttribute("aria-pressed") !== "true"); tell(); hop = 1; wake(); }));
tell();

// --- Shots: one per section. far/sx/sy change on tall screens ----------------------
const base = { yaw: 0, tilt: .12, far: 16, x: 0, y: 2.1, sx: 0, sy: 0, cal: 0, phone: 14, night: 0, lift: 0, tiles: 1, month: 0 };
const WIDE = [
  { yaw: -.5, tilt: .15, far: 18.5, sx: .2, sy: .01 },
  { yaw: .42, tilt: .3, far: 18, sx: -.2, sy: .01, month: 1 },
  { yaw: -.3, tilt: .1, far: 16.8, sx: .21, y: 2.3, month: 1, lift: 1 },
  { yaw: 0, tilt: .1, far: 21, sy: .19, month: 1 },
  { yaw: -.12, tilt: .06, far: 18, sx: .2, y: 2.3, cal: -14, phone: 0, month: 6 },
  { yaw: .62, tilt: .05, far: 18, sx: -.2, y: 2.3, month: 6, night: 1 },
  { yaw: -.34, tilt: .12, far: 23, sy: .22, month: 6 },
].map((s) => ({ ...base, ...s }));
const TALL = [
  { far: 36, sy: .19, yaw: -.42 }, { far: 36, sy: .19, yaw: .36 }, { far: 34, sy: .25, yaw: -.26, y: 2.3 }, { far: 36, sy: .19 }, { far: 33, sy: .2, yaw: -.1 }, { far: 36, sy: .2, yaw: .5 }, { far: 37, sy: .22 },
].map((s, i) => ({ ...WIDE[i], sx: 0, ...s }));

const parts = [...document.querySelectorAll("[data-shot]")], YEAR = 3, TURNS = 5;
let edges = [], tall = false, W = 0, H = 0, stage = null, raf = 0, last = 0, ratio = 1, slow = 0;
const now = { t: 0, q: 0, px: 0, py: 0 }, want = { t: 0, q: 0, px: 0, py: 0 };

function measure() {
  W = innerWidth; H = $("#stage").clientHeight || innerHeight; tall = W / H < .95;
  edges = parts.map((p) => p.getBoundingClientRect().top + scrollY);
  ratio = Math.min(devicePixelRatio || 1, tall ? 2 : 1.75); stage?.size(W, H, ratio); aimAt(); wake();
}
function aimAt() {
  let t = 0; for (let i = 1; i < edges.length; i++) t += ease((scrollY - (edges[i] - H * .92)) / (H * .84));
  const a = edges[YEAR], b = (edges[YEAR + 1] ?? a + H) - H; want.q = clamp((scrollY - a) / Math.max(1, b - a)); want.t = t;
  fade();
  if (calm.matches) { want.t = Math.round(want.t); want.q = Math.round(want.q * TURNS) / TURNS; }
}
function state() {
  const set = tall ? TALL : WIDE, i = Math.min(set.length - 2, Math.floor(now.t)), f = now.t - i, a = set[i], b = set[i + 1], s = {};
  for (const k in a) s[k] = lerp(a[k], b[k], f);
  // Pages rest between turns, so each month can be read.
  const turns = now.q * TURNS, whole = Math.floor(turns), run = 1 + whole + ease((turns - whole - .3) / .7);
  if (now.t > YEAR - .02 && now.t < YEAR + 1.02) { s.month = Math.min(1 + TURNS, run); }
  s.yaw += now.px * .09; s.tilt = Math.max(.02, s.tilt + now.py * .05); return s;
}
function words(s) {
  const n = clamp(Math.round(s.month), 1, 1 + TURNS), at = clamp(s.month, 1, 1 + TURNS), k = Math.floor(at), sum = lerp(total(k), total(Math.min(k + 1, 1 + TURNS)), ease(at - k));
  $("#sum").textContent = money(sum); $("#cap").textContent = `due in ${MONTHS[month(n).m]}`;
  root.style.setProperty("--night", s.night.toFixed(3)); root.classList.toggle("dark", s.night > .5);
}
function frame(ts) {
  raf = 0; const dt = Math.min(.05, (ts - last) / 1000 || .016), fresh = ts - last < 100; last = ts; let live = false;
  for (const k in now) { const d = want[k] - now[k]; if (Math.abs(d) > .0004) { now[k] += calm.matches ? d : d * (1 - Math.exp(-dt * (k === "t" || k === "q" ? 9 : 5))); live = true; } else now[k] = want[k]; }
  if (hop > .002) { hop *= Math.exp(-dt * 5); live = true; } else hop = 0;
  const s = state(); if (root.classList.contains("flat")) { s.month = 3; s.night = 0; } words(s); // the still picture shows the fourth page
  if (stage) {
    stage.draw(s, calm.matches ? 0 : Math.sin(hop * 9) * hop);
    // Step the sharpness down on slower devices instead of dropping frames.
    if (fresh && live) { slow = slow * .92 + (dt > .026 ? .08 : 0); if (slow > .6 && ratio > 1) { ratio = Math.max(1, ratio - .35); slow = 0; stage.size(W, H, ratio); } }
  }
  if (live) wake();
}
// Words fade as their section arrives and leaves, so they never cross the calendar.
function fade() {
  parts.forEach((p, i) => { const top = edges[i] - scrollY, end = (edges[i + 1] ?? 1e9) - scrollY;
    const o = Math.min(i ? clamp(((tall ? .11 : .3) - top / H) / (tall ? .09 : .22)) : 1, clamp((end / H - .74) / .2)); p.firstElementChild.style.opacity = root.classList.contains("flat") ? "" : o.toFixed(3); });
}
function wake() { if (!raf) raf = requestAnimationFrame(frame); }

addEventListener("scroll", () => { aimAt(); wake(); }, { passive: true });
addEventListener("resize", measure); addEventListener("load", measure); document.fonts?.ready.then(measure);
if (matchMedia("(hover: hover) and (pointer: fine)").matches) addEventListener("pointermove", (e) => { if (calm.matches) return; want.px = e.clientX / W - .5; want.py = e.clientY / H - .5; wake(); }, { passive: true });
measure(); now.t = want.t; now.q = want.q;

(async () => {
  try {
    const { build } = await import("./scene.js");
    await Promise.all(["400", "500", "600"].map((w) => document.fonts.load(`${w} 40px "Instrument Sans"`)));
    stage = await build($("#stage"), W < 800); measure(); now.t = want.t; now.q = want.q;
    stage.draw(state()); root.classList.add("ready"); Object.defineProperty(stage, "dirty", { set() { wake(); } });
    $("#stage").addEventListener("webglcontextlost", () => { root.classList.replace("ready", "flat"); fade(); });
  } catch (e) { root.classList.add("flat"); fade(); wake(); console.warn("3D is off:", e.message); }
})();
