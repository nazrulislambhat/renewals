// The photo studio: sets up each picture of the calendar. Used only by render.py, never by visitors.
import * as THREE from "three";
import { build } from "./scene.js";
import { month } from "./data.js";
const base = { yaw: 0, tilt: .12, far: 16, x: 0, y: 2.1, sx: 0, sy: 0, cal: 0, phone: 14, night: 0, lift: 0, tiles: 1, month: 0 };
const canvas = document.querySelector("canvas"); let st;
window.ready = (async () => { await Promise.all([400, 500, 600].map((w) => document.fonts.load(`${w} 40px "Instrument Sans"`))); st = await build(canvas, false); await new Promise((r) => setTimeout(r, 1500)); })();
const show = (o, on) => { o.visible = on; };
function reset(w, h) { canvas.style.width = w + "px"; canvas.style.height = h + "px"; st.size(w, h, 2); st.cam.fov = 24; const p = st.parts; for (const o of [p.stand, p.stack, p.mark, p.rings, st.floor, st.calShade, st.under.a]) show(o, true); for (const m of [st.steel, st.under.a.material]) m.colorWrite = true; }
const at = (v) => { const p = v.clone().applyMatrix4(st.face.matrixWorld).project(st.cam); return [(p.x + 1) / 2, (1 - p.y) / 2]; };
const shot = (s, set) => { const real = st.gl.render.bind(st.gl), go = st.gl.render; st.gl.render = (a, b) => { set?.(); real(a, b); }; st.draw({ ...base, ...s }); st.gl.render = go; };
const keep = st;
window.studio = {
  hero(n) {
    reset(1100, 900); shot({ yaw: -.5, tilt: .15, far: 15.6, month: n }, () => show(st.coin, false));
    const m = month(n); return { y: m.y, m: m.m, days: Array.from({ length: m.days }, (_, i) => { const c = st.cell(n, i + 1); return at(new THREE.Vector3((c.x - .5) * st.page.w, -c.y * st.page.h, .03)); }) };
  },
  coin() { // today's red coin alone, at the hero's angle; the day is printed by render.py for all 31
    reset(200, 200); shot({ yaw: -.5, tilt: .15, far: 15.6 }, () => { });
  },
  close() { reset(1100, 900); shot({ yaw: .5, tilt: .42, far: 5.9, x: .1, y: 2.45, month: 1 }, () => show(st.coin, false)); },
  back() {
    reset(1000, 900);
    shot({ yaw: Math.PI - .62, tilt: .12, far: 18, night: 1 }, () => { st.key.position.set(-7, 9, -8); st.key.intensity = .2; st.rim.position.set(8, 5, 4); st.rim.intensity = 3.4; st.scene.environmentIntensity = .05; });
    st.key.position.set(-6, 11, 9); st.rim.position.set(7, 6, -7);
  },
  phones() { reset(1000, 900); shot({ yaw: -.12, tilt: .06, far: 14.5, y: 2.3, cal: -14, phone: 0 }); },
  // Straight on to the paper, from far away, so a page is a true rectangle and can be turned with CSS.
  flat(n, part) {
    reset(900, 900); st.cam.fov = 5.3; const p = st.parts, page = part === "page", rings = part === "rings";
    shot({ yaw: 0, tilt: .31, far: 84, y: 2.35, month: n, tiles: page ? 1 : 0 }, () => {
      show(st.coin, false); for (const o of [p.stand, p.stack, p.mark, st.calShade]) show(o, part === "base");
      show(st.under.a, page || rings); st.under.a.material.colorWrite = page; show(p.rings, true); st.steel.colorWrite = rings;
      if (part === "base") show(p.rings, false); show(st.floor, false); for (const [m] of st.lacquer) m.envMapIntensity = .04;
    });
    const w = st.page.w / 2; return [at(new THREE.Vector3(-w, 0, 0)), at(new THREE.Vector3(w, -st.page.h, 0))];
  },
  tile(shadow) {
    reset(900, 900); const t = st.tiles.find((x) => x.item.name === "Domain name"), p = st.parts;
    shot({ yaw: -.42, tilt: .2, far: 3.4, y: 0, month: 1, lift: 0 }, () => {
      for (const o of [p.stand, p.stack, p.mark, p.rings, st.under.a, st.floor, st.calShade]) show(o, false); for (const x of st.tiles) show(x.g, x === t); show(st.coin, false);
      t.g.visible = true; const v = new THREE.Vector3(); st.face.updateMatrixWorld(); t.g.getWorldPosition(v); const d = new THREE.Vector3(Math.sin(-.42) * Math.cos(.2), Math.sin(.2), Math.cos(-.42) * Math.cos(.2)); st.cam.clearViewOffset(); st.cam.aspect = 1; st.cam.position.copy(v).addScaledVector(d, 3.1); st.cam.lookAt(v); st.cam.updateProjectionMatrix();
    });
  },
  oneCoin(day) {
    reset(160, 160); const c = st.cell(0, 15);
    shot({ yaw: -.5, tilt: .15, far: 15.6, month: 0 }, () => {
      const p = st.parts; for (const o of [p.stand, p.stack, p.mark, p.rings, st.under.a, st.floor, st.calShade]) show(o, false); for (const x of st.tiles) show(x.g, false);
      const tex = st.coin.children[1].material.map, k = tex.image, x = k.getContext("2d"); x.clearRect(0, 0, 256, 256); x.fillStyle = "#fff"; x.font = '600 112px "Instrument Sans"'; x.textAlign = "center"; x.textBaseline = "middle"; x.fillText(day, 128, 135); tex.needsUpdate = true;
      show(st.coin, true); st.coin.scale.setScalar(1); st.coin.position.set((c.x - .5) * st.page.w, -c.y * st.page.h, .003); st.coin.updateWorldMatrix(true, true);
      const v = new THREE.Vector3(); st.coin.getWorldPosition(v); const d = st.cam.position.clone().sub(new THREE.Vector3(0, 2.1, 0)); st.cam.clearViewOffset(); st.cam.aspect = 1; st.cam.fov = 24 * 160 / 900; st.cam.position.copy(v).add(d); st.cam.lookAt(v); st.cam.updateProjectionMatrix();
    });
  },
};
