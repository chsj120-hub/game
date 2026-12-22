#!/usr/bin/env python3
"""boss_art.py 결과를 게임 규격으로: 컷인 1920x1080 RGB, 초상은 마젠타 투명화 + 가장자리 정리 후 높이 1400.
  python tools/art/boss_cut.py <원본폴더> [보스id ...]   (assets/scenes/boss, assets/portraits/boss 에 저장, 이미 있으면 건너뜀)"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2] / "assets"
IDS = ["en_samhan_imperial_dragon", "en_boss_ganghwa_haerin", "en_boss_baekdu_cheongryong", "en_boss_jeju_seolmundae"]


def cutin(src, dst):
    im = Image.open(src).convert("RGB")
    w, h = im.size
    tw, th = (w, round(w * 9 / 16)) if w * 9 / 16 <= h else (round(h * 16 / 9), h)
    l, t = (w - tw) // 2, (h - th) // 2
    im.crop((l, t, l + tw, t + th)).resize((1920, 1080), Image.LANCZOS).save(dst)


def portrait(src, dst):
    a = np.asarray(Image.open(src).convert("RGBA")).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    key = (r > 150) & (b > 150) & ((r + b) / 2 - g > 70)
    a[..., 3] = np.where(key, 0, 255)
    # 마젠타 번짐 제거: 경계 픽셀의 색을 안쪽으로 당김
    edge = (~key) & (r > 120) & (b > 120) & ((r + b) / 2 - g > 40)
    a[..., 0] = np.where(edge, np.minimum(r, g + 40), r)
    a[..., 2] = np.where(edge, np.minimum(b, g + 40), b)
    im = Image.fromarray(a.astype(np.uint8), "RGBA")
    bb = im.getbbox()
    im = im.crop(bb)
    s = 1400 / im.height
    im.resize((max(1, round(im.width * s)), 1400), Image.LANCZOS).save(dst)


if __name__ == "__main__":
    raw = Path(sys.argv[1])
    for i in sys.argv[2:] or IDS:
        c, p = raw / f"{i}_cutin.png", raw / f"{i}_art.png"
        if c.exists():
            cutin(c, ROOT / "scenes/boss" / f"{i}.png")
        if p.exists():
            portrait(p, ROOT / "portraits/boss" / f"{i}.png")
        print(i, c.exists(), p.exists())
