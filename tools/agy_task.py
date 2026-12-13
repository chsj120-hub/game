#!/usr/bin/env python3
"""안티그래비티 CLI(agy)의 제미나이에게 일 맡기기 — 답은 파일로만 받는다. docs/AI_역할분담_지침.md 2-2

  python tools/agy_task.py check                     남은 한도만 본다(토큰 안 씀)
  python tools/agy_task.py ask 요청.md --out data_src/story/ai_drafts/_gemini_x.txt [--model ID]

요청.md 에는 할 일·읽을 파일 경로·답 형식을 모두 적는다. agy 는 이 대화를 모른다.
호출 한 번에 기본 3만 토큰쯤 들므로 작은 일은 맡기지 않는다. 요청과 읽는 파일은 구글로 전송된다.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MODEL = "gemini-4-carbon-medium"
NO_WRITE = ("data", "scripts", "assets", "scenes")  # 게임이 직접 읽는 곳에는 초안을 쓰지 않는다
HEAD = ("파일은 파일 보기 도구로만 읽어라. 터미널 명령은 실행할 수 없으니 시도하지 마라. "
        "파일을 만들거나 고치지 말고, 결과만 답으로 내라.\n\n")


def find_agy():
    exe = shutil.which("agy")
    if exe:
        return exe
    base = Path(os.environ.get("LOCALAPPDATA", "")) / "Microsoft" / "WinGet" / "Packages"
    for p in base.glob("Google.AntigravityCLI*/agy.exe"):
        return str(p)
    sys.exit("agy 없음: winget install Google.AntigravityCLI 후 터미널에서 agy 로 로그인")


def run(args, timeout):
    return subprocess.run([find_agy(), *args], cwd=ROOT, capture_output=True, text=True, stdin=subprocess.DEVNULL,
                          encoding="utf-8", errors="replace", timeout=timeout)


def gemini_quota():
    """(남은 비율 0~100 또는 None, 원문)"""
    out = run(["usage"], 120).stdout
    for line in out.splitlines():
        if line.startswith("Gemini") and "Weekly" in line:
            for tok in line.split():
                if tok.endswith("%"):
                    return int(tok[:-1]), out
    return None, out


def cmd_ask(a):
    out = (ROOT / a.out).resolve()
    if not out.is_relative_to(ROOT) or out.relative_to(ROOT).parts[0] in NO_WRITE:
        sys.exit(f"--out 은 프로젝트 안, {', '.join(NO_WRITE)} 밖이어야 합니다: {a.out}")
    left, text = gemini_quota()
    if left == 0:
        sys.exit("제미나이 주간 한도 0% — 호출하지 않았습니다.\n" + text)
    prompt = HEAD + Path(a.prompt).read_text(encoding="utf-8")
    if len(prompt) > 20000:
        sys.exit("요청이 2만 자를 넘습니다. 긴 자료는 파일 경로로 적으세요.")
    r = run(["-p", prompt, "--model", a.model, "--mode", "plan", "--output-format", "json", "--print-timeout", "20m"], 1500)
    try:
        j = json.loads(r.stdout[r.stdout.index("{"):])
    except ValueError:
        sys.exit("agy 답을 읽지 못함: " + (r.stderr or r.stdout)[-600:])
    if j.get("status") != "SUCCESS" or not j.get("response", "").strip():  # 실패해도 종료 코드는 0 일 수 있다
        sys.exit(f"agy 실패: {j.get('error') or r.stderr[-600:]}")
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(j["response"], encoding="utf-8")
    denied = [d.get("display_name") for d in j.get("denied_actions", [])]
    print(f"저장 {out.relative_to(ROOT)} · {len(j['response'])}자 · 토큰 {j.get('usage', {}).get('total_tokens')}"
          + (f" · 거부된 동작 {denied} (답이 덜 됐는지 확인)" if denied else "")
          + f" · conversation {j.get('conversation_id')}")


def main():
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("check")
    q = sub.add_parser("ask")
    q.add_argument("prompt")
    q.add_argument("--out", required=True)
    q.add_argument("--model", default=MODEL)
    a = p.parse_args()
    if a.cmd == "check":
        print(gemini_quota()[1])
    else:
        cmd_ask(a)


if __name__ == "__main__":
    main()
