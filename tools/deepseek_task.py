#!/usr/bin/env python3
"""DeepSeek 에 일 맡기기 — 결과는 파일로만 받는다. docs/검토/DeepSeek_워커_검토.md

  python tools/deepseek_task.py check                                   키·연결·잔액 확인
  python tools/deepseek_task.py ask 요청.md --out _drafts/deepseek/a.py [--ref 참고파일 ...] [--pro]

키는 환경변수 DEEPSEEK_API_KEY (사용자가 직접 설정, 파일에 적지 않는다).
요청과 참고 파일 내용은 DeepSeek 서버로 전송된다. 키·개인정보가 든 파일은 --ref 에 넣지 않는다.
"""
import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

API = "https://api.deepseek.com"
ROOT = Path(__file__).resolve().parents[1]


def api_key():
    key = os.environ.get("DEEPSEEK_API_KEY", "")
    if not key and sys.platform == "win32":  # 설정 직후라 이 프로세스에 아직 안 넘어온 경우
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
                key = winreg.QueryValueEx(k, "DEEPSEEK_API_KEY")[0]
        except OSError:
            pass
    if not key:
        sys.exit("DEEPSEEK_API_KEY 가 없습니다. 환경변수로 설정한 뒤 다시 실행하세요.")
    return key.strip()


def call(path, body=None):
    req = urllib.request.Request(API + path, data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + api_key(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=900) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"DeepSeek 오류 {e.code}: {e.read().decode('utf-8', 'replace')[:400]}")


def models():
    return [m["id"] for m in call("/models")["data"]]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["check", "ask"])
    ap.add_argument("request", nargs="?", help="요청서 파일")
    ap.add_argument("--out")
    ap.add_argument("--ref", nargs="*", default=[])
    ap.add_argument("--pro", action="store_true", help="어려운 작업용 상위 모델")
    ap.add_argument("--model")
    a = ap.parse_args()

    if a.cmd == "check":
        bal = call("/user/balance")
        print("연결 성공")
        print("사용 가능:", bal.get("is_available"))
        for b in bal.get("balance_infos", []):
            print(f"잔액: {b.get('total_balance')} {b.get('currency')}")
        print("모델:", ", ".join(models()))
        return

    if not a.request or not a.out:
        sys.exit("ask 에는 요청서와 --out 이 필요합니다.")
    out = Path(a.out).resolve()
    if not out.is_relative_to(ROOT):
        sys.exit("저장 경로는 저장소 내부여야 합니다.")
    for blocked in ("data", "scripts", ".git"):
        bdir = ROOT / blocked
        if out == bdir or bdir in out.parents:
            sys.exit(f"{blocked}/ 에는 바로 쓰지 않습니다. _drafts/deepseek/ 로 받으세요.")
    req_p = Path(a.request).resolve()
    if not req_p.is_relative_to(ROOT):
        sys.exit("요청서 경로는 저장소 내부여야 합니다.")
    prompt = req_p.read_text(encoding="utf-8")
    for ref in a.ref:
        p = Path(ref).resolve()
        if not p.is_relative_to(ROOT):
            sys.exit(f"참고 파일은 저장소 내부여야 합니다: {ref}")
        prompt += f"\n\n--- 참고: {p.name} ---\n{p.read_text(encoding='utf-8')}"

    model = a.model
    if not model:  # 모델 이름이 바뀌어도 목록에서 고른다
        ids = models()
        want = "pro" if a.pro else "flash"
        model = next((m for m in ids if want in m), None)
        if not model:
            sys.exit(f"'{want}' 모델이 없습니다. --model 로 지정하세요: {', '.join(ids)}")
    res = call("/chat/completions", {"model": model, "max_tokens": 8192, "messages": [
        {"role": "system", "content": "Godot 4.7 GDScript / Python 작업을 돕는다. 파일을 요청받으면 설명 없이 파일 내용만 출력한다."},
        {"role": "user", "content": prompt}]})
    text = res["choices"][0]["message"]["content"]
    m = re.fullmatch(r"\s*```[\w-]*\n(.*?)\n```\s*", text, re.S)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text((m.group(1) if m else text) + "\n", encoding="utf-8")
    u = res.get("usage", {})
    cut = " (길이 제한으로 잘림)" if res["choices"][0].get("finish_reason") == "length" else ""
    print(f"저장: {out}{cut} · {model} · 입력 {u.get('prompt_tokens')} / 출력 {u.get('completion_tokens')} 토큰")


if __name__ == "__main__":
    main()
