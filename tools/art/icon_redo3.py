#!/usr/bin/env python3
"""아이콘 재제작 3차 — docs/아이콘_재제작_의뢰/05_회신_3차.csv 의 영어 주제를 FLUX.2 Klein(로컬 ComfyUI)으로 그린다.

결과는 assets/_drafts/icon3/<분류>/<id>.png (128x128 투명). 게임 폴더는 건드리지 않는다(사용자가 보고 고른 뒤 따로 설치).
  python tools/art/icon_redo3.py --status
  python tools/art/icon_redo3.py --test 2                 분류마다 2장씩 시험
  python tools/art/icon_redo3.py --cats accessory weapon  일부 분류만 전부
  python tools/art/icon_redo3.py --ids eq_her_127 fr_tteokguk
이미 있는 파일은 건너뜀. --redo 로 다시 그림(시드 바꾸려면 --seed-add N).
"""
import argparse
import csv
import hashlib
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from klein_fill import KIND, STYLE, finish, g_klein  # noqa: E402
from comfy_batch import Comfy  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "docs" / "아이콘_재제작_의뢰" / "05_회신_3차.csv"
OUT = ROOT / "assets" / "_drafts" / "icon3"
EXTRA = " Korean Joseon-era traditional design, not Japanese, not Chinese. Single object centered, plain flat white background, no ground shadow, no text, no letters."


def load():
    rows = []
    with SRC.open(encoding="utf-8-sig") as fh:
        for r in csv.DictReader(fh):
            s = r["새_영어_주제"].strip()
            if s:
                rows.append((r["대상_id"], r["분류"], s))
    return rows


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--status", action="store_true")
    ap.add_argument("--test", type=int, default=0)
    ap.add_argument("--cats", nargs="*")
    ap.add_argument("--ids", nargs="*")
    ap.add_argument("--redo", action="store_true")
    ap.add_argument("--seed-add", type=int, default=0)
    ap.add_argument("--limit", type=int, default=0)
    a = ap.parse_args()
    rows = load()
    if a.cats:
        rows = [r for r in rows if r[1] in a.cats]
    if a.ids:
        rows = [r for r in rows if r[0] in a.ids]
    if a.test:
        seen, pick = {}, []
        for r in rows:
            if seen.get(r[1], 0) < a.test:
                seen[r[1]] = seen.get(r[1], 0) + 1
                pick.append(r)
        rows = pick
    todo = [r for r in rows if a.redo or not (OUT / r[1] / f"{r[0]}.png").exists()]
    if a.limit:
        todo = todo[:a.limit]
    if a.status:
        from collections import Counter
        print("전체", len(rows), "· 남음", len(todo), dict(Counter(r[1] for r in todo)))
        return
    c = Comfy("http://127.0.0.1:8188")
    (w, h), _, rmbg = KIND["icon"]
    t_all, ok, fail = time.time(), 0, 0
    for i, (iid, cat, subj) in enumerate(todo, 1):
        out = OUT / cat / f"{iid}.png"
        seed = int(hashlib.md5(iid.encode()).hexdigest()[:8], 16) + a.seed_add
        prompt = subj[0].upper() + subj[1:] + ". " + STYLE["icon"] + EXTRA
        t = time.time()
        try:
            raw = c.run(g_klein(prompt, w, h, seed, rmbg))
            finish(raw, "icon", out)
            ok += 1
            msg = f"✓ {cat:<10} {iid}  {time.time() - t:.0f}s"
        except Exception as e:
            fail += 1
            msg = f"✗ {cat:<10} {iid}  {e}"[:250]
        print(f"[{i}/{len(todo)}] {msg}", flush=True)
    print(f"끝: 성공 {ok} · 실패 {fail} · {(time.time() - t_all) / 60:.0f}분 → {OUT}")


if __name__ == "__main__":
    main()
