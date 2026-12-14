"""시나리오 파일(data_src/scenarios/*.json) 읽기·노드 이름 해석·검사 — content_expand.py 와 scenario_tool.py 가 함께 쓴다.

파일 1개 = 시나리오 1편:
  scenario  시작 설정  {id, name, hero_name, class, start_node, money, items{}, desc, portrait?, costume?, prompt_who?}
  main      메인 시나리오 {id, name, lore, era_note?, chapters[{chapter, tier, title, stages[]}]}
  tutorial  튜토리얼 단계 [{id, title, text, hint, cond}] (없으면 [] — 튜토리얼 없이 시작)
  events    이 시나리오 전용 추가 이벤트 [] (20_events 형식, 누구에게나 열림)
'scenario' 없이 events 만 있는 파일(_events_*.json)은 이벤트 묶음으로 읽는다(퀘스트팩 권역 이벤트 등).
노드 표기: 'ND_…' id, '@이름', 동명 노드가 여럿이면 '@권역이름:노드이름' (예: '@평안 남부:순천')
"""
import json
from collections import Counter, deque
from pathlib import Path

from common import DATA, SRC

SC_DIR = SRC / "scenarios"
ACTIONS = {"talk", "choice", "minigame", "deliver", "battle", "instance"}
CONDS = {"ack", "counter", "visited", "at_node", "has_item", "event_progress"}
COUNTERS = {"open_facilities", "open_map", "buy", "sell", "craft", "unpack", "heritage", "battle_win", "trade_accept", "trade_done",
            "save", "event_stage", "gather", "camp"}
EFFECT_KEYS = {"knowledge_xp", "money_mult", "money", "give", "take", "flag", "reputation", "recruit", "rumor", "unlock_landmark"}  # 24_story 대화 효과와 같은 키


def _load(n):
    return json.loads((DATA / n).read_text(encoding="utf-8"))


class World:
    """노드 이름 → id 조회와 동선 규칙 검사에 필요한 데이터"""
    def __init__(self):
        reg = _load("regions.json")
        self.nodes = {n["id"]: n for n in reg["nodes"]}
        self.rname = {r["id"]: r["name"] for r in reg["regions"]}
        self.adj = {r["id"]: set(r["adjacent"]) for r in reg["regions"]}
        for s in reg["sea_routes"]:
            a, b = self.nodes[s["a"]]["region"], self.nodes[s["b"]]["region"]
            if a != b:
                self.adj[a].add(b)
                self.adj[b].add(a)
        self.by_name = {}
        cnt = Counter(n["name"] for n in reg["nodes"])
        for n in reg["nodes"]:
            self.by_name.setdefault(n["name"], []).append(n["id"])
            self.by_name[f"{self.rname[n['region']]}:{n['name']}"] = [n["id"]]
        self.dup = {k for k, v in cnt.items() if v > 1}
        self.rules = _load("00_overview.json")["route_rules"]
        self.hub = {r["id"]: r["hub"] for r in reg["regions"]}
        self.notes = []   # route_autofix 가 고친 내용(보고용)
        self.ids = set()
        for f in DATA.glob("*.json"):
            d = json.loads(f.read_text(encoding="utf-8"))
            for v in d.values() if isinstance(d, dict) else []:
                if isinstance(v, list):
                    self.ids |= {r["id"] for r in v if isinstance(r, dict) and "id" in r}

    def resolve(self, ref, where, errs):
        if ref in self.nodes:
            return ref
        if isinstance(ref, str) and ref.startswith("@"):
            key = ref[1:]
            hit = self.by_name.get(key, [])
            if len(hit) == 1:
                return hit[0]
            if len(hit) > 1:
                opts = ", ".join(f"@{self.rname[self.nodes[i]['region']]}:{key}" for i in hit)
                errs.append(f"{where}: '{ref}' 같은 이름 노드가 {len(hit)}곳 → 권역을 붙이세요 ({opts})")
                return None
            near = [k for k in self.by_name if key in k or k in key][:5]
            errs.append(f"{where}: 노드 '{ref}' 없음" + (f" — 비슷한 이름: {', '.join('@' + k for k in near)}" if near else " (scenario_tool.py nodes 로 검색)"))
            return None
        errs.append(f"{where}: 노드 표기 '{ref}' — 'ND_…' id 또는 '@이름'")
        return None

    def check_route(self, ids, tier, where, errs, rules=None):
        rule = (rules or self.rules)[str(tier)]
        n0, n1 = rule["nodes"]
        ids = [x for i, x in enumerate(ids) if i == 0 or ids[i - 1] != x]   # 같은 노드에서 잇달아 하는 행동은 노드 1곳
        if not n0 <= len(ids) <= n1:
            errs.append(f"{where}: {tier}등급 장은 단계(노드) {n0}~{n1}개 — 지금 {len(ids)}개")
        regs = list(dict.fromkeys(self.nodes[i]["region"] for i in ids))
        if rule["scope"] == "same_region" and len(regs) != 1:
            errs.append(f"{where}: {tier}등급 장은 한 권역 안 — 지금 {', '.join(self.rname[r] for r in regs)}")
        elif rule["scope"] in ("adjacent", "nationwide"):
            r0, r1 = rule["regions"]
            if not r0 <= len(regs) <= r1:
                errs.append(f"{where}: {tier}등급 장은 권역 {r0}~{r1}곳 — 지금 {len(regs)}곳({', '.join(self.rname[r] for r in regs)})")
            if rule["scope"] == "adjacent":
                seen, q = {regs[0]}, deque([regs[0]])
                while q:
                    c = q.popleft()
                    for nb in self.adj[c]:
                        if nb in regs and nb not in seen:
                            seen.add(nb)
                            q.append(nb)
                if len(seen) != len(regs):
                    errs.append(f"{where}: {tier}등급 장의 권역들이 서로 이웃(육로·뱃길)이 아님 — {', '.join(self.rname[r] for r in regs)}")


# ================================================================ 동선 자동 보정 (route_autofix: true 인 파일)
def _km(a, b):
    return ((a[0] - b[0]) * 111.0) ** 2 + ((a[1] - b[1]) * 88.0) ** 2


def _travel(world, nid, nxt):
    nm = world.nodes[nid]["name"]
    to = world.nodes[nxt]["name"] if nxt else ""
    return {"node": nid, "action": "talk", "auto": True,
            "text": f"{nm}을(를) 지나며 {to + ' 쪽 ' if to else ''}소식을 묻는다." if to else f"{nm}에 들러 길을 살핀다."}


def autofix_stages(world, stages, tier, where, rules=None):
    """서사 단계는 그대로 두고, 동선 규칙(route_rules)에 맞게 '지나가는 길' 단계를 끼워 넣는다.
    같은 권역 규칙을 어긴 단계는 목적지 권역의 가장 가까운 노드로 옮긴다. 고친 내용은 notes 로 돌려준다."""
    if not stages or not all(st.get("node") in world.nodes for st in stages):
        return stages, []
    st = [dict(x) for x in stages]
    notes = []
    rule = (rules or world.rules)[str(tier)]
    N = world.nodes
    reg = lambda x: N[x["node"]]["region"]
    geo = lambda nid: N[nid].get("geo") or [0, 0]

    def visits():
        ids = [x["node"] for x in st]
        return [x for i, x in enumerate(ids) if i == 0 or ids[i - 1] != x]

    def regs():
        return list(dict.fromkeys(reg(x) for x in st))

    def near_in(r, nid, used=()):
        c = [n for n in N.values() if n["region"] == r and not n.get("hidden") and n["type"] in ("city", "town", "station") and n["id"] not in used]
        return min(c, key=lambda n: _km(n.get("geo") or [0, 0], geo(nid)))["id"] if c else world.hub[r]

    def path(a, b):
        prev, q = {a: None}, deque([a])
        while q:
            c = q.popleft()
            for nb in sorted(world.adj[c]):
                if nb not in prev:
                    prev[nb] = c
                    q.append(nb)
        out, c = [], prev.get(b)
        while c and c != a:
            out.append(c)
            c = prev[c]
        return out[::-1]

    if rule["scope"] == "same_region":
        cnt = Counter(reg(x) for x in st)   # 단계가 가장 많은 권역(동률이면 마지막 단계 권역)
        R = max(cnt, key=lambda r: (cnt[r], r == reg(st[-1])))
        for x in st:
            if reg(x) != R:
                old = x["node"]
                x["node"] = near_in(R, old)
                x["auto_moved"] = old
                notes.append(f"{where}: {N[old]['name']} → {N[x['node']]['name']} (등급 {tier}는 한 권역)")
    else:
        if rule["scope"] == "adjacent":
            i = 1
            while i < len(st):
                a, b = reg(st[i - 1]), reg(st[i])
                if a != b and b not in world.adj[a]:
                    for r in path(a, b):
                        nid = near_in(r, st[i]["node"])
                        st.insert(i, _travel(world, nid, st[i]["node"]))
                        notes.append(f"{where}: 이웃 권역 연결 {N[nid]['name']}")
                        i += 1
                i += 1
        r0 = rule["regions"][0]
        while len(regs()) < r0:
            have = regs()
            R = reg(st[0])
            cand = [r for r in sorted(world.adj[R]) if r not in have] or [r for h in have for r in sorted(world.adj[h]) if r not in have]
            if not cand:
                break
            nb = min(cand, key=lambda r: _km(geo(world.hub[r]), geo(st[0]["node"])))
            nid = near_in(nb, st[0]["node"])
            st.insert(0, _travel(world, nid, st[0]["node"]))
            notes.append(f"{where}: 권역 수 보충 {N[nid]['name']}({world.rname[nb]})")
    n0, n1 = rule["nodes"]
    guard = 0
    while len(visits()) < n0 and guard < 6:
        guard += 1
        last = st[-1]["node"]
        k = len(st) - 1
        while k > 0 and st[k - 1]["node"] == last:   # 같은 장소에서 잇는 마지막 장면들 앞에 끼운다
            k -= 1
        nid = near_in(N[last]["region"], last, set(visits()))
        st.insert(k, _travel(world, nid, last))
        notes.append(f"{where}: 노드 수 보충 {N[nid]['name']}")
    # ---- 너무 긴 동선: 대사(talk) 단계를 앞 단계 장소로 접는다(대사는 그대로, 장소만 합침). 같은 권역끼리 먼저
    r1 = rule.get("regions", [1, 1])[1] if rule["scope"] != "same_region" else 1
    guard = 0
    while (len(visits()) > n1 or len(regs()) > r1) and guard < 20:
        guard += 1
        over_reg = len(regs()) > r1

        def ok(i):
            if st[i]["node"] == st[i - 1]["node"] or st[i].get("action", "talk") not in ("talk", "choice"):
                return False
            if over_reg:   # 권역이 많으면: 그 권역에 남는 단계가 이것뿐인 경우만 접어서 권역 수를 줄인다
                return sum(1 for x in st if reg(x) == reg(st[i])) == 1
            return reg(st[i]) == reg(st[i - 1])
        cand = [i for i in range(1, len(st) - 1) if ok(i)]
        if not cand and not over_reg:   # 같은 권역끼리 접을 곳이 없으면 권역을 넘어 접되, 권역 수 하한은 지킨다
            r0 = rule.get("regions", [1, 1])[0] if rule["scope"] != "same_region" else 1
            cand = [i for i in range(1, len(st) - 1) if st[i]["node"] != st[i - 1]["node"] and st[i].get("action", "talk") in ("talk", "choice")
                    and len({reg(x) for j, x in enumerate(st) if j != i}) >= r0]
        cand.sort(key=lambda i: (not st[i].get("auto"), i))   # 끼워 넣은 단계부터
        if not cand:
            break
        i = cand[0]
        if st[i].get("auto"):
            del st[i]
            continue
        old = st[i]["node"]
        st[i]["node"] = st[i - 1]["node"]
        st[i]["auto_moved"] = old
        notes.append(f"{where}: {N[old]['name']} 장면을 {N[st[i]['node']]['name']}(으)로 합침(동선 {n0}~{n1}곳)")
    return st, notes


def _resolve_stage_dialogue_bg(st, world, where, errs):
    dlg = st.get("dialogue")
    if isinstance(dlg, dict):
        bg = dlg.get("bg")
        if isinstance(bg, str) and bg.startswith("@"):
            dlg["bg"] = world.resolve(bg, f"{where} dialogue.bg", errs)


def load_events(doc, w, world, errs):
    """events[] 검사·노드 해석 (시나리오 파일·이벤트 전용 파일 공용)"""
    events = []
    for e in doc.get("events", []):
        e = json.loads(json.dumps(e))
        for k in ("id", "name", "stages"):
            if not e.get(k):
                errs.append(f"{w} 이벤트 {e.get('id')}: {k} 비어 있음")
        e.setdefault("type", "event")
        tr = e.get("trigger")
        if isinstance(tr, dict) and isinstance(tr.get("node"), str) and tr["node"].startswith("@"):
            tr["node"] = world.resolve(tr["node"], f"{w} 이벤트 {e.get('id')} trigger.node", errs)
        blk = e.get("blockade")
        if isinstance(blk, dict):
            if isinstance(blk.get("node"), str) and blk["node"].startswith("@"):
                blk["node"] = world.resolve(blk["node"], f"{w} 이벤트 {e.get('id')} blockade.node", errs)
            dt = blk.get("detour")
            if isinstance(dt, dict):
                for dk in ("a", "b"):
                    if isinstance(dt.get(dk), str) and dt[dk].startswith("@"):
                        dt[dk] = world.resolve(dt[dk], f"{w} 이벤트 {e.get('id')} blockade.detour.{dk}", errs)
        for i, st in enumerate(e.get("stages", []), 1):
            st["node"] = world.resolve(st.get("node"), f"{w} 이벤트 {e.get('id')} {i}단계", errs)
            _resolve_stage_dialogue_bg(st, world, f"{w} 이벤트 {e.get('id')} {i}단계", errs)
        if doc.get("route_autofix"):
            e["stages"], notes = autofix_stages(world, e["stages"], e.get("tier", 1), f"{w} 이벤트 {e.get('id')}")
            world.notes += notes
        for i, st in enumerate(e.get("stages", []), 1):
            sw = f"{w} 이벤트 {e.get('id')} {i}단계"
            a = st.get("action", "talk")
            if a not in ACTIONS:
                errs.append(f"{sw}: action '{a}' (가능: {', '.join(sorted(ACTIONS))})")
            if a == "minigame" and st.get("minigame") not in world.ids:
                errs.append(f"{sw}: 미니게임 {st.get('minigame')} 없음")
            if a == "deliver" and st.get("item") not in world.ids:
                errs.append(f"{sw}: 납품 아이템 {st.get('item')} 없음")
            if a == "battle":
                for wv in st.get("waves", []):
                    for en in wv:
                        if en not in world.ids:
                            errs.append(f"{sw}: 적 {en} 없음")
            if a == "instance" and st.get("instance") not in world.ids:
                errs.append(f"{sw}: 연속전투 {st.get('instance')} 없음")
        if all(s["node"] for s in e.get("stages", [])):
            rerr = []
            world.check_route([s["node"] for s in e["stages"]], e.get("tier", 1), f"{w} 이벤트 {e.get('id')}", rerr)
            if doc.get("route_autofix"):   # 보정 후에도 안 맞는 동선은 서사 그대로 두고 경고만(런타임은 이벤트 동선을 검사하지 않음)
                world.notes += [f"[경고·동선 자유] {x}" for x in rerr]
                if rerr:
                    e["route_free"] = True
            else:
                errs += rerr
        events.append(e)
    return events


def load_file(path, world):
    """시나리오 파일 1개 → (scenario, main, steps, events, 오류 목록). 노드 표기는 id 로 바꿔서 돌려준다.
    'scenario' 가 없는 파일(예: _events_*.json)은 이벤트 묶음 — (None, None, [], events, 오류)"""
    errs = []
    doc = json.loads(Path(path).read_text(encoding="utf-8"))
    if "scenario" not in doc:
        return None, None, [], load_events(doc, Path(path).name, world, errs), errs
    sc, main = dict(doc["scenario"]), json.loads(json.dumps(doc["main"]))
    sid = sc["id"]
    w = Path(path).name
    for k in ("id", "name", "hero_name", "class", "start_node"):
        if not sc.get(k):
            errs.append(f"{w} scenario.{k} 비어 있음")
    if not sid.startswith("sc_"):
        errs.append(f"{w}: scenario.id 는 'sc_' 로 시작")
    sc["start_node"] = world.resolve(sc["start_node"], f"{w} scenario.start_node", errs)
    if sc["class"] not in world.ids:
        errs.append(f"{w}: 직업 {sc['class']} 없음 (cls_eosa · cls_merchant · cls_dosa)")
    for it in sc.get("items", {}):
        if it not in world.ids:
            errs.append(f"{w}: 시작 아이템 {it} 없음")
    main.setdefault("id", sc.get("main") or ("ev_main_" + sid[3:]))
    main["class"], main["scenario"], main["type"] = sc["class"], sid, "main"
    main.setdefault("lore", "창작")
    sc["main"] = main["id"]
    last_tier = 0
    for ch in main.get("chapters", []):
        where = f"{w} {ch.get('chapter')}장"
        if ch.get("tier", 0) < last_tier:
            errs.append(f"{where}: 장 등급은 1→5 순서로 오름(신분 Rank = 등급에서 열림)")
        last_tier = ch.get("tier", 0)
        for i, st in enumerate(ch.get("stages", []), 1):
            st["node"] = world.resolve(st.get("node"), f"{where} {i}단계", errs)
            _resolve_stage_dialogue_bg(st, world, f"{where} {i}단계", errs)
        if doc.get("route_autofix"):
            ch["stages"], notes = autofix_stages(world, ch.get("stages", []), ch.get("tier", 1), where)
            world.notes += notes
        ids = []
        for i, st in enumerate(ch.get("stages", []), 1):
            sw = f"{where} {i}단계"
            nid = st["node"]
            ids.append(nid)
            a = st.get("action", "talk")
            if a not in ACTIONS:
                errs.append(f"{sw}: action '{a}' (가능: {', '.join(sorted(ACTIONS))})")
            if not st.get("text"):
                errs.append(f"{sw}: text(대사) 비어 있음")
            if a == "choice":
                ch_ = st.get("choices", [])
                if len(ch_) < 2:
                    errs.append(f"{sw}: 선택지는 2개 이상")
                for c in ch_:
                    for k in c.get("effects", {}):
                        if k not in EFFECT_KEYS:
                            errs.append(f"{sw}: 선택 효과 '{k}' (가능: {', '.join(sorted(EFFECT_KEYS))})")
            if a == "minigame" and st.get("minigame") not in world.ids:
                errs.append(f"{sw}: 미니게임 {st.get('minigame')} 없음")
            if a == "deliver" and st.get("item") not in world.ids:
                errs.append(f"{sw}: 납품 아이템 {st.get('item')} 없음")
            if a == "battle":
                for wv in st.get("waves", []):
                    for e in wv:
                        if e not in world.ids:
                            errs.append(f"{sw}: 적 {e} 없음")
            if a == "instance" and st.get("instance") not in world.ids:
                errs.append(f"{sw}: 연속전투 {st.get('instance')} 없음")
        if all(ids) and ids:
            rerr = []
            world.check_route(ids, ch["tier"], where, rerr)
            if doc.get("route_autofix"):
                world.notes += [f"[경고·동선 자유] {x}" for x in rerr]
                if rerr:
                    ch["route_free"] = True
            else:
                errs += rerr
    steps = []
    sc["tutorial"] = sc.get("tutorial") or ("tut_" + sid[3:] if doc.get("tutorial") else "")
    for i, st in enumerate(doc.get("tutorial", []), 1):
        st = dict(st)
        st.setdefault("id", f"{sc['tutorial']}_{i:02d}")
        st["tutorial"] = sc["tutorial"]
        c = dict(st.get("cond", {"type": "ack"}))
        tw = f"{w} 튜토리얼 {i}"
        if c.get("type") not in CONDS:
            errs.append(f"{tw}: 조건 '{c.get('type')}' (가능: {', '.join(sorted(CONDS))})")
        if c.get("type") == "counter" and c.get("key") not in COUNTERS:
            errs.append(f"{tw}: 카운터 '{c.get('key')}' (가능: {', '.join(sorted(COUNTERS))})")
        if c.get("type") == "at_node":
            c["node"] = world.resolve(c.get("node"), tw, errs)
        if c.get("type") == "has_item" and c.get("item") not in world.ids:
            errs.append(f"{tw}: 아이템 {c.get('item')} 없음")
        st["cond"] = c
        steps.append(st)
    return sc, main, steps, load_events(doc, w, world, errs), errs


def load_all():
    world = World()
    out = {"scenarios": [], "mains": [], "steps": [], "events": [], "errors": []}
    seen = set()
    for f in sorted(SC_DIR.glob("*.json")):
        sc, main, steps, events, errs = load_file(f, world)
        if sc is None:   # 이벤트 전용 파일
            out["events"] += events
            out["errors"] += errs
            continue
        if sc["id"] in seen:
            errs.append(f"{f.name}: 시나리오 id {sc['id']} 중복")
        seen.add(sc["id"])
        out["scenarios"].append(sc)
        out["mains"].append(main)
        out["steps"] += steps
        out["events"] += events
        out["errors"] += errs
    out["autofix"] = world.notes
    return out
