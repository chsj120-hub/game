#!/usr/bin/env python3
"""시나리오 대사 통합본(검토용) — Gemini(Antigravity)에게 검토 맡길 파일을 만든다. 읽기 전용 결과물.

  python tools/export_review.py
결과: docs/검토/시나리오_대사_통합본.md (전체) · docs/검토/젬마_대사만.md (로컬 AI 줄만)
표시: [젬마] = 로컬 AI(Gemma)가 쓴 줄(data_src/story/local_fill) · 표시 없음 = Gemini 원고·손 작업
검토 결과는 docs/검토/시나리오_검토결과.md 로 받는다(머리말의 요청문 참고).
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SC = ROOT / "data_src" / "scenarios"
FILL = ROOT / "data_src" / "story" / "local_fill"
OUT = ROOT / "docs" / "검토"

HEAD = """# 검토 요청 (Gemini/Antigravity 용)

너는 한국사 고증·어린이 교육용 대사 검토자다. 아래 대사를 읽고 **고칠 줄만** 표로 낸다.
- 기준: [`docs/대사_작성_지침.md`](../대사_작성_지침.md), [`data_src/story/ai_drafts/_AI_지침.md`](../../data_src/story/ai_drafts/_AI_지침.md). 독자는 초등 고학년. 시대 배경은 1861년이고, 앞선 시대 인물은 그 시대에 맞춘다.
- 볼 것: ① 역사 사실 오류(인물·연대·지명·복식) ② 말투가 섞인 곳(하오체·해라체 등이 화자 성격과 안 맞는 곳) ③ 어려운 한자어(쉬운 말로 바꾸거나 풀이 붙이기) ④ 어색하거나 뜬금없는 문장, 앞뒤가 안 맞는 흐름 ⑤ `[젬마]` 줄은 특히 꼼꼼히
- 출력: `docs/검토/시나리오_검토결과.md` 에 아래 표 **하나만**. 파일은 직접 고치지 않는다.

| 시나리오 id | 위치 | 화자 | 원문 | 수정안 | 이유(사실/말투/어려운 말/흐름) |
|---|---|---|---|---|---|

위치는 이 문서의 `##`/`###` 제목 그대로 적는다(예: `1장 · 2단계 · 대사`).

---
"""


def fill_texts(sid):
    p = FILL / f"{sid}.json"
    out = set()
    if p.exists():
        walk(json.loads(p.read_text(encoding="utf-8")), [], lambda path, ln: out.add(ln["text"].strip()))
    return out


def walk(o, path, cb):
    if isinstance(o, dict):
        if "who" in o and isinstance(o.get("text"), str):
            cb(path, o)
            return
        for k, v in o.items():
            if k.startswith("_") or k in ("reaction", "illust"):
                continue
            walk(v, path + [k], cb)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            walk(v, path + [i], cb)


def label(path):
    """main/chapters/0/stages/1/dialogue/lines → 1장 · 2단계 · 대사"""
    out, i = [], 0
    names = {"lines": "대사", "battle_dialogue": "전투", "minigame_dialogue": "미니게임", "deliver_dialogue": "전달",
             "intro": "도입", "outro": "마무리", "steps": "단계"}
    while i < len(path):
        k = path[i]
        if k == "chapters" and i + 1 < len(path):
            out.append(f"{path[i + 1] + 1}장"); i += 2; continue
        if k == "stages" and i + 1 < len(path):
            out.append(f"{path[i + 1] + 1}단계"); i += 2; continue
        if k == "events" and i + 1 < len(path):
            out.append(f"이벤트 {path[i + 1] + 1}"); i += 2; continue
        if isinstance(k, str) and k in names:
            out.append(names[k])
        elif isinstance(k, str) and k not in ("main", "dialogue", "scenario"):
            out.append(k)
        i += 1
    return " · ".join(out) or "기타"


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    full, gem = [HEAD, "# 시나리오 대사 통합본\n"], [HEAD, "# 젬마(로컬 AI) 대사만\n"]
    n_all = n_gem = 0
    for f in sorted(SC.glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        sid = f.stem
        title = (d.get("main") or {}).get("name") or (d.get("scenario") or {}).get("name") or sid
        fills = fill_texts(sid)
        for ev in (d.get("events") or []):   # 이벤트 보완층은 ev_<id>.json
            if isinstance(ev, dict) and ev.get("id"):
                fills |= fill_texts(ev["id"])
        groups = {}
        walk(d, [], lambda path, ln: groups.setdefault(label(path), []).append(ln))
        if not groups:
            continue
        full.append(f"\n## {sid} — {title}\n")
        gsec = []
        for loc, lines in groups.items():
            full.append(f"\n### {loc}\n")
            gl = []
            for ln in lines:
                g = ln["text"].strip() in fills
                row = f"- {'[젬마] ' if g else ''}**{ln['who']}**: {ln['text']}"
                full.append(row)
                n_all += 1
                if g:
                    gl.append(row); n_gem += 1
            if gl:
                gsec.append(f"\n### {loc}\n" + "\n".join(gl))
        if gsec:
            gem.append(f"\n## {sid} — {title}\n" + "\n".join(gsec))
    (OUT / "시나리오_대사_통합본.md").write_text("\n".join(full) + "\n", encoding="utf-8")
    (OUT / "젬마_대사만.md").write_text("\n".join(gem) + "\n", encoding="utf-8")
    print(f"통합본 {n_all}줄 (젬마 {n_gem}줄) → {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
