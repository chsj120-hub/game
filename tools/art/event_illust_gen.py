#!/usr/bin/env python3
"""사건 삽화 64건을 Codex(ChatGPT 이미지)로 만든다. 목록: docs/archive/2026-12-정리/사건_삽화_ChatGPT_목록.md
결과는 assets/_drafts/event_chatgpt/<파일명>.png 에만(게임 폴더는 건드리지 않음).
  python tools/art/event_illust_gen.py              없는 것 전부
  python tools/art/event_illust_gen.py 1-8          번호 범위(없는 것만)
  python tools/art/event_illust_gen.py 3 ill_ev_x   고른 것만(있어도 다시)
Codex exec 는 파일을 못 쓰므로 ~/.codex/generated_images 의 새 PNG 를 가져온다.
"""
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GEN = Path.home() / ".codex" / "generated_images"
OUT = ROOT / "assets" / "_drafts" / "event_chatgpt"
LIST = ROOT / "docs" / "archive" / "2026-12-정리" / "사건_삽화_ChatGPT_목록.md"
MODEL = "gpt-6.2-sol"
HEAD = "Use your image generation tool to make exactly ONE image. Do not run shell commands, do not read, write, save or copy any file.\n"


def parse():
    text = LIST.read_text(encoding="utf-8")
    m = re.search(r"공통 지시문\(영어, 맨 앞에 붙임\): \*(.+?)\*\s*$", text, re.M)
    common = m.group(1).strip()
    rows = []
    for ln in text.splitlines():
        c = [x.strip() for x in ln.strip().strip("|").split("|")]
        if len(c) >= 5 and c[0].isdigit():
            rows.append({"n": int(c[0]), "file": c[1].strip("`"), "title": c[2], "region": c[3], "clue": c[4]})
    return common, rows


def prompt_for(common, r):
    return (HEAD + common + "\nScene to paint (Korean game quest, adapt it into ONE dramatic, easily readable story moment with 2-4 characters at most; "
            "pick the most iconic visual of the story, with a recognisable setting and props): "
            f"title \"{r['title']}\", region {r['region']}. Context hint: {r['clue']}\n"
            "Full-bleed 16:9 landscape, no border.")


def snapshot():
    return {p for p in GEN.glob("*/*.png")} if GEN.exists() else set()


def make(prompt, out):
    before = snapshot()
    t0 = time.time()
    subprocess.run(["codex", "exec", "--skip-git-repo-check", "-m", MODEL, "-"], input=prompt, text=True, encoding="utf-8", timeout=600,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
    new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
    if not new:
        print(f"x {out.stem} 실패 {time.time() - t0:.0f}s", flush=True)
        return False
    out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy(new[-1], out)
    print(f"ok {out.stem} {time.time() - t0:.0f}s", flush=True)
    return True


def main():
    common, rows = parse()
    nums, names, force = set(), set(), False
    for a in sys.argv[1:]:
        if re.fullmatch(r"\d+-\d+", a):
            lo, hi = map(int, a.split("-"))
            nums |= set(range(lo, hi + 1))
        elif a.isdigit():
            nums.add(int(a)); force = True
        else:
            names.add(a); force = True
    ok = fail = 0
    for r in rows:
        out = OUT / r["file"]
        if nums and r["n"] not in nums and not (names and r["file"].removesuffix(".png") in names):
            continue
        if names and not nums and r["file"].removesuffix(".png") not in names:
            continue
        if out.exists() and not force:
            continue
        if make(prompt_for(common, r), out) or make(prompt_for(common, r), out):
            ok += 1
        else:
            fail += 1
    print(f"끝: 성공 {ok} · 실패 {fail}", flush=True)


if __name__ == "__main__":
    main()
