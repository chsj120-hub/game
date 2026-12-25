#!/usr/bin/env python3
"""2026-12-25 공통 장소 그림(육지용)·동료 전투 그림·적 도트 주문 — Codex(ChatGPT 이미지). 주문서: common_art_jobs.json

  python tools/art/common_art_gen.py [--list] [--workers 3] [id ...]     그리기(없는 것만, 한도가 차면 멈춤)
  python tools/art/common_art_gen.py --install [id ...]                  확인한 그림을 게임 폴더에 넣기
결과 원본은 assets/_drafts/common_1225/. 그리는 방법은 review_art_gen.py 와 같다.
"""
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import review_art_gen as gen  # noqa: E402

gen.OUT = gen.ROOT / "assets" / "_drafts" / "common_1225"
gen.JOBS = Path(__file__).resolve().parent / "common_art_jobs.json"


def install(ids):
    import json
    from PIL import Image
    import pixel_gen
    import review_art_install as inst
    jobs = json.loads(gen.JOBS.read_text(encoding="utf-8"))["jobs"]
    a = gen.ROOT / "assets"
    for i in ids or jobs:
        src = gen.OUT / f"{i}.png"
        if not src.exists():
            print("없음", i)
            continue
        kind = jobs[i]["kind"]
        if kind == "place":
            inst.cover(Image.open(src).convert("RGB"), 1920, 1080).save(a / "scenes" / f"{i}.png")
        elif kind == "battle":
            inst.key_out(Image.open(src)).resize((1024, 1536), Image.LANCZOS).save(a / "portraits" / "battle" / f"{i[7:]}.png")
        else:
            shutil.copy(src, pixel_gen.SRC / f"{i}.png")
            pixel_gen.enemy_from_portrait(i)
        print("넣음", i)


if __name__ == "__main__":
    if "--install" in sys.argv:
        install([x for x in sys.argv[1:] if not x.startswith("--")])
    else:
        gen.main()