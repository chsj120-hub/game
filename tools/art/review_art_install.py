#!/usr/bin/env python3
"""2026-12-25 전체 점검 그림을 게임 폴더에 넣는다. 원본은 assets/_drafts/review_1225, 주문서는 review_art_jobs.json.

  python tools/art/review_art_install.py --list      넣을 것·아직 없는 것
  python tools/art/review_art_install.py             전부 넣기(다시 돌려도 결과가 같다)
  python tools/art/review_art_install.py id1 id2     고른 것만
덮어쓰는 그림은 처음 한 번 assets/_drafts/backup/review_1225/ 에 원래 파일을 복사해 둔다.
장면 → illust/ 1920x1080, 인물 → portraits/ 높이 1400(배경 투명), cp_·en_ 초상 → 640x800.
"""
import argparse
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from companion_portrait_install import key_out  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
A = ROOT / "assets"
SRC = A / "_drafts" / "review_1225"
BAK = A / "_drafts" / "backup" / "review_1225"
JOBS = ROOT / "tools" / "art" / "review_art_jobs.json"


def keep(p):
    """덮어쓰기 전 원본 보관(이미 보관했으면 그대로 둔다)"""
    b = BAK / p.relative_to(A)
    if p.exists() and not b.exists():
        b.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(p, b)


def cover(im, w, h, cx=0.5, top=0.5):
    """비율을 지켜 가득 채워 자르기"""
    s = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    x, y = round((im.width - w) * cx), round((im.height - h) * top)
    return im.crop((x, y, x + w, y + h))


def cut(im):
    im = key_out(im)
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox())


def dest(jid, job):
    if job.get("dir"):  # 표정 초상 등 넣을 폴더를 따로 적은 것(예: portraits/expr)
        return A / job["dir"] / f"{jid}.png"
    if jid.startswith(("npc_", "cp_", "en_")):
        return A / "portraits" / f"{jid}.png"
    return A / "illust" / f"{jid}.png"


def build(jid, job):
    im = Image.open(SRC / f"{jid}.png")
    if jid.startswith("en_"):
        return cover(im.convert("RGB"), 640, 800, job.get("cx", 0.5))
    if jid.startswith("npc_"):
        im = cut(im)
        return im.resize((round(im.width * 1400 / im.height), 1400), Image.LANCZOS)
    if jid.startswith("cp_"):  # 동료 초상은 윗몸만(다른 동료와 같은 크기)
        im = cut(im)
        w = round(im.height * job.get("bust", 0.56) * 0.8)
        x = max(0, min(im.width - w, round(im.width * job.get("cx", 0.5) - w / 2)))
        return im.crop((x, 0, x + w, round(w / 0.8))).resize((640, 800), Image.LANCZOS)
    return cover(im.convert("RGB"), 1920, 1080)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    jobs = json.loads(JOBS.read_text(encoding="utf-8"))["jobs"]
    ids = a.ids or list(jobs)
    miss = [i for i in ids if not (SRC / f"{i}.png").exists()]
    if a.list:
        print(f"그림 {len(ids)} · 아직 없는 것 {len(miss)}: {' '.join(miss)}")
        return
    n = 0
    for i in ids:
        if i in miss:
            continue
        d = dest(i, jobs[i])
        keep(d)
        build(i, jobs[i]).save(d)
        n += 1
    print(f"넣음 {n} · 없음 {len(miss)} {' '.join(miss)}")


if __name__ == "__main__":
    main()
