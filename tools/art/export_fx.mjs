// 전투 이펙트 시트 뽑기: pixelfx(../pixelfx) → assets/fx/<키>.png + fx.json
//   node tools/art/export_fx.mjs            전부
// 견본 캐릭터 없이 이펙트만, 빈 앞뒤를 잘라 0.45~0.9초로 다시 고른다.
import { fileURLToPath, pathToFileURL } from "node:url";
import { dirname, join } from "node:path";
import { writeFileSync, mkdirSync } from "node:fs";

const GAME = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const PX = join(GAME, "..", "pixelfx");
const load = (p) => import(pathToFileURL(join(PX, p)).href);
const { loadEffect, renderFrames, canvas } = await load("tools/lib/fxlib.mjs");
const { PAL } = await load("src/core/color.js");
const { stockActor } = await load("src/core/index.js");
// 회복·약화 효과는 캐릭터 모양을 받아 함께 그린다. 빈 캐릭터를 넘겨 견본이 시트에 남지 않게 한다.
const stand = stockActor(2);
const blank = { ...stand, mask: { ...stand.mask, data: new stand.mask.data.constructor(stand.mask.data.length) }, pixels: new stand.pixels.constructor(stand.pixels.length) };

// key: [효과, 화면 확대 배율(정수 — 도트가 번지지 않게), 재생 초, 붙는 곳("feet" 발밑 / "body" 몸 가운데), 옵션]
const SET = {
  slash: ["melee/sword-slash", 3, 0.45, "body"],
  fire: ["fire/flame-pillar", 2, 0.8, "feet"],
  water: ["water/geyser", 2, 0.8, "feet"],
  wind: ["nature/tornado", 2, 0.8, "feet"],
  earth: ["nature/earth-spike", 2, 0.7, "feet"],
  wood: ["nature/vine-whip", 2, 0.75, "feet"],
  metal: ["impacts/parry", 3, 0.45, "body"],
  holy: ["holy/holy-pillar", 2, 0.85, "feet"],
  dark: ["shadow/grasping-hands", 2, 0.85, "feet"],
  heal: ["holy/heal", 3, 0.8, "feet", { palette: PAL.heal }],
  buff: ["arcane/magic-circle-cast", 2, 0.8, "feet"],
  curse: ["shadow/curse", 3, 0.85, "feet"],
  shield: ["impacts/shield-block", 3, 0.6, "body"],
  crit: ["impacts/crit-hit", 2, 0.4, "body"],
};

const out = join(GAME, "assets", "fx");
mkdirSync(out, { recursive: true });
const index = {};
for (const [key, [id, scale, seconds, at, options]] of Object.entries(SET)) {
  const fx = await loadEffect(id);
  const r = renderFrames(fx, { actor: false, bg: "none", options: { ...(fx.meta.actor ? { actor: blank } : {}), ...(options ?? {}) } });
  const { w, h, frames } = r;
  const count = frames.map((f) => { let n = 0; for (let i = 3; i < f.clear.length; i += 4) if (f.clear[i] > 40) n++; return n; });
  const max = Math.max(...count);
  let a = count.findIndex((n) => n > max * 0.04), b = count.length - 1;
  while (b > a && count[b] < max * 0.1) b--;
  const n = Math.min(b - a + 1, Math.round(seconds * 24));
  const pick = Array.from({ length: n }, (_, i) => frames[Math.round(a + (i * (b - a)) / Math.max(1, n - 1))]);
  let x0 = w, y0 = h, x1 = 0, y1 = 0;
  for (const f of pick) for (let y = 0; y < h; y++) for (let x = 0; x < w; x++)
    if (f.clear[(y * w + x) * 4 + 3] > 8) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
  const cw = x1 - x0 + 1, ch = y1 - y0 + 1, cols = Math.ceil(Math.sqrt(n)), rows = Math.ceil(n / cols);
  const img = canvas(cols * cw, rows * ch, [0, 0, 0, 0]);
  pick.forEach((f, i) => {
    const cell = new Uint8ClampedArray(cw * ch * 4);
    for (let y = 0; y < ch; y++) cell.set(f.clear.subarray(((y + y0) * w + x0) * 4, ((y + y0) * w + x0 + cw) * 4), y * cw * 4);
    const px = (i % cols) * cw, py = Math.floor(i / cols) * ch;
    for (let y = 0; y < ch; y++) img.data.set(cell.subarray(y * cw * 4, (y + 1) * cw * 4), ((py + y) * cols * cw + px) * 4);
  });
  writeFileSync(join(out, key + ".png"), img.png());
  // 기준점: feet = 효과의 원점(발밑), body = 가장 화려한 장면의 그림 중심
  let ax = fx.meta.origin[0] - x0, ay = fx.meta.origin[1] - y0;
  if (at === "body" || key === "wood") {
    const peak = pick[Math.floor(n / 3)];
    let sx = 0, sy = 0, s = 0;
    for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) {
      const al = peak.clear[((y + y0) * w + x + x0) * 4 + 3];
      if (al > 40) { sx += x * al; sy += y * al; s += al; }
    }
    if (s) { ax = Math.round(sx / s); if (at === "body") ay = Math.round(sy / s); }
  }
  if (key === "shield") ax -= 20; // 방어막은 몸을 덮지 않고 앞에 선다
  index[key] = { w: cw, h: ch, cols, frames: n, dur: seconds, scale, at, anchor: [ax, ay] };
  console.log(key, id, `${cw}x${ch}`, n, "frames");
}
writeFileSync(join(out, "fx.json"), JSON.stringify(index, null, 1));
