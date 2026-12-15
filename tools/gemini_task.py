#!/usr/bin/env python3
"""Gemini CLI 에 일 맡기기 — 결과는 파일로만 받는다(Claude 토큰 절약). docs/AI_역할분담_지침.md

  python tools/gemini_task.py dialogue sc_jeju_mandeok --chapter 2      시나리오 장 대사: pack → Gemini → paste(초안)
  python tools/gemini_task.py dialogue q_lore_n001                      퀘스트 서사
  python tools/gemini_task.py ask "조선 후기 역참 구조 고증" --out docs/고증/역참.md [--files a.json b.md]
  python tools/gemini_task.py check                                     로그인·연결 확인

dialogue 다음 단계(Claude 또는 사람): python tools/ollama_dialogue.py show/accept <id> → python tools/run_pipeline.py --fast
처음 한 번: 터미널에서 `gemini` 실행 → Login with Google.
"""
import argparse
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DRAFTS = ROOT / "data_src" / "story" / "ai_drafts"
MODEL = "gemini-2.5-pro"


def gemini(prompt, stdin_text="", model=MODEL, timeout=1800):
    exe = shutil.which("gemini") or shutil.which("gemini.cmd")
    if not exe:
        sys.exit("gemini CLI 없음: npm install -g @google/gemini-cli")
    t = time.time()
    r = subprocess.run([exe, "-m", model, "-p", prompt], input=stdin_text, capture_output=True,
                       text=True, encoding="utf-8", errors="replace", timeout=timeout, cwd=ROOT)
    if r.returncode != 0 or not r.stdout.strip():
        sys.exit(f"Gemini 실패(rc={r.returncode}): {(r.stderr or r.stdout)[-600:]}")
    return r.stdout, time.time() - t


def py(*args):
    return subprocess.run([sys.executable, "-X", "utf8", *args], cwd=ROOT, capture_output=True, text=True,
                          encoding="utf-8", errors="replace")


def cmd_dialogue(a):
    pk = ["tools/ai_pack.py", "pack", a.id] + (["--chapter", str(a.chapter)] if a.chapter else [])
    r = py(*pk)
    if r.returncode:
        sys.exit(r.stdout + r.stderr)
    pfile = DRAFTS / f"{a.id}{'_ch' + str(a.chapter) if a.chapter else ''}_prompt.md"
    out, sec = gemini("아래 입력의 지침·자료·할 일대로, 요구한 JSON 코드 블록 하나만 출력하라. 설명 금지.",
                      pfile.read_text(encoding="utf-8"), a.model)
    raw = DRAFTS / f"_gemini_{a.id}{'_ch' + str(a.chapter) if a.chapter else ''}.txt"
    raw.write_text(out, encoding="utf-8")
    ps = ["tools/ai_pack.py", "paste", a.id, "--file", str(raw)] + (["--merge"] if a.chapter else [])
    r = py(*ps)
    print(f"Gemini {sec:.0f}s · 원문 {raw.relative_to(ROOT)}")
    print((r.stdout + r.stderr).strip()[-800:])
    print(f"다음: python tools/ollama_dialogue.py show {a.id}  →  accept {a.id}  →  run_pipeline.py --fast")


def cmd_ask(a):
    stdin = ""
    for f in a.files or []:
        fp = (ROOT / f).resolve()
        if not fp.is_relative_to(ROOT):
            sys.exit(f"참고 파일은 저장소 내부여야 합니다: {f}")
        stdin += f"\n\n===== {f} =====\n" + fp.read_text(encoding="utf-8")
    out, sec = gemini(a.question + "\n한국어로, 근거와 함께 간결하게. 마크다운.", stdin, a.model)
    p = (ROOT / a.out).resolve()
    if not p.is_relative_to(ROOT):
        sys.exit(f"출력 경로는 저장소 내부여야 합니다: {a.out}")
    for blocked in ("data", "scripts", ".git"):
        bdir = ROOT / blocked
        if p == bdir or bdir in p.parents:
            sys.exit(f"{blocked}/ 에는 직접 쓰지 않습니다.")
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(out, encoding="utf-8")
    print(f"Gemini {sec:.0f}s → {a.out} ({len(out.splitlines())}줄)")


def cmd_check(a):
    out, sec = gemini("Reply with just OK", "", a.model, timeout=180)
    print(f"연결 OK ({a.model}, {sec:.0f}s): {out.strip()[:40]}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--model", default=MODEL)
    sub = ap.add_subparsers(dest="cmd", required=True)
    d = sub.add_parser("dialogue")
    d.add_argument("id")
    d.add_argument("--chapter", type=int)
    k = sub.add_parser("ask")
    k.add_argument("question")
    k.add_argument("--out", required=True)
    k.add_argument("--files", nargs="*")
    sub.add_parser("check")
    a = ap.parse_args()
    {"dialogue": cmd_dialogue, "ask": cmd_ask, "check": cmd_check}[a.cmd](a)


if __name__ == "__main__":
    main()
