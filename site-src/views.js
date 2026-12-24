// Where the camera and the light stand in each scene. Shared by the live page and the still pictures.
// `shape` is the frame each view was composed in; it always fits inside the window.
const wide = { shape: 1.6, roll: 0, sy: 0, tiles: 1, fill: 2.35 }, tall = { ...wide, shape: .5 };
export const WIDE = [
  { ...wide, month: 0, yaw: .4507, tilt: .0261, far: 17.225, ax: -2.6, ay: 2.45, az: 0, fov: 23.5, lx: -13, ly: 7.5, lz: 6, light: 3.1 },
  { ...wide, month: 1, yaw: -.8462, tilt: -.3206, far: 4.573, ax: .15, ay: 2.543, az: .907, fov: 30, lx: -10, ly: 8, lz: 7, light: 2.8 },
  { ...wide, month: 1, yaw: -.5404, tilt: .1326, far: 15.883, ax: 1.9, ay: 3.1, az: 0, fov: 27, sy: -.04, lx: 9, ly: 10, lz: 8, light: 2.9 },
];
export const TALL = [
  { ...tall, month: 0, yaw: .42, tilt: .04, far: 30, ax: .15, ay: 2.35, az: 0, fov: 24, sy: .215, lx: -13, ly: 7.5, lz: 6, light: 3.1 },
  { ...tall, month: 1, yaw: -.62, tilt: .1, far: 11, ax: .5, ay: 2.6, az: .9, fov: 30, sy: .275, lx: -10, ly: 8, lz: 7, light: 2.8 },
  { ...tall, month: 1, yaw: -.5, tilt: .1, far: 32, ax: .2, ay: 2.6, az: 0, fov: 24, sy: .16, lx: 9, ly: 10, lz: 8, light: 2.9 },
];
