// The question at the top of the page works like the app: answer it, and the
// next payment arrives. Without this script the page still reads the same.
const $ = (id) => document.getElementById(id);
const items = JSON.parse($("questions").textContent);
const still = matchMedia("(prefers-reduced-motion: reduce)");
const ask = $("ask"), icon = $("icon"), number = $("number"), pocket = $("pocket"), sheet = $("sheet");
const question = ask.querySelector(".question"), result = ask.querySelector(".result"), flaps = ask.querySelector(".flaps").children;
const money = (n) => "₹" + Math.round(n).toLocaleString("en-IN");
const RED = "#C5161D", INK = "#17181C";
let at = 0, busy = false, turn = 0;

const move = (el, frames, options) => still.matches || !el.animate ? Promise.resolve() : el.animate(frames, options).finished.catch(() => {});

// Turns the number through a few others, like a railway station board. The four
// layers are: the next top, the old bottom, the old top falling, the next
// bottom landing.
async function flip(from, to) {
  const run = ++turn, n = Math.min(5, Math.abs(to - from));
  if (still.matches || !n) return void (number.textContent = to);
  const [nextTop, oldBottom, falling, landing] = flaps, box = number.parentElement;
  let now = from;
  box.classList.add("turning");
  for (let i = 1; i <= n; i++) {
    const next = Math.round(from + (to - from) * i / n), last = i === n;
    nextTop.textContent = landing.textContent = next;
    oldBottom.textContent = falling.textContent = now;
    landing.style.visibility = "hidden"; falling.style.visibility = "";
    await falling.animate([{ transform: "rotateX(0)", filter: "brightness(1)" }, { transform: "rotateX(-90deg)", filter: "brightness(.72)" }], { duration: last ? 190 : 85, easing: "ease-in" }).finished;
    if (run !== turn) return;
    falling.style.visibility = "hidden"; landing.style.visibility = "";
    await landing.animate([{ transform: "rotateX(90deg)", filter: "brightness(.72)" }, { transform: "rotateX(0)", filter: "brightness(1)" }], { duration: last ? 340 : 85, easing: last ? "cubic-bezier(.3,1.7,.5,1)" : "ease-out" }).finished;
    if (run !== turn) return;
    now = next;
  }
  box.classList.remove("turning");
}

const own = {
  lift: [[{ translate: "0 0" }, { translate: "0 -9%" }, { translate: "0 0" }, { translate: "0 -9%" }, { translate: "0 0" }], 760],
  ring: [[{ rotate: "0deg" }, { rotate: "-10deg" }, { rotate: "9deg" }, { rotate: "-7deg" }, { rotate: "4deg" }, { rotate: "0deg" }], 760],
  beat: [[{ scale: 1 }, { scale: 1.12 }, { scale: 1 }, { scale: 1.12 }, { scale: 1 }], 760],
  spin: [[{ rotate: "0deg" }, { rotate: "360deg" }], 700],
  turn: [[{ transform: "perspective(400px) rotateY(0)" }, { transform: "perspective(400px) rotateY(360deg)" }], 700],
  drip: [[{ scale: "1 1" }, { scale: ".92 1.1" }, { scale: "1.07 .93" }, { scale: "1 1" }], 700],
  bob: [[{ translate: "0 0", rotate: "0deg" }, { translate: "0 -8%", rotate: "-7deg" }, { translate: "0 0", rotate: "0deg" }, { translate: "0 -8%", rotate: "7deg" }, { translate: "0 0", rotate: "0deg" }], 760],
  flicker: [[{ opacity: 1 }, { opacity: .2 }, { opacity: 1 }, { opacity: .45 }, { opacity: 1 }], 420],
  drive: [[{ translate: "0 0" }, { translate: "-14% 0", rotate: "-3deg" }, { translate: "8% 0", rotate: "2deg" }, { translate: "0 0" }], 700],
  land: [[{ translate: "0 0", scale: "1 1" }, { translate: "0 -14%" }, { translate: "0 0", scale: "1.08 .9" }, { scale: "1 1" }], 620],
};
const ownMove = (el, name) => move(el, own[name][0], { duration: own[name][1], easing: "ease-in-out" });

// The icon drops in, the number turns, and the words come up behind it.
function arrive(from) {
  const it = items[at];
  move(icon, [{ transform: "translateY(-120vh)", easing: "cubic-bezier(.5,0,.9,.6)" }, { transform: "translateY(3%) scale(1.06,.92)", offset: .55 }, { transform: "translateY(-3%) scale(.98,1.03)", offset: .78 }, { transform: "none" }], { duration: 620 })
    .then(() => ownMove(icon, { Gym: "lift", Rent: "land", Music: "bob" }[it.name]));
  [...$("lines").children].forEach((line, i) => move(line, [{ translate: "0 60%", opacity: 0 }, { translate: "0 0", opacity: 1 }], { duration: 420, delay: 160 + i * 70, easing: "cubic-bezier(.2,.8,.2,1)", fill: "backwards" }));
  flip(from, it.days);
}

function show(from) {
  const it = items[at], pay = it.ask === "pay";
  icon.querySelector("path").setAttribute("d", it.path);
  const lines = $("lines").children;
  lines[0].textContent = (it.days === 1 ? "day" : "days") + " until ";
  lines[1].textContent = it.name + (pay ? " is due " : " takes ");
  lines[2].textContent = money(it.price);
  number.textContent = it.days;
  $("why").textContent = pay ? "Paid it already?" : money(it.price * 12) + " a year. Still using it?";
  $("no").textContent = pay ? "Later" : "Cancel";
  $("yes").textContent = pay ? "Paid" : "Keep";
  view("ask");
  arrive(from);
}

// The old colour is a sheet that lifts away from the new one.
function view(name) {
  const old = ask.dataset.view;
  if ((old === "ask") !== (name === "ask")) {
    sheet.style.background = old === "ask" ? RED : INK;
    move(sheet, [{ transform: "none" }, { transform: "translateY(-101%)" }], { duration: 520, easing: "cubic-bezier(.7,0,.2,1)" });
  }
  const typing = ask.contains(document.activeElement) && document.activeElement !== document.body;
  ask.dataset.view = name;
  question.hidden = name !== "ask"; result.hidden = name === "ask";
  if (typing) (name === "ask" ? $("yes") : $("next")).focus({ preventScroll: true });
}

function draw() {
  move($("done").querySelector("path"), [{ strokeDashoffset: 1 }, { strokeDashoffset: 0 }], { duration: 460, delay: 180, easing: "cubic-bezier(.6,0,.2,1)", fill: "backwards" });
}

function cancelled() {
  const it = items[at], total = it.price * 12, saved = $("saved");
  saved.textContent = money(total); $("stays").textContent = "a year stays in your pocket";
  $("then").textContent = "You send one message, and we remind you to check.";
  $("next").textContent = at < items.length - 1 ? "Next: " + items[at + 1].name : "Done";
  view("gone"); draw();
  if (still.matches) return;
  const t0 = performance.now() + 260;
  (function count(now) {
    if (ask.dataset.view !== "gone") return;
    const k = Math.min(1, Math.max(0, (now - t0) / 800));
    saved.textContent = money(total * (1 - (1 - k) ** 3));
    if (k < 1) requestAnimationFrame(count);
  })(performance.now());
}

function next() {
  const from = items[at].days;
  if (at < items.length - 1) { at++; return show(from); }
  $("saved").textContent = "That’s all it takes."; $("stays").textContent = "";
  $("then").textContent = "One question before each payment. Then nothing, until the next one.";
  $("next").textContent = "Start again";
  view("end"); draw();
}

async function answer(yes) {
  if (busy) return;
  busy = true;
  const cancel = !yes && items[at].ask === "keep";
  if (cancel) {
    await move(icon, [{ transform: "none" }, { transform: "rotate(13deg)", offset: .3, easing: "cubic-bezier(.6,0,1,.6)" }, { transform: "translateY(130vh) rotate(70deg)" }], { duration: 620 });
  } else if (yes) {
    const a = icon.getBoundingClientRect(), b = pocket.getBoundingClientRect();
    const x = b.left + b.width / 2 - a.left - a.width / 2, y = b.top + b.height / 2 - a.top - a.height / 2;
    await move(icon, [{ transform: "none" }, { transform: "translateY(4%) scale(1.05,.94)", offset: .25, easing: "cubic-bezier(.5,0,.8,.5)" }, { transform: `translate(${x}px,${y}px) scale(.05)` }], { duration: 520 });
    move(pocket, [{ transform: "none" }, { transform: "translateY(4px) scale(1.25,1.15)" }, { transform: "scale(.96)" }, { transform: "none" }], { duration: 340 });
  }
  busy = false;
  cancel ? cancelled() : next();
}

$("yes").onclick = () => answer(true);
$("no").onclick = () => answer(false);
$("next").onclick = () => {
  if (ask.dataset.view === "end") { at = 0; show(7); } else next();
};

// A real date in the message: three days from now.
const day = new Date(); day.setDate(day.getDate() + items[0].days);
$("date").textContent = day.toLocaleDateString("en-GB", { day: "numeric", month: "long" });

// The wall: icons land once when they come into view, and each makes its own
// small move when pointed at or tapped.
const wall = $("wall");
wall.addEventListener("pointerover", (e) => {
  const li = e.target.closest("li");
  if (!li || li.contains(e.relatedTarget)) return;
  const svg = li.firstElementChild;
  if (!svg.getAnimations().length) ownMove(svg, li.dataset.move);
});
if (!still.matches && "IntersectionObserver" in window) {
  const seen = new IntersectionObserver(([e]) => {
    if (!e.isIntersecting) return;
    seen.disconnect();
    [...wall.children].forEach((li, i) => move(li, [{ scale: 0 }, { scale: 1 }], { duration: 380, delay: (i % 12) * 35 + Math.floor(i / 12) * 60, easing: "cubic-bezier(.3,1.5,.5,1)", fill: "backwards" }));
  }, { threshold: .15 });
  seen.observe(wall);
}

if (document.visibilityState === "visible") arrive(items[0].days + 1);
