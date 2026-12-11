#!/usr/bin/env python3
"""assets/_drafts/map_v2/all/ 의 새 지도를 게임 경로에 넣는다(256색으로 줄여 용량 유지). 원본은 git 에 있음."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/_drafts/map_v2/all"
jobs = [(SRC / f"map_{i:02d}.png", ROOT / f"assets/maps/regions/map_{i:02d}.png") for i in range(1, 18)]
jobs.append((SRC / "overworld.png", ROOT / "assets/maps/overworld.png"))

for src, dst in jobs:
    new = Image.open(src).convert("RGB")
    size = Image.open(dst).size
    assert new.size == size, f"{src.name}: 크기 {new.size} != {size}"
    new.quantize(256, method=Image.MEDIANCUT, dither=Image.FLOYDSTEINBERG).save(dst, optimize=True)
    print(dst.name, dst.stat().st_size // 1024, "KB")
