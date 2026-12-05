#!/usr/bin/env python3
"""외부 AI(ChatGPT·Claude·Gemini·회사 AI 사이트)로 대사 쓰기 — 붙여 넣을 프롬프트 만들기 · 답 받아 오기.

  python tools/ai_pack.py pack sc_jeju_mandeok --chapter 1    시나리오 장 → 프롬프트 파일 + 클립보드 복사
  python tools/ai_pack.py pack q_lore_n001                     퀘스트 서사 전체
  python tools/ai_pack.py pack <id> --short                    규칙·예시 빼고 자료만(지침을 프로젝트/사용자 지침에 이미 올린 경우)
  python tools/ai_pack.py paste <id>                           AI 답(클립보드의 JSON)을 초안으로 → data_src/story/ai_drafts/<id>.json
  python tools/ai_pack.py paste <id> --file 답.txt             파일에서
  python tools/ai_pack.py rules                                지침 한 묶음(프로젝트·GPTs 지침/첨부용) → ai_drafts/_AI_지침.md

이후는 Ollama 도구와 같다: ollama_dialogue.py show / edit(fix) / accept <id>  →  run_pipeline.py --fast
pack 은 하이라이트 일러스트 선별(illust.needed:true + 영어 프롬프트)까지 맡긴다 — 메인·주인공 시나리오용.
"""
import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ollama_dialogue as od  # noqa: E402

GUIDE = od.SRC.parent / "docs" / "대사_작성_지침.md"

ILLUST_RULE = """[하이라이트 일러스트 — 이 작업에서는 네가 고른다]
- illust.needed:true 는 시나리오 도입·전환점·결말, 5등급 전설 절정, 주요 동료 합류 순간에만. 시나리오 한 장(chapter)에 0~1장, 시나리오 전체 2~4장.
- needed:true 이면 illust_id = "ill_" + 영문 소문자·숫자·_ (예: ill_jeju_mandeok_rice_ship), illust_prompt = 영어 한 단락:
  장면·인물(나이·옷차림·표정)·구도(카메라 거리/각도)·시간·날씨·빛·분위기. 화풍 말(painting style 등)은 쓰지 않는다(게임이 덧붙임).
- needed:false 인 줄도 illust_prompt 는 짧게(한국어 가능) 적어 둔다."""

PREMIUM = """[이 작업의 수준 — 메인/주인공 시나리오]
- 장(chapter) 전체에 감정 흐름(발단→고조→전환→여운)을 설계하고, 각 단계 대사가 다음 단계로 자연스럽게 이어지게 한다.
- 주인공의 성격·목표가 장마다 조금씩 자라게 한다. 동료가 있으면 2~4턴 주고받기.
- 역사 사실은 단계 설명·배경에서 벗어나지 않는다. 지어낸 인물은 이름 없는 역할(아전·사공 등)로만."""


def rules_text():
    return od.system_prompt() + "\n\n" + ILLUST_RULE + "\n\n" + PREMIUM


def line_format():
    return json.dumps({"who": "npc:official:제주 목관 아전", "text": "…", "emotion": "serious",
                       "reaction": {"sfx": "se_paper_rustle", "anim": "nod", "follow_up": "…"},
                       "illust": {"needed": False, "illust_id": None, "illust_prompt": "…"},
                       "scene_desc": "…", "glossary_refs": []}, ensure_ascii=False)


def quest_material(qid):
    nv = od.STORY["narratives"].get(f"quest:{qid}")
    q = next((x for x in od.STORY["quests"] if x["id"] == qid), None)
    if not nv or not q:
        return None
    scenes = [("intro", nv.get("intro"))] + [(f"step:{i}", s) for i, s in enumerate(nv.get("steps") or [])] + [("outro", nv.get("outro"))]
    out = [f"[퀘스트] {qid} — {q.get('name')} ({q.get('type')} · {q.get('tier')}등급)",
           f"[동선] {' → '.join(od.node_name(n) for n in q.get('route', []))}"]
    skel = {"quest_id": qid, "intro": [], "steps": {}, "outro": []}
    for part, sc in scenes:
        if not sc:
            continue
        cast = [c.split("@")[0] for c in (sc.get("cast") or [])] or ["hero"]
        out.append(f"\n## 장면 {part} — 장소: {od.node_name(sc.get('bg', ''))} · 등장인물: {', '.join(cast)}\n원래 대사:\n{od.scene_text(sc)}")
        if part.startswith("step:"):
            skel["steps"][part[5:]] = []
        else:
            skel[part] = []
    if not skel["steps"]:
        skel.pop("steps")
    task = ("각 장면을 3~6줄로 다시 쓴다. intro 는 상황 → 이유 → 목표 순서. 등장인물 목록 밖의 화자는 쓰지 않는다. "
            "사실은 원래 대사를 지키고 말투·흐름·감정을 살린다.")
    return "\n".join(out), skel, task


def scenario_material(tid, chapter):
    f, d, stages = od.find_target(tid)
    if chapter:
        stages = [s for s in stages if s[2].get("chapter") == chapter]
    sc = d.get("scenario") or {}
    title = sc.get("name") or next((e.get("name") for e in d.get("events", []) if e.get("id") == tid), tid)
    out = [f"[시나리오] {tid} — {title}" + (f" · 주인공 {sc['hero_name']}" if sc.get("hero_name") else ""),
           f"[배경] {sc.get('desc') or (d.get('main') or {}).get('era_note') or stages[0][2].get('codex', '')}"]
    skel = {"id": tid, "stages": []}
    last = None
    for path, st, grp in stages:
        if grp is not last:
            out.append(f"\n# 장 {grp.get('chapter', '')} {grp.get('title', grp.get('name', ''))}")
            last = grp
        act = st.get("action", "talk")
        old = (st.get("dialogue") or {}).get("lines") or []
        enemies = sorted({e for w in st.get("waves", []) for e in w})
        out.append(f"\n## 단계 {'/'.join(map(str, path))} — {od.node_name(st.get('node', ''))} · 행동 {act}\n설명: {st.get('text', '')}"
                   + (f"\n선택지: {' / '.join(c.get('text', '') for c in st.get('choices', []))}" if st.get("choices") else "")
                   + (f"\n적 id: {', '.join(enemies)}" if enemies else "")
                   + (f"\n원래 대사:\n{od.scene_text({'lines': old})}" if old else ""))
        row = {"path": path, "lines": []}
        situ = od.SITU.get(act)
        if situ:
            row[situ[0]] = {k: [] for k in situ[1]}
        skel["stages"].append(row)
    task = ("각 단계에 도착했을 때 나오는 대사(lines)를 3~5줄로 쓴다(행동 자체는 게임이 하므로 그 직전까지). "
            "minigame_dialogue(before·on_success·on_fail) / battle_dialogue(intro_banter·victory·defeat, 적은 enemy:<적 id>) / "
            "deliver_dialogue(on_hand_over·on_complete) 칸은 각각 1~2줄. path 는 바꾸지 않는다. 첫 단계는 상황 → 이유 → 목표.")
    return "\n".join(out), skel, task


def clipboard_set(text):
    try:
        subprocess.run(["powershell", "-NoProfile", "-Command", "$input | Set-Clipboard"], input=text.encode("utf-8"),
                       check=True, capture_output=True)
        return True
    except Exception:
        return False


def clipboard_get():
    r = subprocess.run(["powershell", "-NoProfile", "-Command",
                        "[Console]::OutputEncoding=[Text.Encoding]::UTF8; Get-Clipboard -Raw"], capture_output=True)
    return r.stdout.decode("utf-8", "replace")


def cmd_pack(a):
    m = quest_material(a.id) if a.id.startswith("q_") else scenario_material(a.id, a.chapter)
    if not m:
        sys.exit(f"없음: {a.id}")
    material, skel, task = m
    parts = [] if a.short else ["# 지침\n" + rules_text()]
    parts += ["# 자료\n" + material,
              f"# 할 일\n{task}\n\n대사 한 줄 형식:\n{line_format()}\n\n"
              f"아래 틀의 빈 목록을 채워 **JSON 하나만** ```json 코드 블록으로 답하라(설명 없이). 키·path 는 그대로.\n```json\n"
              + json.dumps(skel, ensure_ascii=False, indent=1) + "\n```"]
    text = "\n\n".join(parts)
    od.DRAFTS.mkdir(parents=True, exist_ok=True)
    out = od.DRAFTS / f"{a.id}{'_ch' + str(a.chapter) if a.chapter else ''}_prompt.md"
    out.write_text(text, encoding="utf-8")
    copied = clipboard_set(text)
    print(f"프롬프트 {len(text):,}자 → {out.relative_to(od.SRC.parent)}" + (" · 클립보드에 복사됨" if copied else ""))
    print(f"AI 사이트에 붙여 넣고, 받은 답(JSON)을 복사한 뒤: python tools/ai_pack.py paste {a.id}")


def extract_json(text):
    m = re.search(r"```(?:json)?\s*(\{.*\})\s*```", text, re.S)
    body = m.group(1) if m else text[text.find("{"): text.rfind("}") + 1]
    return json.loads(body)


def cmd_paste(a):
    text = Path(a.file).read_text(encoding="utf-8") if a.file else clipboard_get()
    try:
        got = extract_json(text)
    except Exception as e:
        sys.exit(f"JSON 을 읽지 못함({e}). AI 에게 'JSON 코드 블록 하나만 다시' 라고 요청하세요.")
    p = od.DRAFTS / f"{a.id}.json"
    cnt, bad = [0], []
    if a.id.startswith("q_"):
        q = next((x for x in od.STORY["quests"] if x["id"] == a.id), {})
        doc = {"quest_id": a.id, "name": q.get("name"), "_draft": "external AI"}
        for part in ("intro", "outro"):
            if got.get(part):
                doc[part] = od.tidy(got[part], cnt, keep_illust=True)
                bad += od.issues(doc[part], part)
        if got.get("steps"):
            st = got["steps"] if isinstance(got["steps"], dict) else {str(i): v for i, v in enumerate(got["steps"])}
            doc["steps"] = {k: od.tidy(v, cnt, keep_illust=True) for k, v in st.items() if v}
            for k, v in doc["steps"].items():
                bad += od.issues(v, f"step:{k}")
    else:
        f, _d, stages = od.find_target(a.id)
        valid = {tuple(s[0]) for s in stages}
        old = json.loads(p.read_text(encoding="utf-8")) if p.exists() and a.merge else {"stages": []}
        keep = {tuple(s["path"]): s for s in old.get("stages", [])}
        for st in got.get("stages", []):
            path = tuple(st.get("path") or [])
            if path not in valid:
                bad.append(f"모르는 path {list(path)} — 건너뜀")
                continue
            row = {"path": list(path), "action": next(s[1].get("action", "talk") for s in stages if tuple(s[0]) == path),
                   "node": next(s[1].get("node") for s in stages if tuple(s[0]) == path),
                   "lines": od.tidy(st.get("lines"), cnt, keep_illust=True)}
            bad += od.issues(row["lines"], "/".join(map(str, path)))
            for k in od.SITU_KEYS:
                if isinstance(st.get(k), dict):
                    row[k] = {pk: od.tidy(v, cnt, keep_illust=True) for pk, v in st[k].items() if v}
                    for pk, v in row[k].items():
                        bad += od.issues(v, f"{'/'.join(map(str, path))}.{pk}")
            keep[path] = row
        doc = {"id": a.id, "file": f.name, "_draft": "external AI",
               "stages": sorted(keep.values(), key=lambda s: [str(x).zfill(4) for x in s["path"]])}
    ills = [ln["illust"]["illust_id"] for ln in od.all_lines(doc) if ln["illust"]["needed"]]
    if ills:
        print(f"하이라이트 일러스트 {len(ills)}: {', '.join(ills)}")
    od.save_draft(a.id, doc, bad)


def cmd_rules(_a):
    text = ("# 조선 RPG 대사 작성 지침 (AI 프로젝트·GPTs 지침용)\n\n" + rules_text()
            + "\n\n[대사 한 줄 형식]\n" + line_format()
            + "\n\n# 사람용 상세 지침\n" + GUIDE.read_text(encoding="utf-8"))
    od.DRAFTS.mkdir(parents=True, exist_ok=True)
    out = od.DRAFTS / "_AI_지침.md"
    out.write_text(text, encoding="utf-8")
    print(f"지침 {len(text):,}자 → {out.relative_to(od.SRC.parent)} — AI 사이트의 프로젝트 지침/파일로 한 번 올리고, 이후엔 pack --short")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("cmd", choices=["pack", "paste", "rules"])
    ap.add_argument("id", nargs="?")
    ap.add_argument("--chapter", type=int)
    ap.add_argument("--short", action="store_true")
    ap.add_argument("--file")
    ap.add_argument("--merge", action="store_true", help="시나리오: 기존 초안에 장 단위로 합치기(장마다 따로 받을 때)")
    a = ap.parse_args()
    if a.cmd != "rules" and not a.id:
        sys.exit("id 가 필요합니다")
    {"pack": cmd_pack, "paste": cmd_paste, "rules": cmd_rules}[a.cmd](a)


if __name__ == "__main__":
    main()
