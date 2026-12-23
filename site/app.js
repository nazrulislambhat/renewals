(() => {
  "use strict";
  const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
  const DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
  const $ = (id) => document.getElementById(id);
  const calm = matchMedia("(prefers-reduced-motion: reduce)");
  const money = (n) => "₹" + n.toLocaleString("en-IN");

  // Sample items: name, price, day, colour, icon and, for yearly ones, the month.
  const ITEMS = [
    ["House rent", 18000, 2, "#2F5D50", "M4 11 12 4l8 7v8a1 1 0 0 1-1 1h-4v-6H9v6H5a1 1 0 0 1-1-1z"],
    ["Broadband", 999, 6, "#0F766E", "M3 9.500a13 13 0 0 1 18 0M6.500 13a8 8 0 0 1 11 0M10 16.500a3 3 0 0 1 4 0M12 19.800h.01"],
    ["Gym", 1500, 18, "#D9480F", "M7 7v10M4 9.500v5M17 7v10M20 9.500v5M7 12h10"],
    ["Electricity", 1640, 21, "#B45309", "M13 3 5.500 13.500H12L11 21l7.500-10.500H12z"],
    ["Music", 119, 24, "#BE185D", "M9 18V6l10-2v12M9 18a2.500 2.500 0 1 1-5 0 2.500 2.500 0 0 1 5 0zM19 16a2.500 2.500 0 1 1-5 0 2.500 2.500 0 0 1 5 0z"],
    ["Phone plan", 349, 28, "#6D28D9", "M8 3h8a1.500 1.500 0 0 1 1.500 1.500v15A1.500 1.500 0 0 1 16 21H8a1.500 1.500 0 0 1-1.500-1.500v-15A1.500 1.500 0 0 1 8 3zM11 18h2"],
    ["Cloud storage", 130, 30, "#475569", "M7 18.500a4 4 0 0 1-.500-8A6 6 0 0 1 18 10a4.200 4.200 0 0 1-.500 8.500z"],
    ["Domain name", 1099, 14, "#1F2937", "M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16zM4 12h16M12 4c3 3 3 13 0 16M12 4c-3 3-3 13 0 16", 2],
    ["Car insurance", 14200, 9, "#9F1239", "M12 3.500 19 6v5.500c0 4.500-3 7.500-7 9-4-1.500-7-4.500-7-9V6zM9 12l2.200 2.200L15.200 10", 5],
  ].map(([name, price, day, colour, icon, month]) => ({ name, price, day, colour, month, icon: new Path2D(icon) }));

  const now = new Date();
  const today = { y: now.getFullYear(), m: now.getMonth(), d: now.getDate() };
  const length = (y, m) => new Date(y, m + 1, 0).getDate();
  const add = (v, n) => { const d = new Date(v.y, v.m + n, 1); return { y: d.getFullYear(), m: d.getMonth() }; };
  const order = (v) => v.y * 12 + v.m;
  const due = (v) => ITEMS
    .filter((i) => i.month === undefined || i.month === v.m)
    .map((i) => ({ ...i, on: Math.min(i.day, length(v.y, v.m)) }))
    .sort((a, b) => a.on - b.on);
  const isNow = (v) => order(v) === order(today);
  const left = (v) => (isNow(v) ? due(v).filter((i) => i.on >= today.d) : due(v));

  // --- Drawing a page ---------------------------------------------------------
  const cal = $("cal"), base = $("page"), sheet = $("sheet");
  let W = 0, H = 0, dpr = 1, ink = {};

  function colours() {
    const s = getComputedStyle(document.documentElement);
    for (const k of ["paper", "back", "ink", "quiet", "faint", "red", "redtext", "btn", "onbtn"]) ink[k] = s.getPropertyValue("--" + k).trim();
    ink.sh = parseFloat(s.getPropertyValue("--sh"));
  }
  const FONT = '"Instrument Sans", system-ui, sans-serif';

  function canvas(w, h) {
    const c = document.createElement("canvas");
    c.width = Math.round(w * dpr); c.height = Math.round(h * dpr);
    return c;
  }
  function box(x, w, h, r, X = 0, Y = 0) {
    x.beginPath();
    x.moveTo(X + r, Y); x.arcTo(X + w, Y, X + w, Y + h, r); x.arcTo(X + w, Y + h, X, Y + h, r);
    x.arcTo(X, Y + h, X, Y, r); x.arcTo(X, Y, X + w, Y, r); x.closePath();
  }

  function draw(c, v) {
    const x = c.getContext("2d");
    x.setTransform(dpr, 0, 0, dpr, 0, 0);
    x.clearRect(0, 0, W, H);
    box(x, W, H, 24); x.fillStyle = ink.paper; x.fill();
    if (!v) return c;
    const k = W / 420, pad = 14 * k, cw = (W - pad * 2) / 7;
    x.textBaseline = "alphabetic"; x.textAlign = "left"; x.fillStyle = ink.ink;
    x.font = `600 ${24 * k}px ${FONT}`;
    const name = MONTHS[v.m];
    x.fillText(name, pad + 14 * k, 49 * k);
    if (v.y !== today.y) {
      const w = x.measureText(name + " ").width;
      x.font = `400 ${24 * k}px ${FONT}`; x.fillStyle = ink.quiet; x.fillText(v.y, pad + 14 * k + w, 49 * k);
    }
    // The arrows; real buttons sit on top of them.
    x.strokeStyle = ink.ink; x.lineWidth = 2.4 * k; x.lineCap = x.lineJoin = "round";
    const cy = H * .032 + 24, r = W - W * .032 - 24;
    for (const [cx, s] of [[r - 48, 1], [r, -1]]) { x.beginPath(); x.moveTo(cx + 4 * s, cy - 8); x.lineTo(cx - 4 * s, cy); x.lineTo(cx + 4 * s, cy + 8); x.stroke(); }
    x.textAlign = "center"; x.font = `600 ${13 * k}px ${FONT}`;
    "MTWTFSS".split("").forEach((l, i) => { x.fillStyle = i === 6 ? ink.redtext : ink.quiet; x.fillText(l, pad + cw * (i + .5), 92 * k); });
    const lead = (new Date(v.y, v.m, 1).getDay() + 6) % 7, days = length(v.y, v.m), weeks = Math.ceil((lead + days) / 7);
    const top = 104 * k, rh = (H - top - 12 * k) / weeks, before = length(add(v, -1).y, add(v, -1).m);
    const items = new Map(due(v).map((i) => [i.on, i]));
    for (let n = 0; n < weeks * 7; n++) {
      const d = n - lead + 1, cx = pad + cw * (n % 7 + .5), my = top + rh * (Math.floor(n / 7) + .5);
      const text = (s, col, size = 18, weight = 500) => { x.font = `${weight} ${size * k}px ${FONT}`; x.fillStyle = col; x.fillText(s, cx, my + size * .35 * k); };
      if (d < 1 || d > days) { text(d < 1 ? before + d : d - days, ink.faint, 18, 400); continue; }
      const here = isNow(v) && d === today.d, it = items.get(d);
      if (!it) {
        if (here) { x.beginPath(); x.arc(cx, my, 21 * k, 0, 7); x.fillStyle = ink.red; x.fill(); }
        text(d, here ? "#fff" : n % 7 === 6 ? ink.redtext : ink.ink); continue;
      }
      const s = 42 * k, past = isNow(v) && d < today.d;
      x.save(); x.globalAlpha = past ? .42 : 1;
      x.shadowColor = "rgba(22,24,26,.28)"; x.shadowBlur = 8 * dpr; x.shadowOffsetY = 4 * dpr;
      box(x, s, s, s * .27, cx - s / 2, my - s / 2); x.fillStyle = it.colour; x.fill();
      x.shadowColor = "transparent";
      x.translate(cx - s * .31, my - s * .31); x.scale(s * .62 / 24, s * .62 / 24);
      x.strokeStyle = "#fff"; x.lineWidth = 2.1; x.stroke(it.icon); x.restore();
      const b = 20 * k, bw = d > 9 ? 25 * k : b, bx = cx + s / 2 + 5 * k - bw, by = my + s / 2 + 4 * k - b;
      box(x, bw, b, b / 2, bx, by); x.fillStyle = here ? ink.red : ink.btn; x.fill();
      x.font = `700 ${13 * k}px ${FONT}`; x.fillStyle = here ? "#fff" : ink.onbtn; x.fillText(d, bx + bw / 2, by + b / 2 + 4.6 * k);
    }
    return c;
  }

  // --- The page turn: the same paper cylinder the app uses ---------------------
  const COLS = 12, ROWS = 56, UP = 1.0, SIDE = 40;
  let gl, prog, buf, idx, loc;
  function setup() {
    gl = sheet.getContext("webgl", { alpha: true, antialias: true, premultipliedAlpha: true });
    if (!gl) return false;
    const sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); return o; };
    prog = gl.createProgram();
    gl.attachShader(prog, sh(gl.VERTEX_SHADER, "attribute vec2 p;attribute vec2 t;attribute float s;uniform vec4 v;varying vec2 u;varying float l;void main(){u=t;l=s;gl_Position=vec4(p.x*v.x+v.z,p.y*v.y+v.w,0.,1.);}"));
    gl.attachShader(prog, sh(gl.FRAGMENT_SHADER, "precision mediump float;varying vec2 u;varying float l;uniform sampler2D m;uniform float g;void main(){if(g>.5){gl_FragColor=vec4(0.,0.,0.,l);}else{vec4 c=texture2D(m,u);gl_FragColor=vec4(c.rgb*l,c.a);}}"));
    gl.linkProgram(prog); gl.useProgram(prog);
    loc = { p: gl.getAttribLocation(prog, "p"), t: gl.getAttribLocation(prog, "t"), s: gl.getAttribLocation(prog, "s"), v: gl.getUniformLocation(prog, "v"), g: gl.getUniformLocation(prog, "g") };
    buf = gl.createBuffer(); idx = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buf); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, idx);
    for (const [k, n, o] of [["p", 2, 0], ["t", 2, 8], ["s", 1, 16]]) { gl.enableVertexAttribArray(loc[k]); gl.vertexAttribPointer(loc[k], n, gl.FLOAT, false, 20, o); }
    gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    return true;
  }
  function texture(source) {
    const t = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, t);
    gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, source);
    for (const [a, b] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, a, b);
    return t;
  }
  const lerp = (a, b, t) => a + (b - a) * t, ease = (t) => t * t * (3 - 2 * t), clamp = (t) => Math.min(1, Math.max(0, t));

  function curl(p, front, back) {
    const r = clamp(p / .82), roll = .4 * r + .6 * ease(r), swing = ease(clamp((p - .36) / .64));
    const radius = lerp(H * .13, H * .035, roll), tilt = W * .13 * Math.sin(Math.PI * roll);
    const mid = lerp(H, -radius, roll), lift = .72 * Math.cos(swing * Math.PI / 2);
    const data = [], turned = [];
    for (let i = 0; i <= ROWS; i++) for (let c = 0; c <= COLS; c++) {
      const y = H * i / ROWS, u = c / COLS, x = W * u, fold = mid - tilt * (u - .5), d = y - fold;
      let py = y, z = 0, a = 0;
      if (d > 0 && d < Math.PI * radius) { a = d / radius; py = fold + radius * Math.sin(a); z = radius * (1 - Math.cos(a)); }
      else if (d > 0) { a = Math.PI; py = fold - (d - Math.PI * radius); z = 2 * radius; }
      if (py < 0) py *= lift;
      const k = 1 + z / 1400, over = a > Math.PI / 2, edge = Math.sin(a);
      data.push(W / 2 + (x - W / 2) * k, py, u, i / ROWS, clamp(over ? 1 - .2 * edge - .08 * swing : 1 - .14 * edge));
      turned.push(over);
    }
    const f = [], b = [];
    for (let i = 0; i < ROWS; i++) for (let c = 0; c < COLS; c++) {
      const a = i * (COLS + 1) + c, d = a + COLS + 1;
      (turned[d] && turned[d + 1] ? b : f).push(a, a + 1, d, a + 1, d + 1, d);
    }
    const run = (verts, tris, tex, shade) => {
      if (!tris.length) return;
      gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(verts), gl.STREAM_DRAW);
      gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array(tris), gl.STREAM_DRAW);
      gl.uniform1f(loc.g, shade ? 1 : 0);
      if (tex) gl.bindTexture(gl.TEXTURE_2D, tex);
      gl.drawElements(gl.TRIANGLES, tris.length, gl.UNSIGNED_SHORT, 0);
    };
    gl.viewport(0, 0, sheet.width, sheet.height);
    gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT);
    const cw = W + SIDE * 2, ch = H * (1 + UP) + SIDE;
    gl.uniform4f(loc.v, 2 / cw, -2 / ch, 2 * SIDE / cw - 1, 1 - 2 * H * UP / ch);
    // Soft shadow on the page below, where the lifted sheet starts.
    const s = (1 - p) * ink.sh, L = mid + tilt / 2 + radius, R = mid - tilt / 2 + radius, v = [], t = [];
    [[-34, 0], [-6, s], [6, s * .8], [44, 0]].forEach(([o, a], i) => {
      v.push(0, Math.min(H, Math.max(0, L + o)), 0, 0, a, W, Math.min(H, Math.max(0, R + o)), 0, 0, a);
      if (i) t.push(i * 2 - 2, i * 2 - 1, i * 2, i * 2 - 1, i * 2 + 1, i * 2);
    });
    if (s > .01 && L > 0) run(v, t, null, true);
    run(data, f, front); run(data, b, back);
  }

  // --- State --------------------------------------------------------------------
  let shown = left(today).length ? { y: today.y, m: today.m } : add(today, 1), turn = null;

  function words(v) {
    const rows = left(v), n = order(v) - order(today);
    const sum = rows.reduce((a, i) => a + i.price, 0), m = MONTHS[v.m];
    $("total").textContent = money(sum);
    $("caption").textContent = !rows.length ? `nothing due in ${m}` : n === 0 ? `left to pay in ${m}` : `${n > 0 ? "due" : "renewed"} in ${m}`;
    $("list").replaceChildren(...rows.slice(0, 3).map((i) => {
      const li = document.createElement("li");
      for (const [t, s] of [["b", i.on], ["span", i.name], ["em", money(i.price)]]) { const e = document.createElement(t); e.textContent = s; li.append(e); }
      return li;
    }));
    base.setAttribute("aria-label", `${m} ${v.y}. ${due(v).map((i) => `${i.name} on the ${i.on}`).join(", ")}`);
  }
  function swap(v) {
    const parts = [document.querySelector(".sum"), $("list")];
    if (calm.matches) return words(v);
    parts.forEach((e) => e.classList.add("swap"));
    setTimeout(() => { words(shown); parts.forEach((e) => e.classList.remove("swap")); }, 170);
  }
  function finish() {
    if (!turn) return;
    cancelAnimationFrame(turn.raf);
    gl.deleteTexture(turn.front); gl.deleteTexture(turn.back);
    turn = null;
    cal.classList.remove("turning", "behind");
    draw(base, shown);
  }
  function go(n) {
    finish();
    const from = shown, to = add(shown, n), forward = n > 0;
    shown = to;
    if (!gl || calm.matches) { draw(base, to); words(to); return; }
    const c = canvas(W, H), blank = canvas(W, H), x = blank.getContext("2d");
    draw(c, forward ? from : to);
    x.setTransform(dpr, 0, 0, dpr, 0, 0); box(x, W, H, 24); x.fillStyle = ink.back; x.fill();
    turn = { front: texture(c), back: texture(blank) };
    const me = turn, start = performance.now();
    const step = (time) => {
      if (turn !== me) return;
      const t = clamp((time - start) / 760), p = forward ? t : 1 - t;
      curl(p, me.front, me.back);
      cal.classList.toggle("behind", p > .76);
      if (t < 1) me.raf = requestAnimationFrame(step);
      else { finish(); swap(to); }
    };
    curl(forward ? 0 : 1, me.front, me.back);
    cal.classList.add("turning");
    if (forward) draw(base, to);
    me.raf = requestAnimationFrame(step);
  }

  function size() {
    finish();
    colours();
    const r = cal.getBoundingClientRect();
    W = r.width; H = r.height; dpr = Math.min(3, devicePixelRatio || 1);
    base.width = Math.round(W * dpr); base.height = Math.round(H * dpr);
    const w = W + SIDE * 2, h = H * (1 + UP) + SIDE;
    sheet.width = Math.round(w * dpr); sheet.height = Math.round(h * dpr);
    Object.assign(sheet.style, { left: -SIDE + "px", top: -H * UP + "px", width: w + "px", height: h + "px" });
    draw(base, shown);
  }

  // --- Reminders ------------------------------------------------------------------
  const chips = [...document.querySelectorAll(".chips button")];
  function notes() {
    let y = today.y;
    if (new Date(y, 2, 14, 9) - now < 15 * 864e5) y++;
    const at = new Date(y, 2, 14, 9);
    const on = chips.filter((c) => c.getAttribute("aria-pressed") === "true").map((c) => +c.dataset.m).sort((a, b) => b - a);
    const li = (html) => { const e = document.createElement("li"); e.innerHTML = html; return e; };
    if (!on.length) { const e = li("No reminders. You’d find out when it lapses."); e.className = "none"; return $("notes").replaceChildren(e); }
    $("notes").replaceChildren(...on.map((m) => {
      const t = new Date(at - m * 6e4), h = t.getHours();
      const inn = m === 1440 ? "tomorrow" : m >= 10080 ? `in ${m / 10080} week${m > 10080 ? "s" : ""}` : m > 1440 ? `in ${m / 1440} days` : `in ${m / 60} hours`;
      return li(`<svg aria-hidden="true"><use href="#mark"/></svg><div><strong>Domain name renews ${inn}</strong><small>${DAYS[t.getDay()]} ${t.getDate()} ${MONTHS[t.getMonth()]}, ${h}:00 am</small></div>`);
    }));
  }
  chips.forEach((c) => c.addEventListener("click", () => { c.setAttribute("aria-pressed", String(c.getAttribute("aria-pressed") !== "true")); notes(); }));

  // --- Start ------------------------------------------------------------------------
  $("prev").addEventListener("click", () => go(-1));
  $("next").addEventListener("click", () => go(1));
  let down = null;
  cal.addEventListener("pointerdown", (e) => { down = e.clientX; });
  addEventListener("pointerup", (e) => { if (down !== null && Math.abs(e.clientX - down) > 44) go(e.clientX < down ? 1 : -1); down = null; });
  addEventListener("pointercancel", () => { down = null; });
  words(shown); notes();
  try { if (!setup()) gl = null; } catch { gl = null; }
  const ready = () => size();
  ready();
  if (document.fonts) Promise.all(["600 20px", "500 18px", "700 13px", "400 18px"].map((f) => document.fonts.load(f + ' "Instrument Sans"'))).then(ready, ready);
  let last = innerWidth;
  addEventListener("resize", () => { if (innerWidth !== last) { last = innerWidth; size(); } });
  matchMedia("(prefers-color-scheme: dark)").addEventListener("change", size);
  if (location.hash === "#still") window.__curl = (p) => { const c = draw(canvas(W, H), shown), b = canvas(W, H), x = b.getContext("2d"); x.setTransform(dpr, 0, 0, dpr, 0, 0); box(x, W, H, 24); x.fillStyle = ink.back; x.fill(); draw(base, add(shown, 1)); cal.classList.add("turning"); curl(p, texture(c), texture(b)); };
})();
