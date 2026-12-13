"""퀘스트팩(quest/ALL_QUESTS_SCENARIOS_MASTER.jsonl) → 파이프라인 소스 파일로 나눠 넣기.

생성 데이터(data/*.json)는 직접 고치지 않는다. 레코드 종류별로 '사람이 고치는 소스'에 기록하고,
그다음 run_pipeline.py 가 평소처럼 data/ 를 다시 만든다. 다시 실행해도 같은 결과(퀘스트팩 몫만 교체).

  record_type          → 들어가는 곳
  quest_edit           → data_src/story/edits/50_quest_pack.json  quests{} + narratives{"quest:<id>"}
  companion_recruit    → 같은 파일 narratives{"quest:q_cp_<id>"} + overrides rows(영입 동선·조건)
  new_companion        → data_src/overrides/50_quest_pack.json  add 13_companions(동료) · 14_skills(고유 스킬)
  (보상 아이템·숨은 보스) → 같은 overrides add 02_equipment · 12_enemies
  new_node             → data_src/world_table.json added_nodes(pack=quest_pack) + data_src/node_geo.json
  scenario             → data_src/scenarios/<sc_id>.json (손으로 만든 파일은 건드리지 않음)
  event                → data_src/scenarios/_events_quest_pack.json (이벤트 전용 파일)
  hero_scenario_6ch    → docs/퀘스트팩_반영.md (6장 확장 설계 메모 — 런타임 미지원)

사용: python tools/import_quest_pack.py [--check]   (--check = 파일을 쓰지 않고 보고만)
"""
import json
import math
import re
import sys
from collections import Counter, defaultdict

from common import DATA, ROOT, SRC

sys.path.insert(0, str(ROOT / "tools" / "db15"))
import scenario_lib as SL  # noqa: E402
import gemini_master as GM  # noqa: E402

PACK = ROOT / "quest" / "ALL_QUESTS_SCENARIOS_MASTER.jsonl"
TAG = "quest_pack"
STORY_OUT = SRC / "story" / "edits" / "50_quest_pack.json"
OVR_OUT = SRC / "overrides" / "50_quest_pack.json"
EV_OUT = SRC / "scenarios" / "_events_quest_pack.json"
REPORT = ROOT / "docs" / "퀘스트팩_반영.md"

# ---- 점검 결과로 정한 매핑(퀘스트팩 id → 게임에 이미 있는 것)
COMP_MAP = {"cp_simcheong": "cp_c54", "cp_euljimundeok": "cp_c24", "cp_c42": "cp_c43"}   # 같은 인물이 이미 있음 / 번호 착오(역졸=c43)
COMP_SKIP = {"cp_c35": "일지매 — 동료 정의 없음", "cp_c36": "서북 퇴마사 — 동료 정의 없음", "cp_parkjega": "박제가 — 동료 정의 없음"}
NODE_MAP = {"ND_02_FORT_NAMHANHANBONG": "ND_02_FORT_NAMHANSANSEONG",                       # 남한산성(0.2km)
            "ND_14_FORT_UIJUJEONGGUNYEONG": "ND_14_SCENIC_UIJUBAEKMASANSEONGSEONGBYEOKMITMUGIGO"}  # 의주 백마산성(6.7km, 같은 유적)
GEO_FIX = {"ND_12_SCENIC_HAEJUGUWOLSANSAMSEONGSA": [38.50, 125.25],   # 구월산(은율·신천) — 팩 좌표는 해주 시내
           "ND_09_SCENIC_GYEONGJUMUNMUWANGREUNG": [35.75, 129.37],   # 대왕암은 바닷속 → 뭍(감은사지 쪽, 지도 해안선이 거칠어 조금 안쪽)
           "ND_04_ISLAND_ULLEUNGDOKDO": [37.40, 129.10]}   # 울릉도는 지도 밖 바다(걸어서 못 감) → 수토사가 출항하던 삼척 땅(은닉지는 부모 반대편 바다로 밀려나지 않게 내륙 쪽)
TYPE_MAP = {"island": "scenic"}
MINIGAME_MAP = {"mg_rhythm": "mg_jeonggan", "mg_rubbing": "mg_takbon"}   # 팩이 쓴 이름 → 게임 미니게임(정간보 장단·탁본)
RECIPE_MAP = {"spr_haeju_meok": "spr_haeju_muk"}   # 팩 보상 비전서 → 03 시트에 이미 있는 비전서
QUEST_SKIP = {"q_rcp_bunwon_baekja": "q_rcp_bunwon_porcelain 이 같은 분원 백자 비전서를 이미 줌"}
SKILL_NAMES = {
    "sk_gyeonhwon_roar": ("후백제 패왕의 포효", "enemies"), "sk_doseon_bibo": ("비보풍수", "allies"),
    "sk_ondal_shield": ("아단성 방패", "allies"), "sk_joheon_righteous": ("칠백 의사의 의기", "allies"),
    "sk_toegye_gyeong": ("경(敬)의 가르침", "allies"), "sk_kimyushin_hwarang": ("화랑 검무", "enemy"),
    "sk_yulgok_ipji": ("입지(立志)", "allies"), "sk_sejong_hunmin": ("훈민정음 반포", "allies"),
    "sk_kimjongseo_sixforts": ("육진 개척", "allies"), "sk_simcheong_filial": ("공양미 삼백 석", "allies"),
    "sk_eulji_salsu": ("살수 수공", "enemies"),
}
QTYPE_NORM = {"folktale_30": "folktale", "post_ending_common": "post_ending", "post_ending_hidden_boss": "post_ending",
              "shop_intro_lifestyle": "intro", "specialty_trade": "trade_story"}   # hero_mandatory_<영웅>_ch<n> → hero_mandatory
QTYPE_MULT = {"folktale": {"rep": 1.0, "money": 0.6}, "post_ending": {"rep": 1.5, "money": 1.2}, "intro": {"rep": 0.5, "money": 0.5},
              "trade_story": {"rep": 0.6, "money": 1.2}, "hero_mandatory": {"rep": 1.2, "money": 0.8}}
SCENE_MG_MAP = {"mg_heritage_quiz": "mg_history_timeline"}   # 장(章) 미니게임은 21 시트 것만 — 유산 문답은 답사 전용
HERO_SCENARIO = {"mandeok": "sc_jeju_mandeok", "parkmunsu": "sc_nation_tongsinsa", "jeonuchi": "sc_nation_baekdu_halla"}   # 영웅 필수 퀘스트 → 그 영웅 시나리오에서만
SC_HERO = {   # 시나리오 주인공 → (초상 프롬프트 인물 설명, 복식 키 prompt_lib.COSTUME)
    "견훤": ("Gyeon Hwon (867-936), founder king of Later Baekje", "silla"),
    "이순신 전령": ("a young Joseon naval messenger serving admiral Yi Sun-sin in 1597", "military"),
    "온달": ("General Ondal of Goguryeo, the 'fool' who became a great general with Princess Pyeonggang", "goguryeo"),
    "계백": ("General Gyebaek (?-660) of Baekje at the battle of Hwangsanbeol", "baekje"),
    "김유신": ("General Kim Yu-sin (595-673) of Silla, hwarang leader", "silla"),
    "영남 의병장": ("a Yeongnam righteous-army (uibyeong) leader of the 1592 Imjin war", "military"),
    "율곡 이이": ("Yulgok Yi I (1536-1584), Joseon Confucian scholar", "scholar"),
    "김정호": ("Kim Jeong-ho (1804-1866), Joseon cartographer of the Daedongyeojido", "scholar"),
    "세종대왕": ("King Sejong the Great (1397-1450) of Joseon, creator of Hangul", "king"),
    "심청": ("Sim Cheong, the filial daughter of the Korean folktale", "maiden"),
    "을지문덕": ("General Eulji Mundeok of Goguryeo, victor of the Salsu river battle in 612", "goguryeo"),
    "김종서": ("General Kim Jong-seo (1383-1453), pioneer of the six northern garrisons", "military"),
    "김만덕": ("Kim Man-deok (1739-1812), Jeju island merchant and philanthropist", "jeju_merchant_woman"),
    "박문수": ("Bak Mun-su (1691-1756), legendary Joseon royal secret inspector", "eosa"),
    "전우치": ("Jeon U-chi, Joseon Taoist wizard of legend", "dosa"),
    "장보고": ("Jang Bo-go (?-846), Silla maritime trade king of Cheonghaejin", "silla_sea"),
    "안용복": ("An Yong-bok, 17th-century Joseon fisherman who defended Ulleungdo and Dokdo", "boatman"),
}
STORY_ITEMS = {   # 팩 보상에만 이름이 나오는 아이템 — 퀘스트 보상(acquire.type=story)으로 정의
    "eq_daedong_master_scroll": {"name": "대동여지도 진본 22첩", "slot": "book", "family": "sa", "element": "none", "stats": {}, "weight": 1.0},
    "eq_samhan_dragon_seal": {"name": "삼한 황룡 옥새", "slot": "accessory", "family": "none", "element": "holy",
                              "stats": {"res": 0.2, "atk": 8, "def": 6}, "weight": 0.5},
}


def km(a, b):
    return math.hypot((a[0] - b[0]) * 111.0, (a[1] - b[1]) * 88.0)


def remap(obj, table):
    s = json.dumps(obj, ensure_ascii=False)
    for a, b in table.items():
        s = s.replace(f'"{a}"', f'"{b}"').replace(f"'{a}'", f"'{b}'")
    return json.loads(s)


def fix_route(W, rules, her_node, route, story, tier, where, notes, her_end=None):
    """동선(노드 id, 마지막은 유산 id 가능) + 서사 steps[동선 노드별] 을 규칙(route_rules/lore_quest_rules)에 맞춘다.
    접힌 노드의 대사는 앞 장면에 이어 붙이고, 끼워 넣은 길목은 짧은 독백 장면을 만든다. → (route, story, 남은 오류)"""
    nodes_ = [her_node.get(x, x) for x in route]
    if her_end and (not nodes_ or nodes_[-1] != her_node[her_end]):
        nodes_.append(her_node[her_end])
    if any(n not in W.nodes for n in nodes_):
        return route, story, [f"{where}: 알 수 없는 노드 {[n for n in nodes_ if n not in W.nodes]}"]
    steps = (story or {}).get("steps") or []
    st = [{"node": n, "action": "talk", "_si": i} for i, n in enumerate(nodes_)]
    st, nts = SL.autofix_stages(W, st, tier, where, rules)
    notes += nts
    groups = []
    for x in st:
        if groups and groups[-1][0] == x["node"]:
            groups[-1][1].append(x)
        else:
            groups.append((x["node"], [x]))
    new_route = [g[0] for g in groups]
    errs = []
    W.check_route(new_route, tier, where, errs, rules)
    if story and steps:
        new_steps = []
        for node, grp in groups:
            src = [steps[x["_si"]] for x in grp if "_si" in x and x["_si"] < len(steps)]
            if src:
                base = json.loads(json.dumps(src[0]))
                base["bg"] = node
                for o in src[1:]:
                    base["lines"] = base.get("lines", []) + o.get("lines", [])
                    base["cast"] = list(dict.fromkeys(base.get("cast", []) + o.get("cast", [])))
                    if o.get("choices") and not base.get("choices"):
                        base["choices"] = o["choices"]
            else:
                txt = next((x["text"] for x in grp if x.get("auto")), "길을 재촉한다.")
                base = {"bg": node, "cast": ["hero"], "lines": [{"who": "hero", "text": txt}]}
            new_steps.append(base)
        story = dict(story)
        story["steps"] = new_steps
        if isinstance(story.get("outro"), dict) and story["outro"].get("bg") not in new_route:
            story["outro"] = dict(story["outro"], bg=new_route[-1])
    if her_end:
        new_route[-1] = her_end
    return new_route, story, errs


def disc(r):
    """팩 발견 조건 {sa, rumor, method} → 노드 discover {skill, sa, clue} (은닉 노드만)"""
    d = r.get("discover")
    if not d or not r.get("hidden"):
        return None
    out = {"skill": d.get("method", "search") if d.get("method") in ("search", "gather", "camp", "hunt") else "search",
           "sa": max(0, min(10, int(d.get("sa", 0))))}
    if r.get("note"):
        out["clue"] = r["note"]
    return out


def norm_companion(row, rep):
    """팩 동료를 동료 규칙에 맞춤: 시작 1~3등급(높은 인물은 3등급 영입 후 승급), 시작 지식 합 = 시작 등급"""
    import companions as CP
    t = int(row["tier"])
    st = min(3, t)
    if st != t:
        rep["동료 등급 조정"].append(f"{row['id']} {row['name']}: 시작 {t}→{st}등급(승급 퀘스트로 {t}등급 이상)")
    prim = row.get("primary_knowledge") or row["family"]
    hits = [k for k in (row.get("knowledge_add") or row.get("knowledge") or {}) if k != row["family"]] or [prim]
    kn, primary = CP.allocate_knowledge(st, row["family"] if row["family"] in ("yu", "bul", "seon") else "none", hits)
    row.update(tier=st, start_tier=st, max_tier=5, knowledge=dict(kn), knowledge_add=dict(kn),
               primary_knowledge=primary, knowledge_per_promotion={primary: 1})


def make_promotions(c, W):
    import companions as CP
    import game_ref as G
    home_id = c["recruit"]["route"][-1]
    home = next((n for n in G.NODES if n["id"] == home_id), None) or next(n for n in G.NODES if n["id"] == c["recruit"]["route"][0])
    src = {"id": c["id"], "name": c["name"], "start_tier": c["tier"], "family": c["family"], "category": c.get("category", ""),
           "role_text": c.get("role", ""), "desc": c.get("desc", ""), "item": c.get("signature_item", ""), "skill": "",
           "home": home, "primary": c["primary_knowledge"]}
    keep = ("id", "tier", "name", "lore", "min_rank", "trigger_node", "requires", "route", "steps")
    return [{k: q[k] for k in keep if k in q} for q in CP.promotions(src)]


GEM = GM.load()   # Gemini 통합 마스터가 있으면 그 레코드(같은 형식 + 대사·소품·승급 서사)를 원본으로


def load_pack():
    if GEM:
        return GM.records(GEM)
    recs = [json.loads(line) for line in PACK.read_text(encoding="utf-8").splitlines() if line.strip()]
    return recs


def npc_roles():
    roles = {"official", "monk", "elder", "soldier", "merchant", "shaman", "scholar", "fisher", "innkeeper", "traveler"}
    tf = DATA / "25_townsfolk.json"
    if tf.exists():
        roles |= {r["id"] for r in json.loads(tf.read_text(encoding="utf-8")).get("roles", []) if "id" in r}
    roles |= {p.stem[4:] for p in (ROOT / "assets" / "portraits").glob("npc_*.png")}
    return roles


def main(check=False):
    recs = load_pack()
    reg = json.loads((DATA / "regions.json").read_text(encoding="utf-8"))
    nodes = {n["id"]: n for n in reg["nodes"]}
    her_by_node = defaultdict(list)
    for h in json.loads((DATA / "01_heritage.json").read_text(encoding="utf-8"))["heritage"]:
        her_by_node[h["node"]].append(h["id"])
    comps = {c["id"]: c for c in json.loads((DATA / "13_companions.json").read_text(encoding="utf-8"))["companions"]}
    skills = {s["id"] for s in json.loads((DATA / "14_skills.json").read_text(encoding="utf-8"))["skills"] if s.get("generated") != "override"}
    by_type = defaultdict(list)
    for r in recs:
        by_type[r["record_type"]].append(r)
    rep = defaultdict(list)
    OVV = json.loads((DATA / "00_overview.json").read_text(encoding="utf-8"))
    W = SL.World()
    her_node = {h["id"]: h["node"] for h in json.loads((DATA / "01_heritage.json").read_text(encoding="utf-8"))["heritage"]}
    notes = []

    # ---- 공통 id 매핑(중복 노드의 유산 id 포함)
    table = dict(COMP_MAP) | dict(NODE_MAP) | dict(MINIGAME_MAP) | dict(RECIPE_MAP)
    for r in by_type["new_node"]:
        if r["node_id"] in NODE_MAP and her_by_node.get(NODE_MAP[r["node_id"]]):
            table[r["heritage"]] = her_by_node[NODE_MAP[r["node_id"]]][0]
    recs = [remap(r, table) for r in recs]
    by_type = defaultdict(list)
    for r in recs:
        by_type[r["record_type"]].append(r)
    rep["매핑"] = [f"{a} → {b}" for a, b in table.items()]
    roles = npc_roles()
    chains = {c["companion_id"]: c for c in remap(GEM["companion_chains"]["items"], table)} if GEM else {}

    # ================================================================ 1) 새 노드 → world_table.added_nodes + node_geo
    wt = json.loads((SRC / "world_table.json").read_text(encoding="utf-8"))
    geo = json.loads((SRC / "node_geo.json").read_text(encoding="utf-8"))
    added = [a for a in wt.get("added_nodes", []) if not (isinstance(a, dict) and a.get("pack") == TAG)]
    new_nodes = []
    for r in by_type["new_node"]:
        if r["node_id"] in nodes and nodes[r["node_id"]].get("pack") != TAG:
            rep["새 노드(이미 있음)"].append(r["node_id"])
            continue
        if r["node_id"] in NODE_MAP.values():
            continue
        g = GEO_FIX.get(r["node_id"], r["geo"])
        typ = TYPE_MAP.get(r["type"], r["type"])
        row = {"region": r["region"], "name": r["name"], "type": typ, "id": r["node_id"], "hidden": bool(r.get("hidden")),
               "note": r.get("note", ""), "lore": r.get("lore", "역사"), "facilities": r.get("facilities", []),
               "discover": disc(r), "heritage_id": r.get("heritage"), "pack": TAG}
        if row["hidden"]:   # 은닉지는 같은 권역의 가장 가까운 고을·도시가 부모(발견 반경 기준)
            cands = [n for n in reg["nodes"] if n["region"] == r["region"] and not n.get("hidden") and n["type"] in ("city", "town") and n.get("geo")]
            par = min(cands, key=lambda n: km(g, n["geo"]))
            row["parent"] = par["name"]
            rep["새 노드"].append(f"{r['node_id']} {r['name']} ({typ}, 은닉 · 부모 {par['name']} {km(g, par['geo']):.0f}km)")
        else:
            rep["새 노드"].append(f"{r['node_id']} {r['name']} ({typ})")
        new_nodes.append(row)
        geo.setdefault(r["region"], {})[r["name"]] = [round(g[0], 4), round(g[1], 4), "B"]
    wt["added_nodes"] = added + new_nodes
    new_node_ids = {x["id"] for x in new_nodes}
    known_nodes = set(nodes) | new_node_ids

    # ================================================================ 2) 동료 → overrides
    ov = {"_about": "tools/import_quest_pack.py 생성 — 퀘스트팩 동료·스킬·보상·보스. 직접 고치면 다음 가져오기에서 덮어씀(고칠 값은 다른 overrides 파일에)",
          "rows": {}, "add": {"13_companions.json:companions": [], "14_skills.json:skills": [], "02_equipment.json:items": [], "12_enemies.json:enemies": []}}
    new_cp = {}
    for r in by_type["new_companion"]:
        cid = r["companion_id"]
        if cid in comps and comps[cid].get("generated") != "override":
            rep["새 동료(이미 있음 → 영입 서사만)"].append(f"{cid} {r['name']}")
            continue
        row = {k: r[k] for k in ("name", "family", "role", "tier", "start_tier", "max_tier", "yu_bul_seon_type", "element", "hp", "atk", "def",
                                 "speed", "res", "skills", "knowledge", "knowledge_add", "knowledge_per_promotion", "primary_knowledge",
                                 "carry_bonus", "signature_item", "category", "era", "desc") if k in r}
        row = {"id": cid, **row, "recruit": r["recruit"], "lore_tag": "설화" if "설화" in str(r.get("category", "")) else "역사",
               "promotion": [], "pack": TAG}
        norm_companion(row, rep)
        new_cp[cid] = row
        for sk in r["skills"]:
            if sk in skills or any(s["id"] == sk for s in ov["add"]["14_skills.json:skills"]):
                continue
            nm, tgt = SKILL_NAMES.get(sk, (sk, "enemy"))
            t = int(r["tier"])
            if tgt in ("enemy", "enemies"):
                eff = {"stun_turns": 1} if r["role"] == "tank" else {}
                srow = {"id": sk, "name": nm, "owner": "companion", "target": tgt, "ap_cost": 3, "power": round(1.0 + 0.15 * t, 2),
                        "element": r["element"], "affinity": r["family"], "cooldown": 3, "effects": eff}
            else:
                eff = {"heal_pct": round(0.08 + 0.02 * t, 2)} if r["role"] == "support" else {"buff": {"def_pct": round(0.1 + 0.03 * t, 2)}, "buff_turns": 3}
                srow = {"id": sk, "name": nm, "owner": "companion", "target": tgt, "ap_cost": 3, "power": 0.0,
                        "element": "weapon", "affinity": "weapon", "cooldown": 4, "effects": eff}
            ov["add"]["14_skills.json:skills"].append(srow)
    ov["add"]["13_companions.json:companions"] = list(new_cp.values())

    # ================================================================ 3) 퀘스트·서사 → story edits
    story = {"_about": "tools/import_quest_pack.py 생성(퀘스트팩). 손으로 다듬을 문장은 60_*.json 같은 뒤 번호 파일에 같은 키로 덮어쓰세요.",
             "quests": {}, "narratives": {}}
    qtype = Counter()
    for r in by_type["quest_edit"]:
        qid = r["quest_id"]
        q = GM.strip_record({k: v for k, v in r.items() if k not in ("record_type", "region", "quest_id", "story")})
        q["id"] = qid
        q.setdefault("reward", {})
        if not q.get("avail"):
            q["avail"] = {"region": r["region"]} if r.get("region", "").startswith("MAP_") else {}
        if qid in QUEST_SKIP:
            rep["퀘스트 제외"].append(f"{qid} — {QUEST_SKIP[qid]}")
            continue
        t = q["type"]
        m = re.match(r"hero_mandatory_(\w+?)_ch(\d+)$", t)
        if m:
            q["type"], q["hero"], q["chapter"] = "hero_mandatory", m.group(1), int(m.group(2))
            q["avail"] = dict(q["avail"], scenario=HERO_SCENARIO[m.group(1)])
        else:
            q["type"] = QTYPE_NORM.get(t, t)
        if q["type"] == "post_ending":
            q["avail"] = dict(q["avail"], ending_done=True)
        q["avail"].pop("min_rank", None)   # 등급 조건은 퀘스트 min_rank 가 맡음
        if q["type"] == "lore":
            hid = q["reward"].get("heritage_unlock")
            q["tier"] = max(4, int(q["tier"]))
            q["rules"] = "lore_quest_rules"
            route, st, errs = fix_route(W, OVV["lore_quest_rules"], her_node, q["route"], r.get("story"), q["tier"], f"퀘스트 {qid}", notes, her_end=hid)
        else:
            route, st, errs = fix_route(W, None, her_node, q["route"], r.get("story"), q["tier"], f"퀘스트 {qid}", notes)
            if errs and int(q["tier"]) < 5 and str(r.get("region")) == "NATIONAL":   # 멀리 떨어진 권역을 잇는 전국 퀘스트 → 5등급(전국 동선)
                route5, st5, errs5 = fix_route(W, None, her_node, q["route"], r.get("story"), 5, f"퀘스트 {qid}", notes)
                if not errs5:
                    rep["퀘스트 등급 상향(전국 동선)"].append(f"{qid}: {q['tier']}→5등급")
                    q["tier"], q["min_rank"], route, st, errs = 5, max(int(q.get("min_rank", 1)), 4), route5, st5, []
        if not errs and len(set(route)) != len(route):
            errs = [f"퀘스트 {qid}: 동선 중복 노드 {route}"]
        if errs:
            rep["퀘스트 제외(동선 규칙)"] += errs
            continue
        if route != q["route"]:
            rep["퀘스트 동선 보정"].append(f"{qid}: {len(q['route'])}→{len(route)}곳")
        q["route"] = route
        story["quests"][qid] = q
        qtype[q["type"]] += 1
        if GEM:
            st = GM.apply_story(st, r, route, roles)
        if st:
            story["narratives"][f"quest:{qid}"] = st
        if q["reward"].get("item") in STORY_ITEMS:
            STORY_ITEMS[q["reward"]["item"]]["quest"] = qid
    rows = ov["rows"]
    for r in by_type["companion_recruit"]:
        cid = r["companion_id"]
        if cid in COMP_SKIP:
            rep["영입 제외"].append(f"{r['quest_id']} {r['name']} — {COMP_SKIP[cid]}")
            continue
        qid = f"q_{cid}"
        tier = new_cp[cid]["tier"] if cid in new_cp else comps.get(cid, {}).get("tier", 1)
        route, st, errs = fix_route(W, None, her_node, r["route"], r.get("story"), tier, f"영입 {qid}", notes)
        if errs:
            rep["영입 제외(동선 규칙)"] += errs
            continue
        if route != r["route"]:
            rep["영입 동선 보정"].append(f"{qid}: {len(r['route'])}→{len(route)}곳")
        r = dict(r, route=route)
        if GEM:
            st = GM.apply_story(st, r, route, roles, (chains.get(cid, {}).get("recruit_quest") or {}).get("dialogues"))
        if st:
            story["narratives"][f"quest:{qid}"] = st
        if cid in new_cp:
            new_cp[cid]["recruit"] = {"min_rank": int(r.get("min_rank", new_cp[cid]["recruit"].get("min_rank", 1))), "route": r["route"],
                                      "condition": r.get("condition", "")}
        elif cid in comps:
            rows[cid] = {"recruit": {"route": r["route"], "condition": r.get("condition", "")}}
        else:
            rep["영입 제외"].append(f"{qid} — 동료 {cid} 없음")

    for c in new_cp.values():
        c["promotion"] = make_promotions(c, W)
    if GEM:   # 동료 승급: Gemini 사슬(서사 길이 2~4단계)이 우선 — 동선·조건은 같은 등급의 기존 승급을 이어 씀
        for cid, ch in chains.items():
            comp = new_cp.get(cid) or comps.get(cid)
            if not comp or cid in COMP_SKIP:
                continue
            got = GM.promotions(comp, ch, roles, rep["승급(Gemini 서사 길이)"])
            if not got:
                continue
            prom, mx, narr = got
            if cid in new_cp:
                comp["promotion"], comp["max_tier"] = prom, mx
            else:
                rows.setdefault(cid, {}).update(promotion=prom, max_tier=mx)
            story["narratives"].update(narr)
    if GEM:
        GM.apply_review_fixes(story["narratives"], "50_quest_pack")
    used_types = set(qtype)
    ov["overview"] = {"economy": {"quest_type_mult": {k: v for k, v in QTYPE_MULT.items() if k in used_types
                                                       and k not in OVV["economy"]["quest_type_mult"]}}}
    rep["동선 보정 메모"] = notes

    # ---- 보상 아이템·숨은 보스
    for iid, it in STORY_ITEMS.items():
        q = it.pop("quest", None)
        ov["add"]["02_equipment.json:items"].append({"id": iid, "tier": 5, **it, "acquire": {"type": "story", "quest": q}, "affinity": it["family"] if it["family"] in ("yu", "bul", "seon") else "none"})
    for r in by_type["quest_edit"]:
        hb = r.get("hidden_boss")
        if hb:
            ov["add"]["12_enemies.json:enemies"].append({
                "id": hb["enemy_id"], "name": hb["name"], "kind": "dragon", "yu_bul_seon_type": "seon", "tier": 5, "enemy_tier": "NORMAL",
                "hp": hb["hp"], "atk": hb["atk"], "def": hb["def"], "speed": 115, "combat_scale": 1.3, "base_ap": 3, "element": "holy",
                "res": {"holy": 0.5, "yin": -0.3}, "flee_rate": 0.0, "capturable": False, "skills": ["sk_en_heukryong_eruption", "sk_en_bite"],
                "lore_tag": "창작", "boss_tier": 5, "enrage": {"hp_ratio": 0.3, "atk_mult": 1.3}, "drops": [{"id": "mat_meteor_iron", "rate": 1.0}],
                "spawn_conditions": {"regions": [], "terrains": [], "allowed_time": "ANY"}, "quest_only": r["quest_id"]})

    # ================================================================ 4) 시나리오·이벤트
    sc_files = {}
    for r in by_type["scenario"]:
        sid = r["scenario_id"]
        path = SRC / "scenarios" / f"{sid}.json"
        if path.exists() and json.loads(path.read_text(encoding="utf-8")).get("_pack") != TAG:
            rep["시나리오(이미 있음 — 손 작업 유지)"].append(sid)
            continue
        chapters = r.get("chapters") or (r["main"].get("chapters") if isinstance(r.get("main"), dict) else [])
        chapters = remap(chapters, SCENE_MG_MAP)
        doc = {"_pack": TAG, "_about": "tools/import_quest_pack.py 생성 — 고칠 때는 _pack 줄을 지우면 다음 가져오기에서 덮어쓰지 않음",
               "route_autofix": True,
               "scenario": {"id": sid, "name": r["name"], "hero_name": r["hero_name"], "class": r["class"], "start_node": r["start_node"],
                            "money": r.get("money", 300), "items": r.get("items") or {}, "desc": r.get("era_note", ""),
                            "portrait": f"res://assets/portraits/hero_{sid[3:]}.png",
                            "prompt_who": SC_HERO.get(r["hero_name"], (r["hero_name"], None))[0],
                            "costume": SC_HERO.get(r["hero_name"], (None, None))[1] or {"cls_eosa": "eosa", "cls_merchant": "merchant", "cls_dosa": "dosa"}.get(r["class"], "scholar")},
               "main": {"id": "ev_main_" + sid[3:], "name": r["name"], "lore": r.get("lore", "창작"), "era_note": r.get("era_note", ""),
                        "chapters": chapters},
               "tutorial": [], "events": []}
        if GEM:
            GM.apply_scenario(doc, r, roles)
        sc_files[path] = doc
        rep["시나리오"].append(f"{sid} {r['name']} ({r['hero_name']}, {r['class']}, {len(chapters)}장)")
    events = []
    for r in by_type["event"]:
        e = {k: v for k, v in r.items() if k not in ("record_type", "region", "event_id")}
        e = {"id": r["event_id"], "type": "event", **e}
        if GEM:
            GM.apply_event(e, r, roles)
        events.append(e)
    rep["이벤트"] = [f"{e['id']} {e['name']} (등급 {e.get('tier')}, {len(e.get('stages', []))}단계)" for e in events]

    # ================================================================ 5) 쓰기
    ov["add"] = {k: v for k, v in ov["add"].items() if v}
    rep["동료(새)"] = [f"{c['id']} {c['name']} ({c['tier']}등급 {c['family']} {c['role']})" for c in new_cp.values()]
    rep["스킬(새)"] = [f"{s['id']} {s['name']}" for s in ov["add"].get("14_skills.json:skills", [])]
    rep["아이템·보스(새)"] = [f"{x['id']} {x['name']}" for k in ("02_equipment.json:items", "12_enemies.json:enemies") for x in ov["add"].get(k, [])]
    rep["퀘스트 유형"] = [f"{k} {v}" for k, v in qtype.most_common()]
    heroes = by_type["hero_scenario_6ch"]
    if check:
        for k, v in rep.items():
            print(f"[{k}] {len(v)}")
            for x in v[:40]:
                print("   ", x)
        return
    (SRC / "world_table.json").write_text(json.dumps(wt, ensure_ascii=False, indent=1), encoding="utf-8")
    (SRC / "node_geo.json").write_text(json.dumps(geo, ensure_ascii=False, indent=1), encoding="utf-8")
    if GEM:
        GM.chain_glossary(GEM)
        GM.write_glossary()
        rep["Gemini 반영"] = [f"{k} {v}" for k, v in GM.STAT.items()]
        rep["검토 수정 — 원문 못 찾음"] = GM.review_report()
    STORY_OUT.write_text(json.dumps(story, ensure_ascii=False, indent=1), encoding="utf-8")
    OVR_OUT.write_text(json.dumps(ov, ensure_ascii=False, indent=1), encoding="utf-8")
    for p in (SRC / "scenarios").glob("*.json"):   # 퀘스트팩이 만든 시나리오 중 팩에서 빠진 것 정리
        if p not in sc_files and p != EV_OUT and json.loads(p.read_text(encoding="utf-8")).get("_pack") == TAG:
            p.unlink()
    for p, doc in sc_files.items():
        p.write_text(json.dumps(doc, ensure_ascii=False, indent=1), encoding="utf-8")
    EV_OUT.write_text(json.dumps({"_pack": TAG, "route_autofix": True, "_about": "tools/import_quest_pack.py 생성 — 권역 설화·역사 이벤트(누구에게나 열림)",
                                  "events": events}, ensure_ascii=False, indent=1), encoding="utf-8")
    md = ["# 퀘스트팩 반영 보고", "", f"원본: `quest/ALL_QUESTS_SCENARIOS_MASTER.jsonl` ({len(recs)}건) → `tools/import_quest_pack.py`", "",
          "| 종류 | 건수 |", "|---|---|"] + [f"| {k} | {len(v)} |" for k, v in rep.items()] + [""]
    for k, v in rep.items():
        md += [f"## {k}", ""] + [f"- {x}" for x in v] + [""]
    md += ["## 영웅 6장 확장 설계(런타임 미지원 — 설계 메모)", ""]
    for h in heroes:
        md.append(f"- **{h['scenario_id']}** {h['hero_name']}({h['class']}) · 시작 {h['start_node']} · 엔딩 목표: {h['ending_goal']} · "
                  f"필수 전국 퀘스트 {', '.join(h['mandatory_national_quests'])} · 연결 시나리오 {h['matched_national_scenario']}")
    md += ["", "## 런타임 미지원 필드(데이터에만 보관)", "",
           "- `unlock_requirements`(엔딩 후 해금 조건), `hidden_boss`(숨은 보스 전투 연결) — RouteQueue 가 아직 읽지 않음",
           "- `summary`(설화 30선 요약) — 퀘스트 목록 툴팁으로 쓸 수 있음"]
    REPORT.write_text("\n".join(md) + "\n", encoding="utf-8")
    print(f"[quest_pack] 퀘스트 {len(story['quests'])} · 서사 {len(story['narratives'])} · 시나리오 {len(sc_files)} · 이벤트 {len(events)} · "
          f"새 노드 {len(new_nodes)} · 새 동료 {len(new_cp)} · 스킬 {len(ov['add'].get('14_skills.json:skills', []))} · 영입 동선 수정 {len(rows)}")


if __name__ == "__main__":
    main("--check" in sys.argv)
