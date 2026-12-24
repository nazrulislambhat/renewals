// The photo studio: takes the still pictures. Used only by render.py, never by visitors.
import * as THREE from "three";
import { build } from "./scene.js";
import { month } from "./data.js";
import { TALL, WIDE } from "./views.js";
const canvas = document.querySelector("canvas"); let st;
window.ready = (async () => { await Promise.all([400, 500, 600].map((w) => document.fonts.load(`${w} 40px "Instrument Sans"`))); st = await build(canvas); })();
const shot = (s, set) => { const real = st.gl.render.bind(st.gl), go = st.gl.render; st.gl.render = (a, b) => { set?.(); real(a, b); }; st.draw(s); st.gl.render = go; };
const at = (v) => { const p = v.clone().applyMatrix4(st.face.matrixWorld).project(st.cam); return [(p.x + 1) / 2, (1 - p.y) / 2]; };
window.studio = {
  // The approved frame with extra room around it, so any window shape can be filled. Sizes match style.css.
  room(i, tall, n) { const [w, h, pad] = tall ? [780, 936, 1.2] : [2160, 1200, 4 / 3]; st.size(w, h, tall ? 1.8 : 1.25); const s = (tall ? TALL : WIDE)[i]; shot({ ...s, shape: 0, pad, month: n ?? s.month }); const m = month(n ?? 0); return `${m.y}-${String(m.m + 1).padStart(2, "0")}`; },
  link() { st.size(1200, 630, 2); shot({ ...WIDE[0], ax: -2.2 }); },
  // Straight on to the paper, from far away, so a page is a true rectangle and can be turned with CSS.
  flat(n, part) {
    st.size(900, 900, 2); const p = st.parts, page = part === "page", rings = part === "rings", s = { ...WIDE[0], shape: 1, fov: 5.3, yaw: 0, tilt: .31, far: 84, ax: 0, ay: 2.35, lx: -6, ly: 11, lz: 9, light: 2.1, month: n, tiles: page ? 1 : 0 };
    shot(s, () => { st.scene.background = null; st.walls.visible = false; st.scene.environmentIntensity = .62; for (const t of st.tiles) for (const m of t.g.children) { m.material.envMapIntensity = .04; m.material.clearcoat = 0; } for (const o of [p.stand, p.stack, p.mark]) o.visible = part === "base"; st.under.a.visible = page || rings; st.under.a.material.colorWrite = page; p.rings.visible = part !== "base"; st.steel.colorWrite = rings; });
    const w = st.page.w / 2; return [at(new THREE.Vector3(-w, 0, 0)), at(new THREE.Vector3(w, -st.page.h, 0))];
  },
};
