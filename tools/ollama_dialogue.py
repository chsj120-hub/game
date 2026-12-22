#!/usr/bin/env python3
"""로컬 Ollama 로 퀘스트·시나리오 대사 초안 쓰기 — 규칙(dialogue_rules.json)·예시를 넣고, 장면마다 한 번씩 부른다.

  python tools/ollama_dialogue.py list [--region MAP_17] [--type lore]   확장 대사가 아직 없는 퀘스트
  python tools/ollama_dialogue.py quest q_lore_sanbang_vein              퀘스트 서사(도입·동선·마무리) 초안
  python tools/ollama_dialogue.py quest q_… --only intro                 한 장면만(intro | outro | step:2)
  python tools/ollama_dialogue.py scenario sc_jeju_mandeok [--chapter 1] 시나리오 메인 장·단계 대사 + 상황별 대사 초안
  python tools/ollama_dialogue.py scenario ev_jeolla_byeokgolje          이벤트(시나리오 파일의 events) 단계 대사
  python tools/ollama_dialogue.py batch --all-scenarios                  모든 시나리오·이벤트의 빈 단계·상황별 대사(퀘스트 제외)
  python tools/ollama_dialogue.py batch --region MAP_17                  권역의 빈 곳 전부(퀘스트 장면·시나리오/이벤트 단계·상황별 대사) 초안 + 자동 fix
  python tools/ollama_dialogue.py quest|scenario <id> --missing          이미 확장 대사가 있는 장면은 건너뜀
  python tools/ollama_dialogue.py show <id>                              초안 읽기(대사만)
  python tools/ollama_dialogue.py edit <id>                              초안을 보며 말로 고치기(대화형, 바뀐 줄만 덮어씀)
  python tools/ollama_dialogue.py accept <id>                            초안 반영 → 퀘스트: build_out/ · 시나리오: 원본 파일
  옵션: --model gemma3:12b (기본, 환경 변수 OLLAMA_MODEL · 가벼운 qwen3:8b) · --host http://localhost:11434 (OLLAMA_HOST) · --temp 0.6

초안: data_src/story/ai_drafts/<id>.json (파이프라인이 읽지 않음). 읽고 고친 뒤 accept → run_pipeline.py --fast 로 검사.
일러스트는 초안에서 항상 needed:false(프롬프트만) — 하이라이트는 사람이 고름(docs/대사_작성_지침.md §4).
"""
import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import DATA, SRC  # noqa: E402

DRAFTS = SRC / "story" / "ai_drafts"
LOCAL_FILL = SRC / "story" / "local_fill"   # 가져오기가 다시 만드는 시나리오 파일에 넣은 로컬 AI 대사 보관
BUILD_OUT = SRC / "story" / "build_out"
SCEN = SRC / "scenarios"
RULES = json.loads((SRC / "story" / "dialogue_rules.json").read_text(encoding="utf-8"))
GLOSSARY = RULES["language_rules"]["hanja_to_easy_korean"]
EXAMPLE = json.loads((BUILD_OUT / "q_lore_jeju_dragon.json").read_text(encoding="utf-8"))["dialogues"]
EMOTIONS = ["neutral", "warm", "serious", "determined", "surprised", "humorous", "sad", "angry"]
ANIMS = ["nod", "shake_head", "gasp", "strike_pose", "sigh"]
NPC_ROLES = ["official", "monk", "elder", "soldier", "merchant", "shaman", "scholar", "fisher", "innkeeper", "traveler"]
SITU = {"minigame": ("minigame_dialogue", ["before", "on_success", "on_fail"]),
        "battle": ("battle_dialogue", ["intro_banter", "victory", "defeat"]),
        "instance": ("battle_dialogue", ["intro_banter", "victory", "defeat"]),
        "deliver": ("deliver_dialogue", ["on_hand_over", "on_complete"])}
WHO_RE = re.compile(r"^(hero|cp_[a-z0-9_]+|enemy:[a-z0-9_]+|npc:[a-z_]+:[^@]+)(@[a-z]+)?$")


# ---------------------------------------------------------------- 데이터
def load(name):
    return json.loads((DATA / name).read_text(encoding="utf-8"))


NODES = {n["id"]: n for n in load("regions.json")["nodes"]}
STORY = load("24_story.json")


BY_NAME = {}
for _n in NODES.values():
    BY_NAME.setdefault(_n["name"], []).append(_n["id"])


def node_id(ref):
    """ND_… 또는 '@이름' · '@권역:이름' → 노드 id (없으면 '')"""
    ref = str(ref)
    if ref in NODES:
        return ref
    if ref.startswith("@"):
        hit = BY_NAME.get(ref[1:].split(":")[-1], [])
        return hit[0] if hit else ""
    return ""


def node_name(nid):
    n = NODES.get(node_id(nid))
    return f"{n['name']}({n.get('type_label', '')})" if n else str(nid)


# ---------------------------------------------------------------- Ollama
def line_schema(whos=None):
    who = {"type": "string", "enum": whos} if whos else {"type": "string"}
    return {"type": "object", "required": ["who", "text", "emotion", "reaction", "scene_desc", "illust_prompt"],
            "properties": {
                "who": who, "text": {"type": "string"}, "emotion": {"type": "string", "enum": EMOTIONS},
                "reaction": {"type": "object", "required": ["sfx", "anim", "follow_up"],
                             "properties": {"sfx": {"type": "string"}, "anim": {"type": "string", "enum": ANIMS},
                                            "follow_up": {"type": "string"}}},
                "scene_desc": {"type": "string"}, "illust_prompt": {"type": "string"},
                "glossary_refs": {"type": "array", "items": {"type": "string"}}}}


def system_prompt():
    ex = json.dumps([{k: v for k, v in ln.items() if k not in ("line_id", "role_type", "illust")} for ln in EXAMPLE],
                    ensure_ascii=False, indent=1)
    return f"""너는 조선 시대 배경 한국어 교육 RPG의 대사 작가다. 출력은 지정된 JSON 형식만 쓴다.

[규칙 — 반드시 지킨다]
{json.dumps(RULES['language_rules'], ensure_ascii=False, indent=1)}

[형식]
- who: "hero"(주인공) · 동료 id(cp_…) · "npc:<역할>:<이름>" (역할: {', '.join(NPC_ROLES)}) · "enemy:<적 id>". 주어진 등장인물만 쓴다.
- text: 화면에 나오는 말만. 한 줄 1~2문장, 35~55자 안팎. 설명·행동은 follow_up 과 scene_desc 로 뺀다.
- emotion: {' | '.join(EMOTIONS)}
- reaction.sfx: "se_" + 영문 소문자 낱말(예: se_paper_rustle, se_chime, se_drum_hit, se_footstep_light, se_wave_soft). 없으면 "".
- reaction.anim: {' | '.join(ANIMS)}   · reaction.follow_up: 말 다음의 짧은 행동 묘사(3인칭).
- scene_desc: 장소·날씨·분위기 한 문장. illust_prompt: 이 순간을 그린 그림 묘사 한 문장.
- 사전 낱말을 꼭 써야 하면 첫 등장에 "낱말(풀이)"로 쓰고 glossary_refs 에 그 낱말을 넣는다.
- NPC 하오체 문장 끝(한 줄의 모든 문장에): ~하오 · ~이오 · ~소 · ~구려 · ~시오 · ~겠소 · ~것이오 · ~보시오. 쓰지 않는 끝: ~야 · ~해 · ~자 · ~져 · ~거야 · ~입니다 · ~오이다 · ~소이다. 예) '튼튼해져.' → '튼튼해지오.' · '잘 그려!' → '잘 그렸구려!' · '해보자.' → '다시 해 보시오.'
- 주인공은 해요체(~볼게요), 어른·관원 앞에서는 ~하겠습니다. 1861년 이후 밝혀진 사실은 소문·전설로만.
- 사실(장소·인물·사건)은 주어진 원래 대사와 설명에서 벗어나지 않는다. 새 고유명사를 지어내지 않는다.

[좋은 예시 — 제주 용두암 전설 도입]
{ex}"""


def ollama(model, host, user, schema, temp, hist=None):
    body = {"model": model, "stream": False, "format": schema, "think": False,
            "options": {"temperature": temp, "num_ctx": 12288},
            "messages": [{"role": "system", "content": system_prompt()}, *(hist or []), {"role": "user", "content": user}]}
    for attempt in range(2):
        req = urllib.request.Request(host.rstrip("/") + "/api/chat", data=json.dumps(body).encode("utf-8"),
                                     headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=600) as r:
                txt = json.loads(r.read().decode("utf-8"))["message"]["content"]
            return json.loads(txt)
        except urllib.error.HTTPError as e:
            if attempt == 0 and "think" in e.read().decode("utf-8", "replace"):
                body.pop("think")   # 옛 Ollama
                continue
            raise
        except urllib.error.URLError as e:
            sys.exit(f"Ollama 에 연결할 수 없음({host}): {e.reason} — Ollama 앱을 켜거나 `ollama serve`")
        except json.JSONDecodeError:
            if attempt == 0:
                continue
            raise
    return {}


# ---------------------------------------------------------------- 후처리·검사
def role_of(who):
    if who == "hero":
        return "hero"
    if who.startswith("cp_"):
        return "companion"
    if who.startswith("enemy:"):
        return "boss"
    return "npc"


def tidy(lines, counter, keep_illust=False):
    out = []
    for ln in lines or []:
        who = str(ln.get("who", "")).strip()
        rc = ln.get("reaction") or {}
        sfx = str(rc.get("sfx", "")).strip().lower()
        if sfx and not re.match(r"^se_[a-z0-9_]+$", sfx):
            sfx = ""
        counter[0] += 1
        row = {"line_id": f"ln_{counter[0]:02d}", "who": who, "role_type": role_of(who),
               "text": str(ln.get("text", "")).strip(),
               "emotion": ln.get("emotion") if ln.get("emotion") in EMOTIONS else "neutral",
               "reaction": {k: v for k, v in {"sfx": sfx, "anim": rc.get("anim") if rc.get("anim") in ANIMS else None,
                                              "follow_up": str(rc.get("follow_up", "")).strip()}.items() if v}}
        il = ln.get("illust") or {}
        prompt = str(il.get("illust_prompt") or ln.get("illust_prompt") or "").strip()
        iid = str(il.get("illust_id") or "")
        if keep_illust and il.get("needed") and re.match(r"^ill_[a-z0-9_]+$", iid) and prompt:
            row["illust"] = {"needed": True, "illust_id": iid, "illust_prompt": prompt}   # 유료 모델이 고른 하이라이트
        else:
            row["illust"] = {"needed": False, "illust_id": None, "illust_prompt": prompt}
        if ln.get("scene_desc"):
            row["scene_desc"] = str(ln["scene_desc"]).strip()
        refs = [g for g in ln.get("glossary_refs") or [] if g in GLOSSARY]
        if refs:
            row["glossary_refs"] = refs
        out.append(row)
    return out


def issues(lines, where):
    bad = []
    for ln in lines:
        t, w = ln["text"], ln["who"]
        tag = f"{where} {ln['line_id']}"
        if not WHO_RE.match(w):
            bad.append(f"{tag}: 화자 형식 '{w}'")
        elif w.startswith("npc:") and w.split(":")[1] not in NPC_ROLES:
            bad.append(f"{tag}: NPC 역할 '{w.split(':')[1]}' (초상 없음 — 기본 초상)")
        if len(t) > 75:
            bad.append(f"{tag}: {len(t)}자 — 김")
        elif len(t) < 12:
            bad.append(f"{tag}: {len(t)}자 — 짧음")
        if ln["role_type"] in ("npc", "hero"):
            ends = [s.strip() for s in re.split(r"(?<=[.!?])\s+", t) if s.strip()]
            casual = [s[-6:] for s in ends if re.search(r"(?<![요오소다])(야|해|자|져|어|아|지|거든|잖아|그려|그래)[.!?~]*$", s)]
            if ln["role_type"] == "npc" and re.search(r"(오|소)이다[.!?]*", t):
                bad.append(f"{tag}: 어색한 끝 '~오이다/~소이다' → ~오/~소")
            if casual:
                bad.append(f"{tag}: 반말 섞임 …{' / …'.join(casual)} ({'하오체' if ln['role_type'] == 'npc' else '해요체'}로)")
        for g in GLOSSARY:
            if g in t and f"{g}(" not in t and g not in ln.get("glossary_refs", []):
                bad.append(f"{tag}: 어려운 말 '{g}' → '{GLOSSARY[g]}' 로 바꾸거나 '{g}({GLOSSARY[g]})'")
    return bad


def scene_text(sc):
    if not sc:
        return "(없음)"
    return "\n".join(f"- {ln.get('who')}: {ln.get('text')}" for ln in sc.get("lines", []))


def turns(n_old):
    return max(3, min(6, n_old + 2))


# ---------------------------------------------------------------- 퀘스트
def cmd_list(a):
    qs = {q["id"]: q for q in STORY["quests"]}
    rows = []
    for key, nv in STORY["narratives"].items():
        qid = key.split(":", 1)[1]
        q = qs.get(qid)
        if not q or (a.type and q.get("type") != a.type) or (a.region and (q.get("avail") or {}).get("region") != a.region):
            continue
        scenes = [nv.get("intro")] + list(nv.get("steps") or []) + [nv.get("outro")]
        ext = any("emotion" in ln for s in scenes if s for ln in s.get("lines", []))
        if not ext:
            rows.append((q.get("type", ""), q.get("tier", 0), qid, q.get("name", "")))
    for r in sorted(rows):
        print(f"  {r[0]:<10} {r[1]}등급  {r[2]:<34} {r[3]}")
    print(f"확장 대사 없는 퀘스트 {len(rows)}건")


def quest_user(q, nv, part, sc, prev, cast):
    route = " → ".join(node_name(n) for n in q.get("route", []))
    what = {"intro": "퀘스트 도입: 상황/문제 → 부탁하는 이유 → 목표/첫 행선지 순서",
            "outro": "퀘스트 마무리: 해결된 결과와 여운, 주인공의 짧은 다짐"}.get(part, f"동선 장면({part}): 이 장소에 도착해 단서를 찾거나 이야기를 듣는 장면")
    return f"""[퀘스트] {q.get('name')} ({q.get('type')} · {q.get('tier')}등급)
[동선] {route}
[이 장면] {what} — 장소: {node_name(sc.get('bg', ''))}
[등장인물] {', '.join(cast)}
[원래 대사(사실은 지키고 말투·흐름을 다시 쓴다)]
{scene_text(sc)}
[바로 앞 장면]
{prev or '(처음)'}

이 장면의 대사를 {turns(len(sc.get('lines', [])))}줄 안팎으로 다시 써라. 주인공과 상대가 주고받게 한다. {{"lines": [...]}} 로 답한다."""


def cmd_quest(a):
    nv = STORY["narratives"].get(f"quest:{a.id}")
    q = next((x for x in STORY["quests"] if x["id"] == a.id), None)
    if not nv or not q:
        sys.exit(f"퀘스트 서사 없음: {a.id} (list 로 찾기)")
    parts = [("intro", nv.get("intro"))] + [(f"step:{i}", s) for i, s in enumerate(nv.get("steps") or [])] + [("outro", nv.get("outro"))]
    if a.only:
        parts = [p for p in parts if p[0] == a.only] or sys.exit(f"--only {a.only}: intro | outro | step:<0~{len(nv.get('steps') or []) - 1}>")
    doc = {"quest_id": a.id, "name": q.get("name"), "_draft": f"ollama {a.model}", "steps": {}}
    cnt, prev, bad = [0], "", []
    for part, sc in parts:
        if not sc:
            continue
        if getattr(a, "missing", False) and any("emotion" in ln for ln in sc.get("lines", [])):
            prev = scene_text(sc)
            continue
        cast = sc.get("cast") or sorted({ln.get("who", "").split("@")[0] for ln in sc.get("lines", [])} | {"hero"})
        cast = [c.split("@")[0] for c in cast]
        print(f"  … {part} ({node_name(sc.get('bg', ''))})", flush=True)
        res = ollama(a.model, a.host, quest_user(q, nv, part, sc, prev, cast), {"type": "object", "required": ["lines"],
                     "properties": {"lines": {"type": "array", "items": line_schema(cast)}}}, a.temp)
        lines = tidy(res.get("lines"), cnt)
        bad += issues(lines, part)
        prev = "\n".join(f"- {ln['who']}: {ln['text']}" for ln in lines[-3:])
        if part.startswith("step:"):
            doc["steps"][part[5:]] = lines
        else:
            doc[part] = lines
        if part == "intro" and lines and lines[0].get("scene_desc"):
            doc["scene_desc"] = lines[0]["scene_desc"]
    if not doc["steps"]:
        doc.pop("steps")
    if not any(doc.get(k) for k in ("intro", "steps", "outro")):
        print(f"  {a.id}: 채울 장면 없음")
        return None
    return save_draft(a.id, doc, bad)


# ---------------------------------------------------------------- 시나리오·이벤트
def find_target(tid):
    """sc_<id> → 메인 장 단계 / ev_<id> → events 단계. [(경로, 단계)]"""
    for f in sorted(SCEN.glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        if (d.get("scenario") or {}).get("id") == tid:
            out = []
            for ci, ch in enumerate((d.get("main") or {}).get("chapters", [])):
                for si, st in enumerate(ch.get("stages", [])):
                    out.append((["main", "chapters", ci, "stages", si], st, ch))
            return f, d, out
        for ei, ev in enumerate(d.get("events") or []):
            if ev.get("id") == tid:
                return f, d, [(["events", ei, "stages", si], st, ev) for si, st in enumerate(ev.get("stages", []))]
    sys.exit(f"시나리오·이벤트 없음: {tid}")


def cmd_scenario(a):
    f, d, stages = find_target(a.id)
    if a.chapter:
        stages = [s for s in stages if s[2].get("chapter") == a.chapter]
    sc = d.get("scenario") or {}
    title = sc.get("name") or next((e.get("name") for e in d.get("events", []) if e.get("id") == a.id), a.id)
    background = sc.get("desc") or (d.get("main") or {}).get("era_note") or stages[0][2].get("codex", "")
    doc ={"id": a.id, "file": f.name, "_draft": f"ollama {a.model}", "stages": []}
    cnt, prev, bad = [0], "", []
    for i, (path, st, grp) in enumerate(stages):
        act = st.get("action", "talk")
        old = (st.get("dialogue") or {}).get("lines") or []
        hero = sc.get("hero_name")
        npcs = sorted({ln.get("who", "").split("@")[0] for ln in old if ln.get("who", "") != "hero"})
        situ = SITU.get(act)
        situ_only = False
        if getattr(a, "missing", False) and old:
            if not situ or st.get(situ[0]):
                prev = scene_text({"lines": old[-3:]})
                continue
            situ_only = True   # 단계 대사는 있음 — 상황별 대사만
        props = {"lines": {"type": "array", "items": line_schema()}}
        req = ["lines"]
        if situ:
            props[situ[0]] = {"type": "object", "required": situ[1],
                              "properties": {k: {"type": "array", "items": line_schema()} for k in situ[1]}}
            req.append(situ[0])
        extra = ""
        if situ:
            extra = (f"\n추가로 {situ[0]} 의 {', '.join(situ[1])} 칸에 각각 1~2줄을 쓴다"
                     + (" (before = 미니게임 직전 다짐, on_success = 성공 반응, on_fail = 실패 후 격려)" if act == "minigame" else "")
                     + (" (intro_banter = 전투 직전 적과 주고받기 — 적은 enemy:<id>, victory = 승리 후, defeat = 패배 후 재정비)" if situ[0] == "battle_dialogue" else "")
                     + (" (on_hand_over = 물건을 건넬 때, on_complete = 받은 사람의 감사)" if act == "deliver" else ""))
        enemies = sorted({e for w in st.get("waves", []) for e in w})
        user = f"""[시나리오] {title}{f' — 주인공은 {hero}' if hero else ''}
[배경] {background}
[장] {grp.get('title', grp.get('name', ''))} ({i + 1}/{len(stages)}단계)
[장소] {node_name(st.get('node', ''))}  [행동] {act}
[단계 설명] {st.get('text', '')}
{f'[선택지] ' + ' / '.join(c.get('text', '') for c in st.get('choices', [])) if st.get('choices') else ''}{f'[적 id] {", ".join(enemies)}' if enemies else ''}
[원래 대사]
{scene_text({'lines': old}) if old else '(없음 — 단계 설명으로 새로 쓴다)'}
[쓸 수 있는 NPC] {', '.join(npcs) or '장소에 맞는 npc:<역할>:<이름> 하나를 정해 계속 같은 이름으로'}
[바로 앞 단계]
{prev or '(처음 — 도입 규칙: 상황 → 이유 → 목표)'}

이 단계에 도착했을 때 나오는 대사를 3~5줄로 쓴다(lines). 선택·미니게임·전투 행동 자체는 게임이 하므로 그 직전까지만.{extra}"""
        if situ_only:
            props.pop("lines")
            req.remove("lines")
            user += "\n\n[이번에는] 원래 대사는 그대로 둔다. lines 는 쓰지 말고 " + situ[0] + " 칸만 쓴다."
        print(f"  … {'/'.join(map(str, path))} {act} ({node_name(st.get('node', ''))})", flush=True)
        res = ollama(a.model, a.host, user, {"type": "object", "required": req, "properties": props}, a.temp)
        row = {"path": path, "node": st.get("node"), "action": act, "lines": [] if situ_only else tidy(res.get("lines"), cnt)}
        bad += issues(row["lines"], "/".join(map(str, path)))
        if situ and isinstance(res.get(situ[0]), dict):
            row[situ[0]] = {k: tidy(res[situ[0]].get(k), cnt) for k in situ[1] if res[situ[0]].get(k)}
            for k, v in row[situ[0]].items():
                bad += issues(v, f"{'/'.join(map(str, path))}.{k}")
        prev = "\n".join(f"- {ln['who']}: {ln['text']}" for ln in (row["lines"] or old)[-3:])
        doc["stages"].append(row)
    if not doc["stages"]:
        print(f"  {a.id}: 채울 단계 없음")
        return None
    return save_draft(a.id, doc, bad)


# ---------------------------------------------------------------- 초안 저장·보기·반영
def save_draft(tid, doc, bad):
    DRAFTS.mkdir(parents=True, exist_ok=True)
    doc["_issues"] = bad
    p = DRAFTS / f"{tid}.json"
    p.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    show(doc)
    print(f"\n초안 → {p.relative_to(SRC.parent)}  (고칠 점 {len(bad)})")
    for b in bad:
        print("  ! " + b)
    print(f"읽고 고친 뒤: python tools/ollama_dialogue.py accept {tid}")
    return p


def show(doc):
    def pr(title, lines):
        print(f"\n[{title}]")
        for ln in lines:
            fu = ln.get("reaction", {}).get("follow_up", "")
            print(f"  {ln['who']} ({ln['emotion']}): {ln['text']}" + (f"\n      ↳ {fu}" if fu else ""))
    if "quest_id" in doc:
        if doc.get("intro"):
            pr("도입", doc["intro"])
        for i, ls in (doc.get("steps") or {}).items():
            pr(f"동선 {i}", ls)
        if doc.get("outro"):
            pr("마무리", doc["outro"])
    else:
        for st in doc["stages"]:
            pr(f"{'/'.join(map(str, st['path']))} {st['action']} {node_name(st.get('node', ''))}", st["lines"])
            for k in ("minigame_dialogue", "battle_dialogue", "deliver_dialogue"):
                for part, ls in (st.get(k) or {}).items():
                    pr(f"  {k}.{part}", ls)


def cmd_show(a):
    p = DRAFTS / f"{a.id}.json"
    show(json.loads(p.read_text(encoding="utf-8")))


def all_lines(doc):
    if "quest_id" in doc:
        groups = [doc.get("intro") or []] + list((doc.get("steps") or {}).values()) + [doc.get("outro") or []]
    else:
        groups = [st["lines"] for st in doc["stages"]] + [ls for st in doc["stages"] for k in SITU_KEYS for ls in (st.get(k) or {}).values()]
    return [ln for g in groups for ln in g]


SITU_KEYS = ("minigame_dialogue", "battle_dialogue", "deliver_dialogue")


FIX_MSG = "아래 고칠 점을 모두 고쳐라. 한 줄 안의 모든 문장 끝을 하나씩 확인하고, 문제 문장만이 아니라 줄 전체를 다시 써라.\n"


def revise(doc, msg, a, hist=None, quiet=False):
    """말로 고치기 한 번 — 바뀐 줄만 받아 line_id 로 덮어씀. 반환: 응답"""
    lines = all_lines(doc)
    cur = json.dumps([{k: ln.get(k) for k in ("line_id", "who", "text", "emotion", "reaction")} for ln in lines], ensure_ascii=False)
    user = f"[현재 대사]\n{cur}\n\n[수정 요청] {msg}\n\n요청에 해당하는 줄만 고쳐 {{\"changes\": [...]}} 로 답한다. line_id 는 그대로 쓰고, 고치지 않는 줄은 넣지 않는다."
    schema = {"type": "object", "required": ["changes"], "properties": {"changes": {"type": "array", "items": {
        "type": "object", "required": ["line_id", "text"],
        "properties": {"line_id": {"type": "string", "enum": [ln["line_id"] for ln in lines]}, "text": {"type": "string"},
                       "emotion": {"type": "string", "enum": EMOTIONS},
                       "reaction": line_schema()["properties"]["reaction"]}}}}}
    res = ollama(a.model, a.host, user, schema, a.temp, hist)
    by = {ln["line_id"]: ln for ln in lines}
    for ch in res.get("changes", []):
        ln = by.get(ch.get("line_id"))
        if not ln:
            continue
        if not quiet:
            print(f"  {ln['line_id']} {ln['who']}:\n    - {ln['text']}\n    + {ch['text']}")
        ln["text"] = ch["text"].strip()
        if ch.get("emotion") in EMOTIONS:
            ln["emotion"] = ch["emotion"]
        if ch.get("reaction"):
            ln["reaction"] = {k: v for k, v in ch["reaction"].items() if v and (k != "anim" or v in ANIMS)}
    doc["_issues"] = issues(all_lines(doc), "")
    return res


def cmd_edit(a):
    """초안을 보면서 말로 고치기 — 바뀐 줄만 받아 line_id 로 덮어씀(구조는 그대로)"""
    p = DRAFTS / f"{a.id}.json"
    doc = json.loads(p.read_text(encoding="utf-8"))
    show(doc)
    hist = []
    print("\n수정 요청을 쓰세요. 예) ln_03 하오체로 / 심방 말투를 더 다정하게 / 전체적으로 짧게 · fix = 남은 고칠 점 자동 수정 · show = 다시 보기 · 빈 줄 = 끝")
    while True:
        try:
            msg = input("\n> ").strip()
        except EOFError:
            break
        if not msg:
            break
        if msg == "show":
            show(doc)
            continue
        lines = all_lines(doc)
        if msg == "fix":   # 남은 '고칠 점'을 그대로 요청으로
            left = issues(lines, "")
            if not left:
                print("  고칠 점 없음")
                continue
            msg = FIX_MSG + "\n".join(left)
        print("  … 고치는 중", flush=True)
        res = revise(doc, msg, a, hist)
        if not res.get("changes"):
            print("  (바뀐 줄 없음 — 요청을 더 구체적으로: 줄 번호·말투·길이)")
        hist += [{"role": "user", "content": f"[수정 요청] {msg}"},
                 {"role": "assistant", "content": json.dumps(res, ensure_ascii=False)}]
        hist = hist[-6:]
        p.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(f"  저장됨 · 고칠 점 {len(doc['_issues'])}" + "".join(f"\n  ! {b}" for b in doc["_issues"]))
    print(f"끝. 반영하려면: python tools/ollama_dialogue.py accept {a.id}")


def cmd_accept(a):
    p = DRAFTS / f"{a.id}.json"
    doc = json.loads(p.read_text(encoding="utf-8"))
    doc.pop("_issues", None)
    doc.pop("_draft", None)
    if "quest_id" in doc:
        out = BUILD_OUT / f"{a.id}.json"
        if out.exists():   # 이미 반영된 장면(예: 도입)은 두고 새 장면만 덮어씀
            base = json.loads(out.read_text(encoding="utf-8"))
            if base.get("dialogues"):
                base.setdefault(str(base.get("part", "intro")), base.pop("dialogues"))
                base.pop("part", None)
            for k in ("intro", "outro"):
                if doc.get(k):
                    base[k] = doc[k]
            if doc.get("steps"):
                base.setdefault("steps", {}).update(doc["steps"])
            doc = {**base, "quest_id": a.id}
        out.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(f"→ {out.relative_to(SRC.parent)} (import_dialogue 가 반영). 확인: python tools/run_pipeline.py --fast")
        return
    f = SCEN / doc["file"]
    if f.name.startswith("_"):
        print(f"주의: {f.name} 은 tools/import_quest_pack.py 가 다시 만들 수 있는 파일 — 다시 가져오면 대사가 사라질 수 있음")
    d = json.loads(f.read_text(encoding="utf-8"))
    for st in doc["stages"]:
        node = d
        for k in st["path"]:
            node = node[k]
        if st["lines"]:
            node["dialogue"] = {**(node.get("dialogue") or {}), "lines": st["lines"]}
        for k in ("minigame_dialogue", "battle_dialogue", "deliver_dialogue"):
            if st.get(k):
                node[k] = st[k]
    f.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    if d.get("_pack") or f.name.startswith("_"):   # 가져오기가 다시 만드는 파일 → 보완층에도 기록(Gemini 대사가 없는 칸에만 다시 얹힘)
        LOCAL_FILL.mkdir(parents=True, exist_ok=True)
        lf = LOCAL_FILL / f"{a.id}.json"
        keep = json.loads(lf.read_text(encoding="utf-8")) if lf.exists() else {"_about": "로컬 AI 보완 대사 — tools/gemini_master.py 가 Gemini 대사가 빈 칸에만 얹음", "stages": {}}
        for st in doc["stages"]:
            pth = st["path"]
            key = f"main:{pth[2]}:{pth[4]}" if pth[0] == "main" else f"event:{d['events'][pth[1]]['id']}:{pth[3]}"
            keep["stages"][key] = {k: st[k] for k in ("lines", "minigame_dialogue", "battle_dialogue", "deliver_dialogue") if st.get(k)}
        lf.write_text(json.dumps(keep, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(f"   + 보완층 {lf.relative_to(SRC.parent)} (Gemini 재가져오기 후에도 유지)")
    print(f"→ {f.relative_to(SRC.parent)} 단계 {len(doc['stages'])}개 반영. 확인: python tools/run_pipeline.py --fast")


def jeju_like(region):
    """지역 관련 시나리오·이벤트 id — 시작 거점/동선 노드가 그 권역이거나 이벤트 trigger.region"""
    num = region.split("_")[1]
    out = []
    for f in sorted(SCEN.glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        sc = d.get("scenario") or {}
        if sc.get("id") and node_id(sc.get("start_node", "")).startswith(f"ND_{num}_"):
            out.append(sc["id"])
        for ev in d.get("events") or []:
            nodes = [node_id(st.get("node", "")) for st in ev.get("stages", [])]
            if (ev.get("trigger") or {}).get("region") == region or (ev.get("trigger") or {}).get("scenario") in out or (nodes and sum(n.startswith(f"ND_{num}_") for n in nodes) * 2 >= len(nodes)):
                out.append(ev["id"])
    return out


def all_scenario_ids():
    out = []
    for f in sorted(SCEN.glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        if (d.get("scenario") or {}).get("id"):
            out.append(d["scenario"]["id"])
        out += [ev["id"] for ev in d.get("events") or [] if ev.get("id")]
    return out


def cmd_batch(a):
    """권역 하나의 빈 곳 채우기: 확장 대사 없는 퀘스트 장면 + 대사 없는 시나리오·이벤트 단계(+상황별 대사) → 초안 + 자동 fix 1회"""
    region = a.region or ("MAP_00" if a.all_scenarios else sys.exit("--region MAP_17 처럼 권역을 주세요 (또는 --all-scenarios)"))
    num = region.split("_")[1]
    def in_region(q):   # 권역 조건이 있으면 그것, 없으면 동선 절반 이상이 그 권역
        r = (q.get("avail") or {}).get("region")
        rt = [node_id(n) for n in q.get("route", [])]
        return r == region if r else bool(rt) and sum(n.startswith(f"ND_{num}_") for n in rt) * 2 >= len(rt)
    qs = [q["id"] for q in STORY["quests"] if in_region(q)]
    qs = [q for q in qs if f"quest:{q}" in STORY["narratives"]]
    targets = [("quest", q) for q in qs] + [("scenario", t) for t in jeju_like(region)]
    if a.all_scenarios:   # 권역 대신 모든 시나리오 메인·이벤트의 빈 단계·상황별 대사
        targets = [("scenario", t) for t in all_scenario_ids()]
    print(f"[batch {region}] 퀘스트 {len(qs)} · 시나리오/이벤트 {len(targets) - len(qs)} — 모델 {a.model}", flush=True)
    done = []
    for kind, tid in targets:
        b = argparse.Namespace(**{**vars(a), "id": tid, "missing": True, "only": None, "chapter": None})
        print(f"\n=== {kind} {tid}", flush=True)
        try:
            p = cmd_quest(b) if kind == "quest" else cmd_scenario(b)
        except Exception as e:
            print(f"  ✗ {tid}: {e}", flush=True)
            continue
        if not p:
            continue
        doc = json.loads(p.read_text(encoding="utf-8"))
        if doc.get("_issues") and not a.no_fix:
            print(f"  … 자동 fix ({len(doc['_issues'])})", flush=True)
            try:
                revise(doc, FIX_MSG + "\n".join(doc["_issues"]), b, quiet=True)
                p.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
            except Exception as e:
                print(f"  fix 실패: {e}")
        done.append((tid, len(all_lines(doc)), len(doc.get("_issues", []))))
    print(f"\n[batch {region}] 초안 {len(done)}개 → {DRAFTS.relative_to(SRC.parent)}")
    for tid, n, bad in done:
        print(f"  {tid:<40} 대사 {n:>3}줄 · 고칠 점 {bad}")
    print("읽고 고친 뒤 하나씩: python tools/ollama_dialogue.py show/edit/accept <id>")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("cmd", choices=["list", "quest", "scenario", "show", "edit", "accept", "batch"])
    ap.add_argument("id", nargs="?")
    ap.add_argument("--only")
    ap.add_argument("--chapter", type=int)
    ap.add_argument("--region")
    ap.add_argument("--type")
    ap.add_argument("--model", default=os.environ.get("OLLAMA_MODEL", "gemma3:12b"))
    ap.add_argument("--host", default=os.environ.get("OLLAMA_HOST", "http://localhost:11434"))
    ap.add_argument("--temp", type=float, default=0.6)
    ap.add_argument("--missing", action="store_true", help="확장 대사가 이미 있는 장면·단계는 건너뜀(빈 곳만)")
    ap.add_argument("--no-fix", action="store_true", help="batch: 자동 fix 생략")
    ap.add_argument("--all-scenarios", action="store_true", help="batch: 권역 대신 모든 시나리오·이벤트의 빈 곳")
    a = ap.parse_args()
    if a.cmd not in ("list", "batch") and not a.id:
        sys.exit("id 가 필요합니다")
    {"list": cmd_list, "quest": cmd_quest, "scenario": cmd_scenario, "show": cmd_show, "edit": cmd_edit, "accept": cmd_accept, "batch": cmd_batch}[a.cmd](a)


if __name__ == "__main__":
    main()
