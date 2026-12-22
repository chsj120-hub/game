#!/usr/bin/env python3
"""자홍 배경 초상 원본 → 투명 배경으로 만들어 게임 초상 폴더에 넣는다. 덮어쓰기 전 원본은 _drafts/backup 에 복사.

  python tools/art/companion_portrait_install.py <원본.png> <동료id> [--out portraits|battle] [--height 1400]
"""
import argparse
import shutil
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]


def key_out(im):
    a = np.asarray(im.convert("RGB")).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # 자홍(255,0,255)과의 거리 + 자홍 계열 번짐
    d = np.sqrt((255 - r) ** 2 + g**2 + (255 - b) ** 2)
    magenta = (d < 120) | ((r > 150) & (b > 150) & (g < 110) & (abs(r - b) < 90))
    # 가장자리에서 이어진 자홍만 배경으로 본다(인물 안쪽 자홍 비슷한 색 보호)
    lab, n = ndimage.label(magenta)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(edge))
    strict = (d < 100) | ((r > 170) & (b > 170) & (g < 90))
    bg |= ndimage.binary_dilation(strict, iterations=1)
    alpha = np.where(bg, 0, 255).astype(np.uint8)
    alpha = ndimage.binary_opening(alpha > 0, iterations=1).astype(np.uint8) * 255
    out = np.dstack([a.clip(0, 255).astype(np.uint8), alpha])
    # 가장자리 자홍 번짐 제거: 알파 경계 1px 침식 후 색 보정
    edge_px = (alpha > 0) & ~ndimage.binary_erosion(alpha > 0, iterations=2)
    sub = (r > 170) & (b > 140) & (g < 140)
    out[edge_px & sub, 3] = 0
    return Image.fromarray(out, "RGBA")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("cid")
    ap.add_argument("--out", default="portraits", choices=["portraits", "battle"])
    ap.add_argument("--height", type=int, default=1400)
    a = ap.parse_args()
    im = key_out(Image.open(a.src))
    bbox = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    im = im.crop(bbox)
    w = round(im.width * a.height / im.height)
    im = im.resize((w, a.height), Image.LANCZOS)
    dst = ROOT / "assets" / "portraits" / ("battle" if a.out == "battle" else "") / f"{a.cid}.png"
    if dst.exists():
        bk = ROOT / "assets" / "_drafts" / "backup" / f"{dst.parent.name}_{dst.name}"
        bk.parent.mkdir(parents=True, exist_ok=True)
        if not bk.exists():
            shutil.copy(dst, bk)
    im.save(dst)
    print("saved", dst, im.size)


if __name__ == "__main__":
    main()
