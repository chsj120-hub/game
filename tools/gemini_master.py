"""Gemini 통합 마스터 패키지(DAEDONG_GAME_MASTER_UNIFIED_V1.json) → 퀘스트팩 가져오기에 얹는 대사·소품·승급 서사.

import_quest_pack.py 가 퀘스트팩 레코드를 나눠 넣을 때 이 모듈을 불러, 같은 레코드에 Gemini 가 쓴 것을 덧입힌다.
충돌 규칙: Gemini 원고가 로컬 AI(Ollama 초안·자동 생성 서사)보다 우선. 로컬 AI 는 빈칸 보완·수정만.

  시나리오 chapters[].dialogues + stages[].stage_dialogue → stage.dialogue.lines (장 첫 단계에 장 대사, 같은 줄은 한 번)
  이벤트   enriched_dialogues + stages[].stage_dialogue   → 첫 단계 / 각 단계 dialogue.lines
  퀘스트·영입 enriched_dialogues(영입은 companion_chains 영입 대사 우선) → 서사 intro 끝에 이어 붙임
  unspoken_thanks_prop(말없이 건네지는 감사 소품)      → 서사 outro / 마지막 단계 끝 나레이션 줄
  companion_chains.promotion_quests                     → 동료 promotion[]·max_tier(서사 길이 2~4단계) + 승급 서사
  glossary(동료별 쉬운 말) + 본문 '말(풀이)'           → data_src/story/glossary_gemini.json (gen_story 가 사전에 합침)

  python tools/gemini_master.py   요약 보고만(파일 안 씀)
"""
import copy
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "data_src"
GEMINI = SRC / "gemini_import" / "2026-12-05" / "DAEDONG_GAME_MASTER_UNIFIED_V2.json"   # V2: 지역 시나리오 4·5장 대사 추가
GLOSS_OUT = SRC / "story" / "glossary_gemini.json"

ANIM_MAP = {"smile": "nod", "bow": "nod"}
ANIMS = {"nod", "shake_head", "gasp", "strike_pose", "sigh"}
EMOTIONS = {"neutral", "warm", "serious", "determined", "surprised", "humorous", "sad", "angry"}
NPC_ROLE_MAP = {"villager": "elder", "artisan": "merchant"}   # 초상·NPC 역할 표에 없는 역할 → 가까운 역할
GLOSS = {}   # 이번 가져오기에서 모은 쉬운 말 {말: 풀이}
STAT = Counter()


def load():
    return json.loads(GEMINI.read_text(encoding="utf-8")) if GEMINI.exists() else None


def records(u):
    """퀘스트팩과 같은 레코드 목록(quest_edit·companion_recruit·event·new_node·new_companion·hero_scenario_6ch·scenario)"""
    return list(u["quests_and_events"]["items"]) + list(u["national_scenarios"]["items"]) + list(u["regional_scenarios"]["items"])


def line(ln, npc_roles=None):
    """Gemini 대사 줄 → 확장 줄 스키마(docs/대사_작성_지침.md)에 맞춤"""
    who = str(ln.get("who", "hero"))
    if who.startswith("npc:"):
        p = who.split(":", 2)
        if len(p) == 3 and npc_roles is not None and p[1] not in npc_roles:
            who = f"npc:{NPC_ROLE_MAP.get(p[1], 'elder')}:{p[2]}"
    text = str(ln.get("text", "")).strip()
    out = {"who": who, "text": text}
    if ln.get("role_type"):
        out["role_type"] = ln["role_type"]
    if ln.get("emotion") in EMOTIONS:
        out["emotion"] = ln["emotion"]
    rc = ln.get("reaction") or {}
    if rc:
        r = {}
        if rc.get("sfx"):
            r["sfx"] = rc["sfx"]
        a = ANIM_MAP.get(rc.get("anim"), rc.get("anim"))
        if a in ANIMS:
            r["anim"] = a
        if rc.get("follow_up"):
            r["follow_up"] = rc["follow_up"]
        if r:
            out["reaction"] = r
    il = ln.get("illust") or {}
    if il.get("needed") and il.get("illust_id") and il.get("illust_prompt"):
        out["illust"] = {"needed": True, "illust_id": il["illust_id"], "illust_prompt": il["illust_prompt"]}
        STAT["일러스트 줄"] += 1
    refs = []
    for g in ln.get("glossary_refs") or []:
        m = re.search(re.escape(g) + r"\(([^)]+)\)", text)
        if m:   # 본문에 '말(풀이)' 로 풀어 쓴 것만 사전에 올림
            GLOSS.setdefault(g, m.group(1).strip())
            refs.append(g)
    if refs:
        out["glossary_refs"] = refs
    STAT["대사 줄"] += 1
    return out


def lines(ls, npc_roles=None):
    return [line(x, npc_roles) for x in (ls or []) if isinstance(x, dict) and str(x.get("text", "")).strip()]


def dedupe(ls):
    seen, out = set(), []
    for x in ls:
        k = (x["who"], x["text"])
        if k not in seen:
            seen.add(k)
            out.append(x)
    return out


def prop_lines(p):
    """말없이 건네지는 감사(소품) → 나레이션 줄"""
    if not p or not (p.get("scene_desc") or p.get("item_name")):
        return []
    STAT["감사 소품"] += 1
    out = [{"who": "narration", "role_type": "narration", "text": str(p.get("scene_desc") or p["item_name"]), "emotion": "warm",
            "reaction": {"sfx": "se_paper_rustle", "follow_up": f"말없이 남은 감사 — {p.get('item_name', '')}"}}]
    c = str(p.get("content", "")).strip()
    if c:
        out.append({"who": "narration", "role_type": "narration", "text": c if c.startswith("(") else f"「{c}」", "emotion": "warm"})
    return out


def apply_stages(stages, npc_roles, head=None, tail=None):
    """단계 목록에 stage_dialogue → dialogue.lines. tail 은 마지막 단계 끝에 붙임.
    head(장 대사)는 단계가 이미 가리킨 줄은 그 단계에서, 아무 단계도 안 가리킨 줄은 첫 단계에서(장 대사 순서대로) 나온다.
    같은 줄은 한 장에서 한 번만 — V2 처럼 단계 대사가 장 대사를 되풀이해도 두 번 나오지 않음(그 단계는 단계 text 로)"""
    head = head or []
    key = lambda x: (x["who"], x["text"])   # noqa: E731
    order = {key(x): i for i, x in enumerate(head)}
    own = [lines([st["stage_dialogue"]], npc_roles) if isinstance(st.get("stage_dialogue"), dict) else [] for st in stages]
    used, per = set(), []
    for ls in own:
        keep = [x for x in ls if key(x) not in used]
        used |= {key(x) for x in keep}
        per.append(keep)
    left = [x for x in head if key(x) not in used]
    if stages:
        per[0] = sorted(left + per[0], key=lambda x: order.get(key(x), len(head)))
    for j, st in enumerate(stages):
        ls = per[j]
        if len(ls) < len(own[j]):
            STAT["되풀이 줄 생략"] += len(own[j]) - len(ls)
        if j == len(stages) - 1 and tail:
            ls = ls + tail
        st.pop("stage_dialogue", None)
        if ls:
            st["dialogue"] = {**(st.get("dialogue") or {}), "lines": ls}
            STAT["단계 대사"] += 1


LOCAL_FILL = SRC / "story" / "local_fill"   # ollama_dialogue accept 가 남긴 로컬 AI 보완 대사


REVIEW_FIXES = SRC / "story" / "review_fixes"   # 검토 수정표(Gemini/Antigravity) — 원문 → 수정안. 가져올 때마다 다시 적용
WHO_FIX = {"npc:official:춘청 현령": "npc:official:춘천 현령"}


def _norm(s):
    return " ".join(str(s).split())


def load_review_fixes():
    """review_fixes/*.md 의 표 줄(| `시나리오 id` | 위치 | 화자 | 원문 | 수정안 | 이유 |) → [{sid, old, new}]"""
    out = []
    for p in sorted(REVIEW_FIXES.glob("*.md")) if REVIEW_FIXES.exists() else []:
        for ln in p.read_text(encoding="utf-8").splitlines():
            if not ln.startswith("| `"):
                continue
            c = [x.strip() for x in ln.strip().strip("|").split("|")]
            if len(c) >= 5 and c[3] and c[4]:
                out.append({"sid": c[0].strip("`"), "old": _norm(c[3]), "new": c[4].strip(), "src": p.name, "done": 0})
    return out


FIXES = load_review_fixes()


def _run_match(texts, old):
    """이어진 줄 묶음이 원문과 같으면 길이. '...' 생략이 있으면 앞·뒤 조각으로 맞춤"""
    parts = [x.strip() for x in old.replace("…", "...").split("...") if x.strip()]
    for k in range(1, 7):
        j = _norm(" ".join(texts[:k]))
        if j == old or (len(parts) > 1 and j.startswith(parts[0]) and j.endswith(parts[-1]) and all(x in j for x in parts)):
            return k
    return 0


def apply_review_fixes(obj, sid):
    """대사 줄 목록마다 수정표 적용: 한 줄 또는 같은 화자가 이어 말한 여러 줄(Gemini 가 합쳐 고친 것) → 수정안 한 줄"""
    fixes = [f for f in FIXES if f["sid"] == sid]
    if isinstance(obj, dict):
        if obj.get("who") in WHO_FIX:
            obj["who"] = WHO_FIX[obj["who"]]
        for v in obj.values():
            apply_review_fixes(v, sid)
    elif isinstance(obj, list):
        if fixes and obj and all(isinstance(x, dict) and isinstance(x.get("text"), str) for x in obj):
            i = 0
            while i < len(obj):
                who = str(obj[i].get("who", "")).split("@")[0]
                run = []
                for x in obj[i:i + 6]:
                    if str(x.get("who", "")).split("@")[0] != who:
                        break
                    run.append(x["text"])
                for f in fixes:
                    k = _run_match(run, f["old"])
                    if k:
                        obj[i]["text"] = f["new"]
                        del obj[i + 1:i + k]
                    elif len(f["old"]) >= 15 and f["old"] in _norm(obj[i]["text"]):   # 줄 일부만 고친 경우
                        obj[i]["text"] = _norm(obj[i]["text"]).replace(f["old"], f["new"])
                    else:
                        continue
                    if obj[i].get("glossary_refs"):
                        kept = [g for g in obj[i]["glossary_refs"] if re.search(rf"{re.escape(g)}[가-힣]{{0,2}}\(", obj[i]["text"])]
                        if kept:
                            obj[i]["glossary_refs"] = kept
                        else:
                            obj[i].pop("glossary_refs", None)
                    f["done"] += 1
                    STAT["검토 수정 반영"] += 1
                    break
                i += 1
        for v in obj:
            apply_review_fixes(v, sid)


def review_report():
    """반영 못 한 수정표 줄(원문을 못 찾음)"""
    return [f"{f['sid']}: {f['old'][:40]}…" for f in FIXES if not f["done"]]


def local_fill(tid):
    p = LOCAL_FILL / f"{tid}.json"
    return json.loads(p.read_text(encoding="utf-8")).get("stages", {}) if p.exists() else {}


def fill_stage(st, f):
    """Gemini 가 비운 칸에만 로컬 AI 대사(단계 대사·상황별 대사)"""
    if not f:
        return
    if f.get("lines") and not (st.get("dialogue") or {}).get("lines"):
        st["dialogue"] = {**(st.get("dialogue") or {}), "lines": f["lines"]}
        STAT["로컬 AI 보완 단계"] += 1
    for k in ("minigame_dialogue", "battle_dialogue", "deliver_dialogue"):
        if f.get(k) and not st.get(k):
            st[k] = f[k]
            STAT["로컬 AI 보완 상황별"] += 1


def apply_scenario(doc, r, npc_roles):
    """퀘스트팩 시나리오 문서(main.chapters) 에 Gemini 장·단계 대사와 엔딩 소품"""
    chs = doc["main"]["chapters"]
    gch = r.get("chapters") or []
    for i, ch in enumerate(chs):
        g = gch[i] if i < len(gch) else {}
        head = lines(g.get("dialogues"), npc_roles)
        tail = prop_lines(r.get("unspoken_thanks_prop")) if i == len(chs) - 1 else None
        apply_stages(ch.get("stages", []), npc_roles, head, tail)
        ch.pop("dialogues", None)
        if g.get("scene_desc"):
            ch["scene_desc"] = g["scene_desc"]
    for k in ("emotional_theme", "unspoken_thanks_prop"):
        if r.get(k):
            doc["main"][k] = r[k]
    lf = local_fill(doc["scenario"]["id"])
    for i, ch in enumerate(chs):
        for j, st in enumerate(ch.get("stages", [])):
            fill_stage(st, lf.get(f"main:{i}:{j}"))
    apply_review_fixes(doc["main"], doc["scenario"]["id"])


def apply_event(e, r, npc_roles):
    head = lines(r.get("enriched_dialogues"), npc_roles)
    apply_stages(e.get("stages", []), npc_roles, head, prop_lines(r.get("unspoken_thanks_prop")))
    for k in ("enriched_dialogues", "unspoken_thanks_prop"):
        e.pop(k, None)
    lf = local_fill(e["id"])
    for j, st in enumerate(e.get("stages", [])):
        fill_stage(st, lf.get(f"event:{e['id']}:{j}"))
    apply_review_fixes(e, "_events_quest_pack")
    STAT["이벤트"] += 1


def apply_story(st, r, route, npc_roles, extra=None):
    """퀘스트 서사(intro/steps/outro)에 Gemini 보강 대사와 감사 소품. st 가 없으면 새로 만든다"""
    st = st or {"status": "draft", "title": r.get("name", ""), "intro": {"bg": route[0], "lines": []}}
    head = lines(extra if extra else r.get("enriched_dialogues"), npc_roles)
    if head:
        intro = st.setdefault("intro", {"bg": route[0], "lines": []})
        intro["lines"] = dedupe(list(intro.get("lines", [])) + head)
    tail = prop_lines(r.get("unspoken_thanks_prop"))
    if tail:
        out = st.setdefault("outro", {"bg": route[-1], "lines": []})
        out["lines"] = list(out.get("lines", [])) + tail
    if r.get("heart_theme"):
        st["heart_theme"] = r["heart_theme"]
    STAT["퀘스트 서사"] += 1
    return st


def strip_record(q):
    for k in ("enriched_dialogues", "unspoken_thanks_prop", "scene_desc", "quest_heart_category", "heart_theme"):
        q.pop(k, None)
    return q


# ---------------------------------------------------------------- 동료 승급(서사 길이에 맞춘 2~4단계)
TIER_RE = re.compile(r"Tier\s*(\d)\s*(?:→\s*Tier\s*(\d))?")


def promo_target(p):
    m = TIER_RE.search(str(p.get("promo_step") or p.get("promo_stage") or ""))
    if not m:
        return None
    return int(m.group(2) or m.group(1))


def short_title(t):
    return re.sub(r"^승급(?:\s*퀘스트)?\s*\(\d차\)\s*:\s*", "", str(t)).strip()


def promotions(comp, chain, npc_roles, rep):
    """동료 행(comp: 현재 promotion[]·start_tier) + Gemini 사슬 → (새 promotion[], max_tier, {서사 키: 서사})"""
    start = int(comp.get("start_tier", comp.get("tier", 1)))
    old = {int(p["tier"]): p for p in comp.get("promotion", [])}
    pq = chain.get("promotion_quests") or []
    if not pq:
        return None
    # Gemini 의 'Tier a → Tier b' 표기는 사슬마다 들쭉날쭉(누적·같은 등급 반복) → 승급 퀘스트 하나 = 한 등급으로 보고,
    # 5등급을 넘으면 남은 퀘스트를 뒤 등급에 고르게 묶는다(예: 3등급 시작 4편 → 4등급 2편 · 5등급 2편, 3편 → 1편 · 2편)
    k = max(1, min(len(pq), 5 - start))
    sizes = [len(pq) // k] * k
    for i in range(len(pq) % k):
        sizes[k - 1 - i] += 1
    groups, at = [], 0
    for n in sizes:
        groups.append(pq[at:at + n])
        at += n
    out, narr = [], {}
    for i, g in enumerate(groups):
        t = start + 1 + i
        base = old.get(t) or copy.deepcopy(old[min(old, key=lambda k: abs(k - t))]) if old else None
        if base is None:
            rep.append(f"{comp['id']}: 승급 원형 없음 — 건너뜀")
            return None
        base = copy.deepcopy(base)
        base.update(id=f"promo_{comp['id']}_{t}", tier=t, min_rank=t)
        req = base.setdefault("requires", {})
        req["knowledge"] = {k: t for k in (req.get("knowledge") or {comp.get('primary_knowledge', 'sa'): t})}
        base["name"] = f"[{comp['name']}] {t}등급 승급 — " + " · ".join(short_title(p["title"]) for p in g)
        base["lore"] = " ".join(str(p.get("intro_context", "")) for p in g).strip()
        if g[0].get("scene_desc"):
            base["scene_desc"] = g[0]["scene_desc"]
        out.append(base)
        route = base.get("route") or [base.get("trigger_node")]
        intro = lines(g[0].get("dialogues"), npc_roles)
        outro = []
        for p in g[1:]:
            outro += lines(p.get("dialogues"), npc_roles)
        for p in g:
            outro += prop_lines(p.get("unspoken_thanks_prop"))
        n = {"title": base["name"]}
        if intro:
            n["intro"] = {"bg": base.get("trigger_node") or route[0], "lines": intro}
        if outro:
            n["outro"] = {"bg": route[-1], "lines": outro}
        narr[f"quest:{base['id']}"] = n
        STAT["승급 퀘스트"] += 1
    mx = start + len(out)
    if mx != int(comp.get("max_tier", 5)) or len(out) != len(old):
        rep.append(f"{comp['id']} {comp['name']}: 승급 {len(old)}→{len(out)}단계 · 최고 {comp.get('max_tier', 5)}→{mx}등급 ({chain.get('narrative_scale') or '서사 길이'})")
    return out, mx, narr


def write_glossary():
    GLOSS_OUT.write_text(json.dumps({"_about": "tools/gemini_master.py 생성 — Gemini 원고의 '말(풀이)' 와 동료별 glossary. gen_story 가 쉬운 말 사전에 합침(기본 사전에 없는 말만)",
                                     "glossary": dict(sorted(GLOSS.items()))}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


def chain_glossary(u):
    for c in u["companion_chains"]["items"]:
        for k, v in (c.get("glossary") or {}).items():
            GLOSS.setdefault(k, v)


if __name__ == "__main__":
    u = load()
    print("파일:", GEMINI.relative_to(ROOT) if u else "없음")
    if u:
        print({k: (v.get("count") if isinstance(v, dict) and "items" in v else "-") for k, v in u.items()})
