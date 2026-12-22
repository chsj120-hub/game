#!/usr/bin/env python3
"""주인공 3종 × 행동 모션(탐색·채집·사냥) 도트 시안 — ChatGPT(Codex). 설치 안 함, 사용자가 보고 고른 뒤 설치.

  python tools/art/hero_action_gen.py --list
  python tools/art/hero_action_gen.py --all                 없는 시안 전부(하나씩)
  python tools/art/hero_action_gen.py hero_cls_dosa:hunt    골라서 다시
결과: assets/_drafts/hero_action_gpt/<hero>/<행동>.png  (512x128, 128 프레임 4칸 — 기존 walk.png 규격)
      assets/_drafts/hero_action_gpt/_sheet.png           한눈에 보는 대조표
참고 그림: assets/characters/<hero>/walk.png 첫 칸 (codex exec 는 동시에 하나만)
"""
import argparse
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "_drafts" / "hero_action_gpt"
REFTMP = OUT / "_ref"
RAW = OUT / "_raw"
GEN = Path.home() / ".codex" / "generated_images"
MODEL = "gpt-6.2-sol"
HEROES = {
    "hero_cls_merchant": "the Jeju woman merchant (Kim Man-deok) in the attached pixel sprite",
    "hero_cls_eosa": "the young secret royal inspector (Bak Mun-su) in the attached pixel sprite",
    "hero_cls_dosa": "the young Taoist trickster (Jeon U-chi) in the attached pixel sprite",
}
ACTIONS = {
    "search": "searching the ground and surroundings: frame 1 standing and scanning with a hand shading the eyes, frame 2 crouching low, frame 3 lifting a stone or parting grass to peek, frame 4 standing up with a small find in hand",
    "gather": "gathering herbs: frame 1 bending forward, frame 2 pulling a plant from the ground, frame 3 holding the herb up, frame 4 placing it in a bundle or basket at the hip",
    "hunt": "hunting: frame 1 drawing a short bow, frame 2 bow fully drawn aiming right, frame 3 releasing the arrow with a small recoil, frame 4 lowering the bow and looking after the shot",
}
HEAD = "Use your image generation tool to make exactly ONE image. Do not run shell commands, do not read, write, save or copy any file.\n"
FMT = ("Draw an animation frame sheet of {who}. SAME character, outfit, palette and pixel-art style as the attached sprite (chunky retro pixel art, hard pixel edges, limited palette, black-brown outline), facing right. "
       "Action: {act}. Layout: a 2x2 grid of exactly four equal square cells (two on top, two below), reading left-to-right then top-to-bottom as frames 1-4, "
       "the character the same size in every cell with feet resting on the same baseline near the bottom of the cell, nothing crossing cell borders. "
       "Plain flat pure white background, no grid lines, no text, no shadow, no scenery.")


def snapshot():
    return set(GEN.glob("*/*.png")) if GEN.exists() else set()


def ref_png(hero: str) -> Path:
    REFTMP.mkdir(parents=True, exist_ok=True)
    out = REFTMP / f"{hero}.png"
    sheet = Image.open(ROOT / "assets" / "characters" / hero / "walk.png").convert("RGBA")
    fr = sheet.crop((0, 0, 128, 128)).resize((512, 512), Image.NEAREST)
    bg = Image.new("RGB", fr.size, (255, 255, 255))
    bg.paste(fr, mask=fr.getchannel("A"))
    bg.save(out)
    return out


def to_strip(raw: Path, dest: Path):
    """2x2 시안 → 흰 바탕을 지우고 128 프레임 4칸 가로 줄로"""
    im = Image.open(raw).convert("RGBA")
    w, h = im.size
    px = im.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if r > 238 and g > 238 and b > 238:
                px[x, y] = (255, 255, 255, 0)
    strip = Image.new("RGBA", (512, 128), (0, 0, 0, 0))
    for i in range(4):
        cx, cy = (i % 2) * (w // 2), (i // 2) * (h // 2)
        cell = im.crop((cx, cy, cx + w // 2, cy + h // 2))
        bbox = cell.getbbox()
        if bbox is None:
            continue
        cell = cell.crop(bbox)
        k = min(112 / cell.width, 116 / cell.height)
        cell = cell.resize((max(1, int(cell.width * k)), max(1, int(cell.height * k))), Image.NEAREST)
        strip.paste(cell, (i * 128 + (128 - cell.width) // 2, 124 - cell.height), cell)
    dest.parent.mkdir(parents=True, exist_ok=True)
    strip.save(dest)


def contact():
    rows = []
    for hero in HEROES:
        for act in ACTIONS:
            p = OUT / hero / f"{act}.png"
            if p.exists():
                rows.append((hero, act, p))
    if not rows:
        return
    sheet = Image.new("RGB", (512 * 2 + 20, 140 * ((len(rows) + 1) // 2)), (200, 190, 170))
    for i, (_, _, p) in enumerate(rows):
        im = Image.open(p)
        sheet.paste(im, ((i % 2) * 532, (i // 2) * 140 + 6), im)
    sheet.save(OUT / "_sheet.png")


def run(hero: str, act: str) -> bool:
    RAW.mkdir(parents=True, exist_ok=True)
    cmd = ["codex", "exec", "--skip-git-repo-check", "-m", MODEL, "-i", str(ref_png(hero)), "-"]
    prompt = HEAD + FMT.format(who=HEROES[hero], act=ACTIONS[act])
    for attempt in (1, 2):
        before = snapshot()
        t0 = time.time()
        subprocess.run(cmd, input=prompt, text=True, encoding="utf-8", timeout=600,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
        new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
        if new:
            raw = RAW / f"{hero}_{act}.png"
            shutil.copy(new[-1], raw)
            to_strip(raw, OUT / hero / f"{act}.png")
            print(f"ok {hero}/{act} {time.time() - t0:.0f}s", flush=True)
            return True
        print(f"x {hero}/{act} 시도{attempt} 실패 {time.time() - t0:.0f}s", flush=True)
    return False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    todo = []
    if a.ids:
        todo = [tuple(i.split(":")) for i in a.ids]
    elif a.all:
        todo = [(h, ac) for h in HEROES for ac in ACTIONS if not (OUT / h / f"{ac}.png").exists()]
    if a.list or not todo:
        for h in HEROES:
            print(h, [ac for ac in ACTIONS if (OUT / h / f"{ac}.png").exists()])
        return
    fails = 0
    for hero, act in todo:
        if run(hero, act):
            fails = 0
            contact()
        else:
            fails += 1
            if fails >= 2:
                print("연속 실패 2회 — 한도 소진으로 보고 중단", flush=True)
                break
    print("끝", flush=True)


if __name__ == "__main__":
    main()
