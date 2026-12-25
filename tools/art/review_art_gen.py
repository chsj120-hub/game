#!/usr/bin/env python3
"""2026-12-25 전체 점검 뒤 그림 주문 — Codex(ChatGPT 이미지)로 만든다. 주문서: tools/art/review_art_jobs.json
결과는 assets/_drafts/review_1225/<id>.png 에만 둔다(게임 폴더 반영은 review_art_install.py).

  python tools/art/review_art_gen.py --list            진행 상황
  python tools/art/review_art_gen.py --workers 3       없는 것을 위에서부터(동시에 3장)
  python tools/art/review_art_gen.py id1 id2           고른 것만(있어도 다시)
한도가 끝나면 멈추고 남은 목록을 찍는다. 다시 부르면 남은 것부터 이어 간다.
세션 번호(thread_id)로 제 그림을 찾으므로 여러 장을 동시에 돌려도 섞이지 않는다.
"""
import argparse
import json
import shutil
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GEN = Path.home() / ".codex" / "generated_images"
OUT = ROOT / "assets" / "_drafts" / "review_1225"
JOBS = ROOT / "tools" / "art" / "review_art_jobs.json"
MODEL = "gpt-6.2-sol"
HEAD = "Use your image generation tool to make exactly ONE image. Do not run shell commands, do not read, write, save or copy any file.\n"
stop = threading.Event()
QUOTA = ("usage limit", "rate limit", "quota", "too many requests", "limit reached")


def prompt_for(doc, job):
    st = doc["styles"][job.get("style", "scene")]
    refs = job.get("refs", [])
    note = (" ".join(f"Attached image {i + 1}: {r[1]}" for i, r in enumerate(refs)) + "\n") if refs else ""
    return HEAD + note + st + "\n" + job["prompt"] + "\n" + doc["tails"][job.get("kind", "scene")]


def make(doc, jid, job):
    if stop.is_set():
        return jid, "멈춤", 0
    out = OUT / f"{jid}.png"
    cmd = ["codex", "exec", "--skip-git-repo-check", "--json", "-m", MODEL]
    for r in job.get("refs", []):
        cmd += ["-i", str(ROOT / r[0])]
    cmd += ["-"]
    log = ""
    t0 = time.time()
    for _ in (1, 2):
        if stop.is_set():
            return jid, "멈춤", 0
        try:
            r = subprocess.run(cmd, input=prompt_for(doc, job), text=True, encoding="utf-8", errors="replace", timeout=600,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, shell=(sys.platform == "win32"))
        except subprocess.TimeoutExpired:
            log = "시간 초과"
            continue
        tid = ""
        for ln in r.stdout.splitlines():
            if '"thread.started"' in ln:
                try:
                    tid = json.loads(ln).get("thread_id", "")
                except ValueError:
                    pass
        pngs = sorted((GEN / tid).glob("*.png"), key=lambda p: p.stat().st_mtime) if tid and (GEN / tid).exists() else []
        if pngs:
            OUT.mkdir(parents=True, exist_ok=True)
            if out.exists():
                (OUT / "_old").mkdir(exist_ok=True)
                shutil.move(out, OUT / "_old" / f"{jid}_{int(time.time())}.png")
            shutil.copy(pngs[-1], out)
            return jid, "ok", time.time() - t0
        log = (r.stdout[-700:] + r.stderr[-500:])
        if any(q in log.lower() for q in QUOTA):
            stop.set()
            return jid, "한도: " + log[-400:], time.time() - t0
    return jid, "실패: " + log[-400:], time.time() - t0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--workers", type=int, default=3)
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    doc = json.loads(JOBS.read_text(encoding="utf-8"))
    jobs = doc["jobs"]
    todo = a.ids or [k for k in jobs if not (OUT / f"{k}.png").exists()]
    if a.list:
        print(f"전체 {len(jobs)} · 남은 것 {len(todo)}: {' '.join(todo)}")
        return
    if a.limit:
        todo = todo[:a.limit]
    ok = 0
    with ThreadPoolExecutor(a.workers) as ex:
        for jid, res, sec in ex.map(lambda j: make(doc, j, jobs[j]), todo):
            ok += res == "ok"
            print(f"{jid} {res} {sec:.0f}s", flush=True)
    left = [k for k in jobs if not (OUT / f"{k}.png").exists()]
    print(f"끝: 성공 {ok}/{len(todo)} · 전체 남은 것 {len(left)}{' (한도로 멈춤)' if stop.is_set() else ''}", flush=True)


if __name__ == "__main__":
    main()
