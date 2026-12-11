#!/usr/bin/env python3
"""대동여지도풍 지도 생성 — Codex(ChatGPT) 이미지 생성. 결과는 assets/_drafts/map_v2/all/ 에만.

  python tools/art/map_gen.py                 없는 것만 전부(권역 17 + 전국)
  python tools/art/map_gen.py map_02 overworld   고른 것만(있어도 다시)
화풍 기준: assets/_drafts/map_v2/rg/raw.png (사용자가 고른 경기 남부 시안)
Codex 는 파일을 못 쓰므로 ~/.codex/generated_images 의 새 PNG 를 이 스크립트가 가져온다.
"""
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "_drafts" / "map_v2" / "all"
ANCHOR = ROOT / "assets" / "_drafts" / "map_v2" / "rg" / "raw.png"
GEN = Path.home() / ".codex" / "generated_images"
IDS = [f"map_{i:02d}" for i in range(1, 18)] + ["overworld"]

PROMPT = """Use your image generation tool to make one image. Do not run any shell commands. Do not read, save or copy any file.

Two images are attached.
IMAGE 1 = the geography to redraw. IMAGE 2 = the art style to follow.
Take the geography ONLY from image 1: every coastline, island and river course in exactly the same position and shape, same framing, do not zoom, crop, mirror or add land. Do not copy any geography from image 2.
Copy the drawing style exactly from image 2: warm pale hanji paper plains, chains of illustrated peaks with ink outlines and flat green fill, golden rice field patches and small ink pine clusters, blue rivers with dark ink edges, soft blue-teal sea with simple traditional wave strokes. Old Korean woodblock exploration map (Daedongyeojido) for a cute adventure game.
Put mountain chains where image 1 shows dark rugged relief, and open paper where image 1 shows flat light land.
Remove straight artificial seawalls, dikes and reclamation lines; coasts must look natural.
Same aspect ratio as image 1. No text, no letters, no seals, no labels, no roads, no buildings, no icons, no markers, no compass, no border.
{extra}"""
EXTRA = {"map_16": "Trace the east coastline and the northern river very precisely: do not shift the shore or the river inland or outward by even a little.",
         "overworld": "This is the whole Korean peninsula: draw the mountains as continuous long ridge lines with small peaks. Fill the flat blurry rectangle in the top-left corner with natural mountain terrain."}


SEA_FROM_MASK = {"map_17"}


def source(mid: str) -> Image.Image:
    """원본을 Codex 가 내는 비율로 늘린 입력(권역 3:2, 전국 2:3)"""
    if mid == "overworld":
        src = Image.open(ROOT / "assets/maps/overworld.png").convert("RGB")
        c = Image.new("RGB", (1400, 2100), src.getpixel((60, 1800)))
        c.paste(src, (0, 50))
        return c.resize((1024, 1536), Image.LANCZOS)
    src = Image.open(ROOT / f"assets/maps/regions/{mid}.png").convert("RGB")
    if mid in SEA_FROM_MASK:  # 얕은 바다 띠를 땅으로 그리지 않게, 게임이 물로 보는 칸을 바다색으로
        mask = Image.open(ROOT / f"assets/maps/masks/{mid}_mask.png").convert("RGB").resize(src.size, Image.NEAREST)
        wet = mask.split()[0].point(lambda v: 255 if v <= 95 else 0)
        src.paste(Image.new("RGB", src.size, src.getpixel((20, 20))), (0, 0), wet)
    c = Image.new("RGB", (3840, 2560))
    c.paste(ImageOps.flip(src.crop((0, 0, 3840, 200))), (0, 0))
    c.paste(src, (0, 200))
    c.paste(ImageOps.flip(src.crop((0, 1960, 3840, 2160))), (0, 2360))
    return c.resize((1536, 1024), Image.LANCZOS)


def restore(mid: str, raw: Path) -> Image.Image:
    im = Image.open(raw).convert("RGB")
    if mid == "overworld":
        return im.resize((1400, 2100), Image.LANCZOS).crop((0, 50, 1400, 2050))
    return im.resize((3840, 2560), Image.LANCZOS).crop((0, 200, 3840, 2360))


def make(mid: str, codex: str) -> bool:
    inp = OUT / f"{mid}_input.png"
    source(mid).save(inp)
    start = time.time()
    r = subprocess.run([codex, "exec", "-i", str(inp), "-i", str(ANCHOR), "-o", str(OUT / f"{mid}_last.txt"), "-"],
                       input=PROMPT.format(extra=EXTRA.get(mid, "")), cwd=OUT, text=True, encoding="utf-8",
                       errors="replace", capture_output=True, timeout=900)
    new = [p for p in GEN.rglob("*.png") if p.stat().st_mtime > start]
    if not new:
        (OUT / f"{mid}_error.txt").write_text((r.stdout or "") + "\n" + (r.stderr or "")[-4000:], encoding="utf-8")
        return False
    raw = OUT / f"{mid}_raw.png"
    shutil.copy(max(new, key=lambda p: p.stat().st_mtime), raw)
    restore(mid, raw).save(OUT / f"{mid}.png")
    return True


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    codex = shutil.which("codex") or sys.exit("codex 가 없습니다")
    picked = sys.argv[1:]
    todo = picked or [m for m in IDS if not (OUT / f"{m}.png").exists()]
    fails = 0
    for i, mid in enumerate(todo, 1):
        t = time.time()
        try:
            ok = make(mid, codex)
        except Exception as e:  # 한 장 실패해도 다음 장
            ok = False
            print(e, flush=True)
        print(f"[{i}/{len(todo)}] {'OK  ' if ok else 'FAIL'} {mid} {time.time() - t:.0f}s", flush=True)
        fails = 0 if ok else fails + 1
        if fails >= 3:
            print("세 번 연속 실패 — 사용 한도일 수 있어 멈춥니다", flush=True)
            break
    print("MAPGEN_DONE", flush=True)


if __name__ == "__main__":
    main()
