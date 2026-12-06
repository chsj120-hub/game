#!/usr/bin/env python3
"""하이라이트 일러스트 영어 주제 만들기(로컬 Ollama) — Gemini 원고의 illust_prompt 는 한국어 + 인물 이름(견훤·춘향…)이라
FLUX.2 Klein 이 잘 못 그린다(사람 수·복식·장소가 엉뚱해짐). 장면을 '보이는 것' 위주의 영어 한두 문장으로 바꿔 둔다.

대상: assets/prompts/illust.csv 중 파일이 아직 없는 것(기존 그림은 건드리지 않음)
결과: assets/prompts/v2/klein_subject_override.json 의 "illust" 칸 → klein_fill.py --kinds illust

  python tools/art/illust_subjects.py [--model gemma3:12b] [--limit 10]
  python tools/art/klein_fill.py --kinds illust --after-ollama
"""
import argparse
import csv
import json
import os
import re
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROMPTS = ROOT / "assets" / "prompts"
OVERRIDE = PROMPTS / "v2" / "klein_subject_override.json"
STYLE_TAIL = ", high-quality mobile game"   # gen_asset_manifest 가 붙인 영어 화풍 문구가 시작되는 곳


def ask(model, items):
    lines = "\n".join(f"- {i['id']}: {i['ko']}" for i in items)
    prompt = f"""한국 역사 교육 게임(어린이용)의 이야기 장면 일러스트 주제를 영어로 쓴다.
각 항목은 한국어 장면 설명이다. 인물 이름(세종·견훤·춘향…)은 그림 모델이 모르니 절대 쓰지 말고 '보이는 모습'(나이·성별·옷·소품·자세)으로 바꿔 쓴다.
규칙: 영어 1~2문장(25~60단어), 한글 글자 금지. 첫머리에 시대를 쓴다: "In Joseon-era Korea," 또는 삼국·고려 인물이면 "In ancient Three Kingdoms Korea,".
장소(산·강·성·초가·기와집 마을·바다), 시간·날씨, 인물 수와 행동, 옷을 구체적으로: 백성은 white hanbok, 선비는 hanbok robe and black gat hat, 왕은 red royal robe with dragon emblem, 장군은 Korean lamellar armor, 여인은 jeogori and chima.
현대 옷·서양 갑옷·양복·모자(helmet, hard hat)·현대 건물 금지. 일본·중국 양식 금지. 글자·말풍선 없음. 폭력·피 없이 따뜻하게.
{lines}"""
    schema = {"type": "object", "required": ["items"], "properties": {"items": {"type": "array", "items": {
        "type": "object", "required": ["id", "subject"],
        "properties": {"id": {"type": "string", "enum": [i["id"] for i in items]}, "subject": {"type": "string"}}}}}}
    body = {"model": model, "stream": False, "format": schema, "options": {"temperature": 0.4, "num_ctx": 8192},
            "messages": [{"role": "user", "content": prompt}]}
    req = urllib.request.Request("http://localhost:11434/api/chat", data=json.dumps(body).encode("utf-8"),
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=900) as r:
        return json.loads(json.loads(r.read().decode("utf-8"))["message"]["content"]).get("items", [])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", default=os.environ.get("OLLAMA_MODEL", "gemma3:12b"))
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--redo", action="store_true", help="이미 그린 것·주제가 있는 것도 다시(전부)")
    a = ap.parse_args()
    ov = json.loads(OVERRIDE.read_text(encoding="utf-8"))
    have = ov.setdefault("illust", {})
    todo = []
    with (PROMPTS / "illust.csv").open(encoding="utf-8-sig") as fh:
        for r in csv.DictReader(fh):
            out = ROOT / r["path"].replace("res://", "")
            if not a.redo and (out.exists() or r["id"] in have):
                continue
            ko = r["prompt"].split(STYLE_TAIL)[0].strip()
            todo.append({"id": r["id"], "ko": ko})
    if a.limit:
        todo = todo[:a.limit]
    print(f"영어 주제 만들 일러스트 {len(todo)}개 (모델 {a.model})", flush=True)
    if a.redo:
        for t in todo:
            have.pop(t["id"], None)
    for rnd in range(2):   # 한 번 더: 빠진 것만 작은 묶음으로
        todo = [t for t in todo if t["id"] not in have]
        size = 8 if rnd == 0 else 3
        for i in range(0, len(todo), size):
            run_chunk(a, todo[i:i + size], have, ov, i, len(todo))
    print(f"끝: illust 주제 {len(have)}개 · 빠짐 {len([t for t in todo if t['id'] not in have])} → {OVERRIDE.relative_to(ROOT)}  다음: python tools/art/klein_fill.py --kinds illust")


def run_chunk(a, chunk, have, ov, i, n):
    try:
        got = ask(a.model, chunk)
    except Exception as e:
        print(f"  ✗ {i}: {e}", flush=True)
        return
    for g in got:
        s = str(g.get("subject", "")).strip()
        if g.get("id") in {c["id"] for c in chunk} and 40 <= len(s) <= 600 and not re.search(r"[가-힣]", s):
            have[g["id"]] = s
    OVERRIDE.write_text(json.dumps(ov, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"  {min(i + len(chunk), n)}/{n}  예: {got[0]['id'] if got else '-'} → {got[0].get('subject', '')[:90] if got else ''}", flush=True)


if __name__ == "__main__":
    main()
