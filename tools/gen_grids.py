#!/usr/bin/env python3
"""지형 마스크(assets/maps/masks/map_nn_mask.png) → 자유 이동 16px 격자(data/grids/MAP_nn.bin) 사전 생성.

왜: FreePath 가 게임 안에서 셀 중심 1픽셀만 읽으면 16px 보다 가는 강을 땅으로 봐서(전 권역 강 칸의 ~42%)
    나루를 거치지 않고 강을 건널 수 있었다. 여기서는 셀 16×16 픽셀 전체를 보고 판정한다.
    (게임 진입 시 32,400회 get_pixel 동기 스캔도 없앰 — CLAUDE_FIX_PLAN 2단계 렌더링·메모리 2번)

셀 판정(우선순위):
  ① 여울(R 32–95 · B≥128) 픽셀이 MIN_PX 이상 → 여울(2)
  ② 강(R 32–95 · B<128) 픽셀이 MIN_PX 이상 → 강(1)
  ③ 그 밖에는 셀 중심 픽셀: R<32 통행불가(0) · 96–191 산악(3) · 192+ 평지(4)
출력: 헤더 b"KMG1" + uint16 w + uint16 h + w*h 바이트(행 우선)
사용: python tools/gen_grids.py [--regions MAP_01,MAP_02]   (Pillow·numpy 필요)
"""
import argparse
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data" / "grids"
CELL = 16
MIN_PX = 3  # 경계 안티에일리어스 1~2픽셀은 무시


def build(mask_path: Path, map_w: int, map_h: int) -> tuple[int, int, bytes]:
    im = np.asarray(Image.open(mask_path).convert("RGB"))
    ih, iw, _ = im.shape
    w, h = map_w // CELL, map_h // CELL
    cs_x, cs_y = iw / w, ih / h
    r = im[..., 0].astype(np.int16)
    b = im[..., 2].astype(np.int16)
    water = (r >= 32) & (r < 96)
    ford = water & (b >= 128)
    river = water & (b < 128)
    out = np.zeros((h, w), dtype=np.uint8)
    for y in range(h):
        y0, y1 = int(y * cs_y), int((y + 1) * cs_y)
        cy = min(ih - 1, int((y + 0.5) * cs_y))
        for x in range(w):
            x0, x1 = int(x * cs_x), int((x + 1) * cs_x)
            if ford[y0:y1, x0:x1].sum() >= MIN_PX:
                out[y, x] = 2
                continue
            if river[y0:y1, x0:x1].sum() >= MIN_PX:
                out[y, x] = 1
                continue
            cr = int(r[cy, min(iw - 1, int((x + 0.5) * cs_x))])
            out[y, x] = 0 if cr < 32 else (1 if cr < 96 else (3 if cr < 192 else 4))
    return w, h, out.tobytes()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--regions", default="")
    a = ap.parse_args()
    doc = json.loads((ROOT / "data" / "regions.json").read_text(encoding="utf-8"))
    mw, mh = doc.get("map_size", [3840, 2160])
    want = {s for s in a.regions.split(",") if s}
    OUT.mkdir(parents=True, exist_ok=True)
    for reg in doc["regions"]:
        rid = reg["id"]
        if want and rid not in want:
            continue
        mp = str(reg.get("mask_texture", "")).replace("res://", "")
        if not mp or not (ROOT / mp).exists():
            print(f"{rid}: 마스크 없음 — 건너뜀")
            continue
        w, h, data = build(ROOT / mp, int(mw), int(mh))
        (OUT / f"{rid}.bin").write_bytes(b"KMG1" + struct.pack("<HH", w, h) + data)
        cnt = [data.count(bytes([k])) for k in range(5)]
        print(f"{rid}: {w}×{h} 불가 {cnt[0]} · 강 {cnt[1]} · 여울 {cnt[2]} · 산 {cnt[3]} · 평지 {cnt[4]}")


if __name__ == "__main__":
    main()
