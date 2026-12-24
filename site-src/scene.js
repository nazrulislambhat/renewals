// The porcelain calendar: a solid glazed stand, steel rings, paper that bends, lacquered tiles.
import * as THREE from "three";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";
import { toCreasedNormals } from "three/examples/jsm/utils/BufferGeometryUtils.js";
import { SVGLoader } from "three/examples/jsm/loaders/SVGLoader.js";
import { ITEMS, MONTHS, isDue, month, today } from "./data.js";

const LEAN = 0.31, PW = 4.4, PH = 4.3, TOP = 4.72, R = 0.2, RING = 0.225;
const GRID = { pad: 0.055, top: 0.30, bottom: 0.045 };
export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const lerp = (a, b, t) => a + (b - a) * t;
export const ease = (t) => { t = clamp(t); return t * t * t * (t * (6 * t - 15) + 10); };
const FONT = '"Instrument Sans", system-ui, sans-serif';

function cell(n, day) {
  const m = month(n), weeks = Math.ceil((m.lead + m.days) / 7), i = m.lead + day - 1;
  const w = (1 - GRID.pad * 2) / 7, h = (1 - GRID.top - GRID.bottom) / weeks;
  return { x: GRID.pad + w * (i % 7 + .5), y: GRID.top + h * (Math.floor(i / 7) + .5) };
}

function printPage(c, n, size) {
  c.width = size; c.height = Math.round(size * PH / PW);
  const x = c.getContext("2d"), W = c.width, H = c.height, k = W / 1000, m = month(n);
  x.clearRect(0, 0, W, H); x.fillStyle = "#fff"; x.beginPath(); x.roundRect(0, 0, W, H, 44 * k); x.fill();
  // Punched slots for the rings.
  x.globalCompositeOperation = "destination-out";
  for (let i = 0; i < 12; i++) { x.beginPath(); x.roundRect(W * (i + .5) / 12 - 7 * k, 14 * k, 14 * k, 24 * k, 7 * k); x.fill(); }
  x.globalCompositeOperation = "source-over";
  x.textBaseline = "alphabetic"; x.fillStyle = "#16181A"; x.textAlign = "left";
  x.font = `600 ${104 * k}px ${FONT}`; if ("letterSpacing" in x) x.letterSpacing = `${-4 * k}px`;
  x.fillText(MONTHS[m.m], 62 * k, 172 * k);
  if ("letterSpacing" in x) x.letterSpacing = "0px";
  x.font = `500 ${38 * k}px ${FONT}`; x.fillStyle = "#4F555B"; x.textAlign = "right"; x.fillText(m.y, W - 66 * k, 172 * k);
  x.textAlign = "center"; x.font = `600 ${29 * k}px ${FONT}`;
  const cw = (1 - GRID.pad * 2) / 7;
  "MTWTFSS".split("").forEach((l, i) => { x.fillStyle = i === 6 ? "#C81E25" : "#4F555B"; x.fillText(l, W * (GRID.pad + cw * (i + .5)), H * GRID.top - 22 * k); });
  x.font = `500 ${40 * k}px ${FONT}`;
  for (let d = 1; d <= m.days; d++) {
    const p = cell(n, d); x.fillStyle = (m.lead + d - 1) % 7 === 6 ? "#C81E25" : "#16181A";
    x.fillText(d, p.x * W, p.y * H + 14 * k);
  }
}

function canvasTexture(size, draw, aniso) {
  const c = document.createElement("canvas"); c.width = c.height = size; draw(c.getContext("2d"), size, c);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = aniso; return t;
}
function roundedRect(w, h, r) {
  const s = new THREE.Shape(), a = -w / 2, b = -h / 2;
  s.moveTo(a + r, b); s.lineTo(a + w - r, b); s.absarc(a + w - r, b + r, r, -Math.PI / 2, 0); s.lineTo(a + w, b + h - r); s.absarc(a + w - r, b + h - r, r, 0, Math.PI / 2);
  s.lineTo(a + r, b + h); s.absarc(a + r, b + h - r, r, Math.PI / 2, Math.PI); s.lineTo(a, b + r); s.absarc(a + r, b + r, r, Math.PI, Math.PI * 1.5);
  return s;
}
function slab(w, h, r, depth, bevel, seg = 10) {
  const g = new THREE.ExtrudeGeometry(roundedRect(w, h, r), { depth: depth - bevel * 2, bevelEnabled: true, bevelThickness: bevel, bevelSize: bevel, bevelOffset: -bevel, bevelSegments: 8, curveSegments: seg });
  g.translate(0, 0, bevel); return toCreasedNormals(g, .7);
}

// `lite` is what visitors get: same look, a fraction of the work per frame. Without it, studio quality.
export async function build(canvas, small, lite = false) {
  const gl = new THREE.WebGLRenderer({ canvas, alpha: true, antialias: true, preserveDrawingBuffer: !lite, powerPreference: "high-performance" });
  gl.toneMapping = THREE.NeutralToneMapping; gl.toneMappingExposure = 1.0;
  gl.shadowMap.enabled = true; gl.shadowMap.type = THREE.VSMShadowMap;
  const aniso = Math.min(8, gl.capabilities.getMaxAnisotropy()), PAGE = lite ? 1024 : 1536;
  const scene = new THREE.Scene(), cam = new THREE.PerspectiveCamera(24, 1, 1, 90);
  const pm = new THREE.PMREMGenerator(gl); const room = pm.fromScene(new RoomEnvironment(), .035).texture; if (!lite) scene.environment = room;
  // Paper and porcelain are plain matte surfaces for visitors; only small shiny parts reflect the room.
  const sky = new THREE.HemisphereLight("#ffffff", "#d9dcdf", 0), matte = (o) => { delete o.roughness; delete o.envMapIntensity; return new THREE.MeshLambertMaterial(o); };

  const key = new THREE.DirectionalLight(lite ? "#fffdfb" : "#fff8f0", 2.1); key.position.set(-6, 11, 9); key.castShadow = true;
  key.shadow.mapSize.set(lite ? 1024 : 2048, lite ? 1024 : 2048); key.shadow.radius = lite ? 4 : 7; key.shadow.blurSamples = lite ? 8 : 18; if (lite) gl.shadowMap.autoUpdate = false; key.shadow.bias = -.0006; key.shadow.normalBias = .02;
  Object.assign(key.shadow.camera, { left: -7.5, right: 7.5, top: 8, bottom: -6, near: 2, far: 32 });
  const rim = new THREE.DirectionalLight("#dfe8ff", 0); rim.position.set(7, 6, -7);
  scene.add(key, rim, sky);

  // Floor: only its shadow is drawn, so the page colour runs straight through.
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(lite ? 22 : 60, lite ? 14 : 60), new THREE.ShadowMaterial({ opacity: .17 })); floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; scene.add(floor);
  const blob = canvasTexture(256, (x) => { const g = x.createRadialGradient(128, 128, 10, 128, 128, 128); g.addColorStop(0, "rgba(18,22,28,.62)"); g.addColorStop(.45, "rgba(18,22,28,.3)"); g.addColorStop(1, "rgba(18,22,28,0)"); x.fillStyle = g; x.fillRect(0, 0, 256, 256); }, 1);
  const contact = (w, d) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(w, d), new THREE.MeshBasicMaterial({ map: blob, transparent: true, depthWrite: false, toneMapped: false })); m.rotation.x = -Math.PI / 2; m.position.y = .004; return m; };

  const cal = new THREE.Group(); scene.add(cal);
  const calShade = contact(7.4, 5.2); cal.add(calShade);
  const glaze = lite ? new THREE.MeshPhongMaterial({ color: "#f1f2f3", specular: "#2a2a2a", shininess: 60 }) : new THREE.MeshPhysicalMaterial({ color: "#eef0f1", roughness: .32, clearcoat: 1, clearcoatRoughness: .08 });

  // Stand: a rounded wedge, one solid piece.
  let stand, stack, mark, rings;
  { const s = Math.sin(LEAN), c = Math.cos(LEAN), o = R - .1, len = 4.86;
    const at = (d) => [c * o + d * s, TOP + s * o - d * c];
    const pts = [at(.02), at(len), [-at(len)[0], at(len)[1]], [-at(.02)[0], at(.02)[1]]], rad = [.07, .17, .17, .07], sh = new THREE.Shape();
    pts.forEach((p, i) => { const a = pts[(i + 3) % 4], b = pts[(i + 1) % 4], r = rad[i];
      const to = (q) => { const l = Math.hypot(q[0] - p[0], q[1] - p[1]); return [p[0] + (q[0] - p[0]) / l * r, p[1] + (q[1] - p[1]) / l * r]; };
      const [ax, ay] = to(a), [bx, by] = to(b); i ? sh.lineTo(ax, ay) : sh.moveTo(ax, ay); sh.quadraticCurveTo(p[0], p[1], bx, by); });
    const w = PW + .5, g = new THREE.ExtrudeGeometry(sh, { depth: w - .24, bevelEnabled: true, bevelThickness: .12, bevelSize: .12, bevelOffset: -.12, bevelSegments: 8, curveSegments: 10 });
    g.rotateY(Math.PI / 2); g.translate(-(w - .24) / 2, 0, 0);
    const m = new THREE.Mesh(toCreasedNormals(g, .7), glaze); m.castShadow = m.receiveShadow = true; cal.add(m); stand = m; }

  // Everything on the front face lives in this group: x across, y up the page, z off the paper.
  const face = new THREE.Group(); face.position.set(0, TOP + Math.sin(LEAN) * R, Math.cos(LEAN) * R); face.rotation.x = -LEAN; cal.add(face);

  { const stripes = canvasTexture(64, (x) => { x.fillStyle = "#fff"; x.fillRect(0, 0, 64, 64); x.fillStyle = "#c9cdd0"; for (let i = 0; i < 64; i += 8) x.fillRect(0, i, 64, 2); }, 1);
    stripes.wrapS = stripes.wrapT = THREE.RepeatWrapping; stripes.repeat.set(1, 6);
    const g = new THREE.ExtrudeGeometry(roundedRect(PW - .03, PH - .03, .17), { depth: .085, bevelEnabled: false, curveSegments: 8 });
    const m = new THREE.Mesh(g, [{ color: "#f6f6f5", roughness: .9 }, { map: stripes, roughness: .9 }].map((o) => lite ? matte(o) : new THREE.MeshStandardMaterial(o)));
    m.position.set(0, -PH / 2, -.097); m.castShadow = m.receiveShadow = true; face.add(m); stack = m; }

  // Mark on the lip of the stand.
  { const svg = new SVGLoader().parse(`<svg xmlns="http://www.w3.org/2000/svg"><path fill="#16181A" d="M12.00,37.00C12.00,34.24 14.24,32.00 17.00,32.00L61.05,32.00L39.81,61.18L31.57,52.93Q29.88,51.25 27.50,51.25Q25.12,51.25 23.43,52.93Q21.75,54.62 21.75,57.00Q21.75,59.38 23.43,61.07L36.43,74.07Q38.12,75.75 40.50,75.75Q42.88,75.75 44.57,74.07Q44.88,73.75 45.15,73.38L74.34,33.28C75.36,34.20 76.00,35.52 76.00,37.00L76.00,70.88C76.00,74.05 74.33,76.99 71.59,78.62L48.59,92.27C45.76,93.95 42.24,93.95 39.41,92.27L16.41,78.62C13.67,76.99 12.00,74.05 12.00,70.88Z"/><path fill="#C81E25" d="M75.28,32.00L61.05,32.00L77.35,9.62Q78.75,7.69 81.11,7.32Q83.46,6.95 85.38,8.35Q87.31,9.75 87.68,12.11Q88.05,14.46 86.65,16.38L75.28,32.00Z"/></svg>`);
    const g = new THREE.Group();
    for (const p of svg.paths) for (const s of SVGLoader.createShapes(p)) { const m = new THREE.Mesh(new THREE.ExtrudeGeometry(s, { depth: 4, bevelEnabled: false, curveSegments: 8 }), new THREE.MeshPhysicalMaterial({ color: p.color, roughness: .5, envMapIntensity: .4 })); g.add(m); }
    g.scale.set(.0032, -.0032, .0032); g.position.set(-.16, -PH - .10, -.1); face.add(g); mark = g; }

  const steel = new THREE.MeshStandardMaterial({ color: "#8d9296", metalness: 1, roughness: .22 }); if (lite) steel.envMap = room;
  { const g = new THREE.TorusGeometry(RING, .024, 12, 40), im = new THREE.InstancedMesh(g, steel, 24), o = new THREE.Object3D(); o.rotation.y = Math.PI / 2;
    for (let i = 0; i < 24; i++) { o.position.set(PW * ((i >> 1) + .5) / 12 - PW / 2 + (i % 2 ? .036 : -.036), TOP, 0); o.updateMatrix(); im.setMatrixAt(i, o.matrix); }
    im.castShadow = true; cal.add(im); rings = im; }

  // Paper. Two sheets: the one turning and the one waiting underneath.
  const pages = new Map();
  function pageTexture(n) {
    if (pages.has(n)) return pages.get(n);
    if (pages.size > (lite ? 8 : 3)) { const far = [...pages.keys()].sort((a, b) => Math.abs(b - n) - Math.abs(a - n))[0]; pages.get(far).dispose(); pages.delete(far); }
    const c = document.createElement("canvas"); printPage(c, n, PAGE);
    const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = aniso; pages.set(n, t); return t;
  }
  const CX = 14, CY = 36;
  function sheet() {
    const g = new THREE.PlaneGeometry(PW, PH, CX, CY), paper = lite ? matte : (o) => new THREE.MeshStandardMaterial(o), front = paper({ roughness: .82, alphaTest: .5, alphaToCoverage: true, side: THREE.FrontSide }), back = paper({ color: "#f4f4f3", roughness: .9, side: THREE.BackSide, alphaTest: .5 });
    const a = new THREE.Mesh(g, front), b = new THREE.Mesh(g, back); a.castShadow = a.receiveShadow = b.receiveShadow = true; front.shadowSide = THREE.DoubleSide;
    g.boundingSphere = new THREE.Sphere(new THREE.Vector3(0, 4, 0), 9); cal.add(a, b); return { g, a, b, t: -1 };
  }
  const under = sheet(), turning = sheet(), LEADS = .42;
  function bend(sh, t, lift) {
    if (sh.t === t) return; sh.t = t;
    const p = sh.g.attributes.position;
    for (let i = 0; i <= CX; i++) {
      const u = i / CX, lag = LEADS + .10 * (u - .5) * Math.sin(Math.PI * t), phi = (v) => LEAN + (Math.PI * 2 - LEAN * 2) * ease(clamp(t * (1 + lag) - lag * (1 - v)));
      const a = lerp(LEAN, Math.PI - LEAN, ease(clamp(t * (1 + lag) - lag))), r = R + lift; let y = TOP + r * Math.sin(a), z = r * Math.cos(a);
      for (let j = 0; j <= CY; j++) {
        p.setXYZ(j * (CX + 1) + i, (u - .5) * PW, y, z);
        const f = phi((j + .5) / CY); y -= Math.cos(f) * PH / CY; z += Math.sin(f) * PH / CY;
      }
    }
    p.needsUpdate = true; sh.g.computeVertexNormals();
  }
  const dress = (sh, n) => { if (sh.n === n) return; sh.n = n; const t = pageTexture(n); sh.a.material.map = t; sh.b.material.map = t; sh.b.material.color.set("#f4f4f3"); sh.a.material.needsUpdate = sh.b.material.needsUpdate = true; };
  // The back of the paper is blank: keep the cut-out shape, drop the print.
  under.b.visible = false;
  turning.b.material.onBeforeCompile = (s) => { s.fragmentShader = s.fragmentShader.replace("#include <map_fragment>", "diffuseColor.a *= texture2D(map, vMapUv).a;"); };

  // Tiles.
  const TILE = .5, tileGeo = slab(TILE, TILE, .135, .11, .028, 24), decalGeo = new THREE.PlaneGeometry(TILE, TILE), iconPaths = ITEMS.map((i) => new Path2D(i.icon));
  const badgeGeo = new THREE.CylinderGeometry(.105, .105, .05, 96).rotateX(Math.PI / 2);
  const tiles = ITEMS.map((item, k) => {
    const g = new THREE.Group(), body = new THREE.Mesh(tileGeo, new (lite ? THREE.MeshStandardMaterial : THREE.MeshPhysicalMaterial)({ color: lite ? new THREE.Color(item.colour).multiplyScalar(.74) : item.colour, roughness: lite ? .5 : .42, envMapIntensity: .3, ...(lite ? {} : { clearcoat: .45, clearcoatRoughness: .4 }) })); body.castShadow = true;
    const icon = canvasTexture(256, (x) => { x.translate(58, 58); x.scale(140 / 24, 140 / 24); x.strokeStyle = "#fff"; x.lineWidth = 2; x.lineCap = x.lineJoin = "round"; x.stroke(iconPaths[k]); }, aniso);
    const d = new THREE.Mesh(decalGeo, new THREE.MeshBasicMaterial({ map: icon, transparent: true, toneMapped: false })); d.position.z = .1125;
    const bd = new THREE.Mesh(badgeGeo, new THREE.MeshPhysicalMaterial({ color: "#16181A", roughness: .55, envMapIntensity: .4 })); bd.position.set(.225, -.225, .115); bd.castShadow = true;
    const num = new THREE.Mesh(new THREE.PlaneGeometry(.2, .2), new THREE.MeshBasicMaterial({ transparent: true, toneMapped: false, map: canvasTexture(128, (x) => { x.fillStyle = "#fff"; x.font = `600 74px ${FONT}`; x.textAlign = "center"; x.textBaseline = "middle"; x.fillText(item.day, 64, 68); }, aniso) })); num.position.set(.225, -.225, .1425);
    g.add(body, d, bd, num); face.add(g); return { item, g, k };
  });
  // Today: a red lacquer coin.
  const coin = new THREE.Group();
  { const pts = [[0, 0], [.235, 0], [.255, .012], [.26, .03], [.255, .05], [.235, .062], [0, .062]].map(([a, b]) => new THREE.Vector2(a, b));
    const m = new THREE.Mesh(toCreasedNormals(new THREE.LatheGeometry(pts, 48).rotateX(Math.PI / 2), .8), new THREE.MeshPhysicalMaterial({ color: "#C81E25", roughness: .4, clearcoat: .5, clearcoatRoughness: .3, envMapIntensity: .55 })); m.castShadow = true;
    const n = new THREE.Mesh(new THREE.PlaneGeometry(.5, .5), new THREE.MeshBasicMaterial({ transparent: true, toneMapped: false, map: canvasTexture(256, (x) => { x.fillStyle = "#fff"; x.font = `600 112px ${FONT}`; x.textAlign = "center"; x.textBaseline = "middle"; x.fillText(today.d, 128, 135); }, aniso) })); n.position.z = .066;
    coin.add(m, n); face.add(coin); }

  // Phones, with the real app on them.
  const load = (u) => new Promise((ok) => new THREE.TextureLoader().load(u, ok, undefined, () => ok(null)));
  const phones = new THREE.Group(); phones.visible = false; scene.add(phones);
  const PHW = 2.16, PHH = 4.6, bodyGeo = slab(PHW, PHH, .34, .26, .06, 16);
  const screenGeo = new THREE.ShapeGeometry(roundedRect(PHW - .17, PHH - .17, .27), 16);
  { const p = screenGeo.attributes.position, uv = screenGeo.attributes.uv, w = PHW - .17, h = PHH - .17; for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / w + .5, p.getY(i) / h + .5); }
  const shown = [];
  for (const [x, z, ry] of [[-1.25, .55, .2], [1.3, -.55, .2]]) {
    const g = new THREE.Group(), b = new THREE.Mesh(bodyGeo, new THREE.MeshStandardMaterial({ color: "#1b1d1f", metalness: .75, roughness: .28, ...(lite ? { envMap: room, envMapIntensity: .7 } : {}) })); b.castShadow = true;
    const s = new THREE.Mesh(screenGeo, new THREE.MeshBasicMaterial({ color: "#ECEEEF", toneMapped: false })); s.position.z = .262;
    b.position.y = s.position.y = PHH / 2; g.add(b, s); const c = contact(3.4, 1.7); g.add(c); g.position.set(x, 0, z); g.rotation.y = ry; phones.add(g); shown.push(s);
  }
  const loaded = Promise.all(["/img/home.webp", "/img/reminders.webp"].map(load)).then((ts) => { ts.forEach((t, i) => { if (!t) return; t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = aniso; shown[i].material.map = t; shown[i].material.color.set("#fff"); shown[i].material.needsUpdate = true; }); api.dirty = true; });

  // Lacquer gets its own, quieter reflections so colours stay deep.
  const lacquer = []; face.traverse((o) => { if (o.material?.envMapIntensity < 1) { o.material.envMap = room; lacquer.push([o.material, o.material.envMapIntensity]); } });
  const ray = new THREE.Raycaster(), spot = new THREE.Vector2(), hops = tiles.map(() => 0); let was = "";
  const v = new THREE.Vector3(), aim = new THREE.Vector3();
  const api = {
    dirty: true, gl, cam, lacquer, cal, face, floor, tiles, coin, under, steel, phones, key, rim, calShade, scene, cell,
    parts: { stand, stack, mark, rings }, page: { w: PW, h: PH, face },
    size(w, h, ratio) { gl.setPixelRatio(ratio); gl.setSize(w, h, false); cam.aspect = w / h; api.w = w; api.h = h; },
    draw(s, hop = 0) {
      // Paper.
      const n = Math.floor(s.month + 1e-4), t = clamp(s.month - n), moving = t > .001;
      dress(under, moving ? n + 1 : n); bend(under, 0, 0);
      turning.a.visible = turning.b.visible = moving; if (moving) { dress(turning, n); bend(turning, t, .012); }
      // Tiles land when a page has settled and leave before it turns.
      const near = Math.round(s.month), away = Math.abs(s.month - near);
      for (const { item, g, k } of tiles) {
        const on = isDue(item, near) ? ease(clamp((1 - away * 7) * 1.9 - k * .11)) * s.tiles : 0; g.visible = on > .004; if (!g.visible) continue;
        const c = cell(near, item.day), up = item.name === "Domain name" ? s.lift : 0;
        g.position.set((c.x - .5) * PW + up * -.55, -c.y * PH + up * .55, .004 + (1 - on) * 1.5 + up * (1.55 + hop * .22)); g.scale.setScalar((.6 + .4 * on) * (1 + up * .85));
        g.rotation.set((1 - on) * .7 + up * .12, up * -.2 + hop * .3, (1 - on) * .5 - up * .1);
        if (hops[k]) { g.position.z += hops[k] * .55; g.rotation.x -= hops[k] * .25; }
      }
      const c = cell(0, today.d), here = near === 0 ? ease((1 - away * 7) * 1.4) : 0; coin.visible = here > .004; coin.position.set((c.x - .5) * PW, -c.y * PH, .003 + (1 - here) * 1.2); coin.scale.setScalar(.6 + .4 * here);
      const clash = ITEMS.find((i) => i.day === today.d && isDue(i, 0)); if (clash) coin.visible = false;
      cal.position.x = s.cal; cal.visible = Math.abs(s.cal) < 13; phones.position.x = s.phone; phones.visible = Math.abs(s.phone) < 13;
      // Light.
      const d = s.night; key.intensity = lerp(2.1, .62, d); scene.environmentIntensity = lerp(.62, .07, d); if (lite) { sky.intensity = lerp(1.95, .1, d); steel.envMapIntensity = lerp(.62, .12, d); } rim.intensity = lerp(0, 1.7, d); for (const [m, e] of lacquer) m.envMapIntensity = e * (1 - d * .8); floor.material.opacity = lerp(.17, 0, d); calShade.material.opacity = lerp(.8, 0, d);
      // Camera.
      aim.set(s.x, s.y, 0); v.set(Math.sin(s.yaw) * Math.cos(s.tilt), Math.sin(s.tilt), Math.cos(s.yaw) * Math.cos(s.tilt)).multiplyScalar(s.far); cam.position.copy(aim).add(v); cam.lookAt(aim);
      cam.setViewOffset(api.w, api.h, -s.sx * api.w, -s.sy * api.h, api.w, api.h); cam.updateProjectionMatrix();
      // Shadows are redrawn only while something in the scene itself moves, never for the camera.
      if (lite) { const sig = [s.month, s.tiles, s.lift, s.cal, s.phone, hop, ...hops].map((x) => x.toFixed(3)).join(); if (sig !== was) { was = sig; gl.shadowMap.needsUpdate = true; } }
      gl.render(scene, cam);
    },
    // Everything a scroll could need is uploaded before the first one, so nothing arrives mid-motion.
    async warm(last) { for (let n = 0; n <= last; n++) { gl.initTexture(pageTexture(n)); await new Promise((r) => setTimeout(r)); } await loaded; await gl.compileAsync(scene, cam); },
    time(s, n = 7) { const c = gl.getContext(), px = new Uint8Array(4), t = []; for (let i = 0; i < n; i++) { was = ""; const a = performance.now(); api.draw({ ...s, yaw: s.yaw + i * .01 }); c.readPixels(0, 0, 1, 1, c.RGBA, c.UNSIGNED_BYTE, px); t.push(performance.now() - a); } return t.sort((a, b) => a - b)[n >> 1]; },
    hop(k, h) { hops[k] = h; },
    // What is under the pointer: a tile, the calendar, or nothing.
    pick(x, y) {
      ray.setFromCamera(spot.set(x * 2 - 1, 1 - y * 2), cam);
      const t = tiles.filter((t) => t.g.visible).map((t) => [ray.intersectObject(t.g.children[0], false)[0], t.k]).filter(([h]) => h).sort((a, b) => a[0].distance - b[0].distance)[0];
      return t ? { tile: t[1] } : cal.visible && ray.intersectObject(stand, false).length ? { body: true } : null;
    },
    where(k) { const p = tiles[k].g.getWorldPosition(new THREE.Vector3()); p.y += .42; p.project(cam); return tiles[k].g.visible ? [(p.x + 1) / 2, (1 - p.y) / 2] : null; },
  };
  return api;
}
