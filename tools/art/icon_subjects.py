#!/usr/bin/env python3
"""아이콘 영어 주제 만들기(로컬 Ollama) — 프롬프트가 한글 이름 + 뭉뚱그린 분류(예: Talisman Ornament)뿐이라
같은 그림(술 달린 노리개)이 반복되던 아이콘에, 물건 하나를 그리는 짧은 영어 주제를 붙인다.

대상: klein_fill 이 이번에 만든 아이콘(assets/_drafts/klein_full.log 의 ✓ icon) 중 'museum-quality illustration of' 틀인 것
      — 기존(다른 사람이 만든) 아이콘은 건드리지 않음
결과: assets/prompts/v2/klein_subject_override.json 의 "icon" 칸 → klein_fill.py --kinds icon --redo-override

  python tools/art/icon_subjects.py [--model gemma3:12b] [--limit 40]
"""
import argparse
import csv
import json
import os
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROMPTS = ROOT / "assets" / "prompts"
OVERRIDE = PROMPTS / "v2" / "klein_subject_override.json"
LOG = ROOT / "assets" / "_drafts" / "klein_full.log"
TEMPLATE = re.compile(r"museum-quality illustration of (.+?) \((.+?)\), made of (.+?), (.+?) period")


def ask(model, items):
    lines = "\n".join(f"- {i['id']}: {i['name']} / 분류 {i['cat']} / 재료 {i['mat']}" for i in items)
    prompt = f"""한국 역사 교육 게임(어린이용)의 아이템 아이콘 그림 주제를 영어로 쓴다.
각 항목: 이름(한국어) / 분류 / 재료. 이름이 유적·건물·불상 이름이면, 그 유산을 본떠 만든 '들고 다니는 작은 물건'(부적 패, 작은 조각상, 기와 조각, 축소 모형, 책, 두루마리 등)으로 바꿔 그린다.
규칙: 영어 한 문장(12~25단어), 물건 하나만, 모양·색·재료가 보이게. 사람·얼굴·글자 없음. 일본·중국 양식 말고 한국 전통 양식.
항목마다 서로 다른 물건이 되게 한다(모두 노리개가 되지 않게).
{lines}"""
    schema = {"type": "object", "required": ["items"], "properties": {"items": {"type": "array", "items": {
        "type": "object", "required": ["id", "subject"],
        "properties": {"id": {"type": "string", "enum": [i["id"] for i in items]}, "subject": {"type": "string"}}}}}}
    body = {"model": model, "stream": False, "format": schema, "options": {"temperature": 0.5, "num_ctx": 8192},
            "messages": [{"role": "user", "content": prompt}]}
    req = urllib.request.Request("http://localhost:11434/api/chat", data=json.dumps(body).encode("utf-8"),
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=900) as r:
        return json.loads(json.loads(r.read().decode("utf-8"))["message"]["content"]).get("items", [])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", default=os.environ.get("OLLAMA_MODEL", "gemma3:12b"))
    ap.add_argument("--limit", type=int, default=0)
    a = ap.parse_args()
    made = {l.split()[3] for l in LOG.read_text(encoding="utf-8").splitlines() if "✓ icon" in l} if LOG.exists() else set()
    ov = json.loads(OVERRIDE.read_text(encoding="utf-8"))
    have = ov.setdefault("icon", {})
    todo = []
    for f in PROMPTS.glob("icons_*.csv"):
        with f.open(encoding="utf-8-sig") as fh:
            for r in csv.DictReader(fh):
                rel = r.get("path", "").replace("res://", "")
                m = TEMPLATE.search(r.get("prompt", ""))
                if rel in made and "/icons/items/" in rel and m and r["id"] not in have:
                    todo.append({"id": r["id"], "name": m.group(1), "cat": m.group(2), "mat": m.group(3)})
    if a.limit:
        todo = todo[:a.limit]
    print(f"영어 주제 만들 아이콘 {len(todo)}개 (모델 {a.model})", flush=True)
    for i in range(0, len(todo), 15):
        chunk = todo[i:i + 15]
        try:
            got = ask(a.model, chunk)
        except Exception as e:
            print(f"  ✗ {i}: {e}", flush=True)
            continue
        for g in got:
            s = str(g.get("subject", "")).strip()
            if g.get("id") in {c["id"] for c in chunk} and 20 <= len(s) <= 260:
                have[g["id"]] = s
        OVERRIDE.write_text(json.dumps(ov, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(f"  {min(i + 15, len(todo))}/{len(todo)}  예: {got[0]['id'] if got else '-'} → {got[0].get('subject', '')[:80] if got else ''}", flush=True)
    print(f"끝: icon 주제 {len(have)}개 → {OVERRIDE.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
