#!/usr/bin/env python3
"""전투 초상 한복 시안 25장을 게임에 설치: 흰 바탕을 지워 투명하게 만들고 assets/portraits/battle/ 에 넣는다.
원본은 assets/_drafts/backup/battle_before_hanbok/ 에 먼저 복사해 둔다(덮어쓰기 전 백업 규칙).

  python tools/art/battle_install.py            25장 전부
  python tools/art/battle_install.py cp_c04     골라서
"""
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "_drafts" / "battle_npc_gpt" / "battle"
DST = ROOT / "assets" / "portraits" / "battle"
BAK = ROOT / "assets" / "_drafts" / "backup" / "battle_before_hanbok"


def cut(path: Path) -> Image.Image:
    im = Image.open(path).convert("RGB")
    a = np.asarray(im).astype(np.int16)
    near_white = (a.min(axis=2) > 226) & ((a.max(axis=2) - a.min(axis=2)) < 22)
    lab, n = ndimage.label(near_white)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    alpha = Image.fromarray(np.where(bg, 0, 255).astype(np.uint8))
    alpha = alpha.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.2))
    out = im.convert("RGBA")
    out.putalpha(alpha)
    return out


def main():
    ids = sys.argv[1:] or sorted(p.stem for p in SRC.glob("*.png"))
    BAK.mkdir(parents=True, exist_ok=True)
    for i in ids:
        old = DST / f"{i}.png"
        if old.exists() and not (BAK / f"{i}.png").exists():
            shutil.copy(old, BAK / f"{i}.png")
        cut(SRC / f"{i}.png").save(old)
        print("설치", i, flush=True)


if __name__ == "__main__":
    main()
