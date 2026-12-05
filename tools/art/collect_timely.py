"""타임리(GPT-Image) 다운로드 정리: 받은 폴더의 새 p_OPENAI_IMAGE_*.png 를 assets/concept/timely/<이름>_vN.png 로 옮긴다.
사용: python tools/art/collect_timely.py <이름> [개수=2]
  · 이미 옮긴 파일은 다시 옮기지 않음(원본은 옮기므로 Downloads 에서 사라짐)
  · 가장 오래된 것부터 <이름>_v1, _v2 … (이미 있으면 다음 번호)
"""
import os
import shutil
import sys
from pathlib import Path

DL = Path(os.path.expanduser("~")) / "Downloads"
OUT = Path(__file__).resolve().parents[2] / "assets" / "concept" / "timely"


def many(names, per=2):
    """여러 인물을 한꺼번에: 받은 순서(오래된 것부터) 그대로 이름을 per 장씩 붙인다."""
    OUT.mkdir(parents=True, exist_ok=True)
    files = sorted(DL.glob("p_OPENAI_IMAGE_*.png"), key=lambda p: p.stat().st_mtime)
    if len(files) != len(names) * per:
        print(f"WARN 파일 {len(files)}장 / 기대 {len(names) * per}장 — 오래된 것부터 맞춤")
    i = 0
    for nm in names:
        for _ in range(per):
            if i >= len(files):
                return
            k = 1
            while (OUT / f"{nm}_v{k}.png").exists():
                k += 1
            shutil.move(str(files[i]), OUT / f"{nm}_v{k}.png")
            print("MOVED", f"{nm}_v{k}.png")
            i += 1


def main():
    if sys.argv[1] == "--many":
        return many(sys.argv[2].split(","))
    name = sys.argv[1]
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 2
    OUT.mkdir(parents=True, exist_ok=True)
    files = sorted(DL.glob("p_OPENAI_IMAGE_*.png"), key=lambda p: p.stat().st_mtime)[-n:]
    if len(files) < n:
        print(f"WARN 받은 파일 {len(files)}/{n}")
    k = 1
    for f in files:
        while (OUT / f"{name}_v{k}.png").exists():
            k += 1
        dst = OUT / f"{name}_v{k}.png"
        shutil.move(str(f), dst)
        print("MOVED", dst.name)


if __name__ == "__main__":
    main()
