#!/usr/bin/env python3
"""길 그림 중 컴피가 밋밋했던 종류를 Codex(ChatGPT 이미지)로 다시 만든다.
결과: assets/_drafts/road_gpt/<종류>_<번호>.png (1920x720, 윗부분 투명, 좌우 이음매 처리). 게임 폴더는 건드리지 않음.
  python tools/art/road_gpt_gen.py highway dirt sea      종류별로(기본 2장씩)
  python tools/art/road_gpt_gen.py --count 3 sea
참조: 원래 길 그림(assets/parallax/map_02/ground.png)을 흰 바탕에 얹은 띠 + 이미 채택한 컴피 길 1장(화풍 기준)
"""
import argparse
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
ROOT = Path(__file__).resolve().parents[2]
GEN = Path.home() / ".codex" / "generated_images"
OUT = ROOT / "assets" / "_drafts" / "road_gpt"
GROUND = ROOT / "assets" / "parallax" / "map_02" / "ground.png"
STYLE_REF = ROOT / "assets" / "parallax" / "road" / "grass_1.png"
MODEL = "gpt-6.2-sol"
W, H = 1920, 720
LINE_Y = 575
BAND = 256            # 띠 높이(게임 좌표 464~720)
BAND_Y = 464

HEAD = ("Use your image generation tool to make exactly ONE image. Do not run shell commands, do not read, write, save or copy any file.\n"
        "Two reference images are attached: both are pixel-art side-scrolling game ground strips on a white background. "
        "Make a NEW ground strip of the same kind: crisp chunky pixel art, bright saturated colors, a flat horizontal ground band whose top edge is "
        "a straight horizontal line with grass or small details growing up from it, the band fills the bottom half of the image and everything above it is PURE WHITE (#FFFFFF), "
        "no sky, no characters, no text, no frame. The band must be seamless-friendly: the far left and far right 10 percent are plain smooth ground with no decoration. "
        "Rich detail inside the band (texture, small stones, ruts, shading) so it does not look flat. Korean Joseon countryside, not Japanese, not Chinese.\n")
KINDS = {
    "highway": "Subject: a wide, well-packed light tan official highway (gwandoro) seen from the side: visible cart wheel ruts and hoof prints in the packed earth, small gray stone milestones, a few worn flat stones, short dry grass tufts and tiny wildflowers on the top line, subtle darker edge strips on both sides of the road surface.",
    "dirt": "Subject: an ordinary warm brown country dirt road seen from the side: layered earth tones with pebbles, small cracks, scattered dry straw, dry yellow grass tufts and a few dandelion-like weeds on the top line, a few darker soil patches for depth.",
    "sea": "Subject: a seaside coastal path seen from the side: pale beige sand mixed with wet darker sand patches, scattered white and gray pebbles, small seashells, bits of dried seaweed, beach grass tufts and a few tiny pink sea-bindweed flowers on the top line, ripples of sand.",
}


def snapshot():
    return {p for p in GEN.glob("*/*.png")} if GEN.exists() else set()


def make_ref(tmp):
    g = Image.open(GROUND).convert("RGBA")
    bg = Image.new("RGBA", g.size, (255, 255, 255, 255))
    bg.alpha_composite(g)
    bg.convert("RGB").crop((0, BAND_Y, W, H)).save(tmp)
    s = Image.open(STYLE_REF).convert("RGBA")
    bg = Image.new("RGBA", s.size, (255, 255, 255, 255))
    bg.alpha_composite(s)
    bg.convert("RGB").crop((0, BAND_Y, W, H)).save(tmp.with_name("_style.png"))


def finish(src, rise=8):
    im = Image.open(src).convert("RGB")
    im = im.resize((W, round(im.height * W / im.width)), Image.LANCZOS)
    a = np.asarray(im).astype(np.int16)
    nonwhite = (a.min(axis=2) < 235).mean(axis=1)
    rows = np.where(nonwhite > 0.5)[0]
    top = int(rows[0]) if len(rows) else im.height // 2
    # 띠: 윗선 약간 위부터 BAND 높이만큼(모자라면 마지막 줄 늘림)
    lead = LINE_Y - BAND_Y - rise   # 띠 안에서 윗선이 놓일 줄(위쪽은 흰 바탕)
    canvas = Image.new("RGB", (W, BAND), (255, 255, 255))
    src_top = top - lead
    crop = im.crop((0, max(0, src_top), W, min(im.height, src_top + BAND)))
    canvas.paste(crop, (0, max(0, -src_top)))
    if crop.height + max(0, -src_top) < BAND:   # 모자란 아래쪽은 마지막 줄을 늘려 채움
        h0 = crop.height + max(0, -src_top)
        canvas.paste(crop.crop((0, crop.height - 1, W, crop.height)).resize((W, BAND - h0)), (0, h0))
    band = canvas
    a = np.asarray(band).astype(np.float32)
    s = W // 10
    for k in range(s):
        w = 1 - k / s
        sym = (a[:, k] + a[:, W - 1 - k]) / 2
        a[:, k] = a[:, k] * (1 - w) + sym * w
        a[:, W - 1 - k] = a[:, W - 1 - k] * (1 - w) + sym * w
    rgb = np.clip(a, 0, 255).astype(np.uint8)
    white = rgb.min(axis=2) > 245
    alpha = np.where(white, 0, 255).astype(np.uint8)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.paste(Image.fromarray(np.dstack([rgb, alpha]), "RGBA"), (0, BAND_Y))
    return out


def codex(prompt, refs):
    before = snapshot()
    cmd = ["codex", "exec", "--skip-git-repo-check", "-m", MODEL]
    for r in refs:
        cmd += ["-i", str(r)]
    cmd.append("-")
    subprocess.run(cmd, input=prompt, text=True, encoding="utf-8", timeout=600,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
    new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
    return new[-1] if new else None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("kinds", nargs="+")
    ap.add_argument("--count", type=int, default=2)
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = OUT / "_ref.png"
    make_ref(tmp)
    for k in a.kinds:
        for n in range(1, a.count + 1):
            t0 = time.time()
            raw = None
            for _ in range(2):
                raw = codex(HEAD + KINDS[k], [tmp, tmp.with_name("_style.png")])
                if raw:
                    break
            if not raw:
                print("x", k, n, flush=True)
                continue
            shutil.copy(raw, OUT / f"{k}_{n}_raw.png")
            finish(raw).save(OUT / f"{k}_{n}.png")
            print("ok", k, n, f"{time.time() - t0:.0f}s", flush=True)


if __name__ == "__main__":
    main()
