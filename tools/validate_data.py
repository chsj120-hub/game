#!/usr/bin/env python3
"""마스터 데이터셋(시트 00~22 + regions) 무결성 검증기. 오류 시 exit 1.

검사: id 중복 · 교차 참조 · 17권역 인접 대칭·쌀 시세 · 노드 시설/좌표/연결성 · 유산→보상 형태 · 동선 큐 2~5노드
      (장비·탈것·동료·인스턴스·이벤트 단계·메인 챕터) · 비전서 분배 6/5/5/8 · 모작 70~80% · 포획구 4×5 · 보스 도주 0%
      · 스킬 상태이상 · 미니게임 구현/문항 · 세시 24절기 · 신분 임계 단조성
      · 24 대화·서사: 퀘스트 동선·보상 · 서사 키/동선 길이 · 화자(who) · 선택지 조건(req)/효과(effects) 키 · 전설 잠금 · 유산별 미니게임 변형
"""
import itertools
import json
import re
import sys
from collections import Counter, deque, defaultdict

from common import ROOT, load

errors, warnings = [], []
E = errors.append
W = warnings.append

OV = load("00_overview.json")
REG = load("regions.json")
S = {
    "regions": REG["regions"], "nodes": REG["nodes"],
    "heritage": load("01_heritage.json")["heritage"], "items": load("02_equipment.json")["items"],
    "specialties": load("03_specialties.json")["specialties"], "specialty_recipes": load("03_specialties.json")["specialty_recipes"],
    "trade_quests": load("03_specialties.json")["trade_quests"], "foods": load("04_food_staples.json")["foods"],
    "materials": load("05_materials.json")["materials"], "life_gear": load("06_life_gear.json")["life_gear"],
    "mounts": load("07_mounts.json")["mounts"], "capture": load("08_capture_tools.json")["tools"],
    "herbal": load("09_herbal_recipes.json")["recipes"], "herbs": load("10_herbs.json")["herbs"],
    "food_recipes": load("11_food_recipes.json")["recipes"], "enemies": load("12_enemies.json")["enemies"],
    "companions": load("13_companions.json")["companions"], "skills": load("14_skills.json")["skills"],
    "books": load("15_recipe_books.json")["books"], "mojak": load("16_mojak_gear.json")["mojak"],
    "instances": load("17_instances.json")["instances"], "classes": load("19_classes_knowledge.json")["classes"],
    "events": load("20_events.json")["events"], "mains": load("20_events.json")["main_scenarios"],
    "minigames": load("21_minigames.json")["minigames"],
}
ST = load("18_status_effects.json")
CK = load("19_classes_knowledge.json")
SIDE = load("22_side_systems.json")
MG_DOC = load("21_minigames.json")
BATTLE_MG = load("17_instances.json")["minigames"]
CAT_MAP = load("01_heritage.json")["category_reward_map"]
ARCHETYPES = {"palace", "gyujanggak", "podocheong", "merchant_hq", "observatory", "pavilion", "master_gongbang", "waegwan", "monument"}
UNLOCK_TYPES = {"always", "rumor", "rank", "knowledge", "flag", "event_done", "heritage"}
FACILITIES = {"gwana", "jumak", "gaekju", "market", "market5", "forge", "forge_basic", "bookstore", "yakbang", "hyeminseo", "yakryeongsi",
              "antique", "black_market", "hyanggyo", "restaurant", "gongbang", "carpenter", "yeokcham", "temple", "bath", "checkpoint", "drill",
              "bounty", "beacon", "scenic", "investigate", "hazard", "ferry"}
IMPLS = {"archery", "bagua", "ssireum", "rhythm", "quiz", "gauge", "sliding", "trace", "rubbing", "timing"}
KNOW = set(CK["knowledge"]["academic"] + CK["knowledge"]["life"])

by, sheet = {}, {}
for sn, rows in S.items():
    for r in rows:
        rid = r.get("id")
        if rid is None:
            E(f"[{sn}] id 없음")
            continue
        if rid in by:
            E(f"id 중복: {rid} ({sheet[rid]} / {sn})")
        by[rid], sheet[rid] = r, sn
for s in ST["battle"]:
    by.setdefault(s["id"], s)
    sheet.setdefault(s["id"], "status")


def ref(rid, where, allowed=None):
    if rid not in by:
        E(f"{where}: 참조 누락 '{rid}'")
        return False
    if allowed and sheet[rid] not in allowed:
        E(f"{where}: '{rid}' 는 {sheet[rid]} (기대 {sorted(allowed)})")
        return False
    return True


MATS = {"materials", "herbs", "foods", "specialties"}


LINES = OV.get("crafting", {}).get("lines", {})


def mats(lst, where):
    for m in lst:
        if "group" in m:
            if m["group"] not in LINES:
                E(f"{where}: 재료군 '{m['group']}' 없음 (00_overview.crafting.lines)")
        else:
            ref(m["id"], where, MATS)


# ================================================================ 권역·노드·그래프
adj = {r["id"]: r["adjacent"] for r in S["regions"]}
if len(adj) != 17:
    E(f"권역 수 {len(adj)} ≠ 17")
for a, nbs in adj.items():
    for b in nbs:
        if b not in adj:
            E(f"{a}: 인접 권역 누락 {b}")
        elif a not in adj[b]:
            E(f"인접 비대칭 {a}→{b}")
lo, hi = OV["trade"]["rice_price_range"]
for r in S["regions"]:
    if not lo <= r["rice_price"] <= hi:
        E(f"{r['id']} 쌀 시세 {r['rice_price']} 범위 밖")
    ref(r["hub"], f"{r['id']}.hub", {"nodes"})
ms = REG["map_size"]
for n in S["nodes"]:
    w = f"node {n['id']}"
    if n["region"] not in adj:
        E(f"{w}: 권역 {n['region']} 없음")
    for f in n["facilities"]:
        if f not in FACILITIES:
            E(f"{w}: 알 수 없는 시설 {f}")
    if not (0 < n["pos"][0] < ms[0] and 0 < n["pos"][1] < ms[1]):
        E(f"{w}: 좌표 범위 밖 {n['pos']}")
    if "heritage" in n:
        ref(n["heritage"], w, {"heritage"})
lm_by_id = {}
for n in S["nodes"]:
    for lm in n.get("landmarks", []):
        lmid = lm.get("id", "")
        wl = f"node {n['id']} landmark {lmid}"
        if not lmid or lmid in lm_by_id:
            E(f"{wl}: id 누락/중복")
            continue
        lm_by_id[lmid] = (n["id"], lm)
        if lm.get("archetype") not in ARCHETYPES:
            E(f"{wl}: 알 수 없는 아키타입 {lm.get('archetype')}")
        un = lm.get("unlock", {})
        if un.get("type", "always") not in UNLOCK_TYPES:
            E(f"{wl}: 알 수 없는 해금 타입 {un.get('type')}")
        for hid in lm.get("heritage_ids", []):
            if ref(hid, wl, {"heritage"}) and by[hid]["node"] != n["id"]:
                E(f"{wl}: 유산 {hid} 의 node({by[hid]['node']}) ≠ {n['id']}")
g = {n["id"]: set() for n in S["nodes"]}
for e in REG["edges"] + REG["border_links"] + REG["sea_routes"]:
    for k in ("a", "b"):
        if e[k] not in g:
            E(f"간선 노드 누락 {e[k]}")
    if e["a"] in g and e["b"] in g:
        g[e["a"]].add(e["b"])
        g[e["b"]].add(e["a"])
start = S["nodes"][0]["id"]
seen, q = {start}, deque([start])
while q:
    c = q.popleft()
    for x in g[c]:
        if x not in seen:
            seen.add(x)
            q.append(x)
if len(seen) != len(g):
    E(f"노드 그래프 비연결: {len(g) - len(seen)}개 고립")
for s in REG["sea_routes"]:
    for k in ("a", "b"):
        if "ferry" not in by[s[k]]["facilities"]:
            W(f"뱃길 {s[k]} 에 나루터(ferry) 시설 없음")


def region_of(x):
    r = by.get(x)
    return r.get("region") if r else None


SEA_ADJ = defaultdict(set)
for _s in REG["sea_routes"]:
    _ra, _rb = by[_s["a"]]["region"], by[_s["b"]]["region"]
    if _ra != _rb:
        SEA_ADJ[_ra].add(_rb)
        SEA_ADJ[_rb].add(_ra)


def connected(regs):
    """동선 큐 인접 판정: 육로 인접 + 뱃길로 이어진 권역."""
    regs = list(regs)
    sn, qq = {regs[0]}, deque([regs[0]])
    while qq:
        c = qq.popleft()
        for nb in set(adj.get(c, [])) | SEA_ADJ[c]:
            if nb in regs and nb not in sn:
                sn.add(nb)
                qq.append(nb)
    return len(sn) == len(regs)


routes_checked = 0


def route(rt, tier, where, rules_key="route_rules"):
    global routes_checked
    routes_checked += 1
    rule = OV[rules_key][str(tier)]
    n0, n1 = rule["nodes"]
    if not n0 <= len(rt) <= n1:
        E(f"{where}: 동선 {len(rt)}노드 (T{tier} 허용 {n0}~{n1})")
    regs = []
    for x in rt:
        r = region_of(x)
        if r is None:
            E(f"{where}: 알 수 없는 노드 {x}")
            return
        if r not in regs:
            regs.append(r)
    if rule["scope"] == "same_region" and len(regs) != 1:
        E(f"{where}: 동일 권역 규칙 위반 {regs}")
    elif rule["scope"] in ("adjacent", "nationwide"):
        r0, r1 = rule["regions"]
        if not r0 <= len(regs) <= r1:
            E(f"{where}: 권역 수 {len(regs)} (허용 {r0}~{r1}) {regs}")
        if rule["scope"] == "adjacent" and not connected(regs):
            E(f"{where}: 인접 권역 연계 아님 {regs}")


# ================================================================ 국가유산 448 반영: 한 노드 여러 유산 · 발견 조건
her_by_node = defaultdict(list)
for h in S["heritage"]:
    her_by_node[h["node"]].append(h["id"])
for n in S["nodes"]:
    ids = n.get("heritage_ids") or ([n["heritage"]] if "heritage" in n else [])
    if sorted(ids) != sorted(her_by_node.get(n["id"], [])):
        E(f"node {n['id']}: heritage/heritage_ids 와 01 유산 배치 불일치")
    dc = n.get("discover")
    if dc:
        if not n["hidden"]:
            E(f"node {n['id']}: 발견 조건(discover)은 은닉 노드만")
        if dc.get("skill") not in ("search", "gather", "camp", "hunt") or not 0 <= dc.get("sa", 0) <= 10:
            E(f"node {n['id']}: 발견 조건 {dc}")
for h in S["heritage"]:
    if h.get("source") == "heritage450" and h.get("faction") not in ("yu", "bul", "seon", ""):
        E(f"01 {h['id']}: 계열 {h.get('faction')}")

# ================================================================ 유산
exp = {"record": {"life_gear"}, "specialty_recipe": {"specialty_recipes"}, "accessory": {"items"}, "equipment": {"items"}, "book": {"items"}}
for h in S["heritage"]:
    w = f"01 {h['id']}"
    if ref(h["node"], w, {"nodes"}) and by[h["node"]]["region"] != h["region"]:
        E(f"{w}: 권역 불일치")
    rt = CAT_MAP.get(h["category"])
    if not rt:
        E(f"{w}: 카테고리 {h['category']}")
        continue
    if ref(h["reward"], w, exp[rt]):
        rw = by[h["reward"]]
        if rt == "record" and (rw.get("slot") != "record" or rw.get("icon") != "icon_scroll_jokja.png"):
            E(f"{w}: 답사록 규격 위반")
        if rt == "accessory" and rw.get("slot") != "accessory":
            E(f"{w}: 민속공예 → 장신구")
        if rt == "book" and (rw.get("slot") != "book" or "passive_skill" not in rw):
            E(f"{w}: 전적 → 서책(패시브)")
        if rt == "equipment" and rw.get("slot") not in ("weapon", "armor", "shoes", "accessory"):
            E(f"{w}: 금속공예 → 장착 장비")
    if "minigame" in h:
        ref(h["minigame"], w, {"minigames"})
    if not str(h.get("desc", "")).strip():
        E(f"{w}: 유산 설명(desc) 누락")

# ================================================================ 장비·제작
for it in S["items"]:
    w = f"02 {it['id']}"
    a = it.get("acquire", {})
    t = a.get("type")
    if t == "quest":
        route(a["route"], it["tier"], w)
    elif t == "story":   # 24 서사 퀘스트 보상(퀘스트팩 등) — 그 퀘스트가 있어야 함
        if a.get("quest") not in {q["id"] for q in load("24_story.json")["quests"]}:
            E(f"{w}: 보상 퀘스트 {a.get('quest')} 없음")
    elif it["tier"] >= 4 and t not in ("quest", "heritage", "forge"):
        E(f"{w}: 4~5등급은 전용 퀘스트/유산/고급 제작 획득")
    if t == "forge":
        ref(a["book"], w, {"books"})
        mats(a["materials"], w)
        if it["id"] not in by.get(a["book"], {}).get("unlocks", []):
            E(f"{w}: 비전서 {a['book']} unlocks 누락")
    if "craft" in it:
        cr = it["craft"]
        ref(cr["book"], w, {"books"})
        mats(cr["materials"], w)
        if it["id"] not in by.get(cr["book"], {}).get("unlocks", []):
            E(f"{w}: craft 비전서 {cr['book']} unlocks 누락")
    if t == "heritage":
        ref(a["heritage"], w, {"heritage"})
    for k in ("passive_skill",):
        if k in it:
            ref(it[k], w, {"skills"})
    for k in it.get("granted_skills", {}).values():
        if k not in by:
            W(f"{w}: 부여 스킬 {k} 미정의(추가 예정)")
    if "mojak_recipe" in it:
        ref(it["mojak_recipe"], w, {"mojak"})
    for c in it.get("class_restriction", []):
        ref(c, w, {"classes"})
    for k in it.get("req_knowledge", {}):
        if k not in KNOW:
            E(f"{w}: 지식 키 {k}")
for b in S["books"]:
    for u in b["unlocks"]:
        if not u.startswith("@"):
            ref(u, f"15 {b['id']}")
    if b["type"] == "martial":
        for d in b.get("obtain", {}).get("drop", []):
            ref(d["enemy"], f"15 {b['id']}", {"enemies"})
    elif "sold_at" not in b:
        E(f"15 {b['id']}: 판매처 없음")
    else:
        for r in b["sold_at"]["regions"]:
            if r != "*" and r not in adj:
                E(f"15 {b['id']}: 판매 권역 {r}")
        if b["sold_at"]["facility"] not in FACILITIES:
            E(f"15 {b['id']}: 판매 시설 {b['sold_at']['facility']}")
    if not b["unlocks"]:
        W(f"15 {b['id']}: 해금 레시피 없음(추가 예정)")
if dict(Counter(b["type"] for b in S["books"])) != {"food": 6, "medicine": 5, "tool": 5, "martial": 8}:
    E("15 비전서 분배 ≠ 6/5/5/8")
for rs, lab in ((S["herbal"], "09"), (S["food_recipes"], "11")):
    for r in rs:
        ref(r["book"], f"{lab} {r['id']}", {"books"})
        mats(r["ingredients"], f"{lab} {r['id']}")
        if r["id"] not in by.get(r["book"], {}).get("unlocks", []):
            E(f"{lab} {r['id']}: 비전서에서 해금되지 않음(철칙)")
        if not isinstance(r.get("price"), (int, float)) or r.get("price", 0) <= 0:
            E(f"{lab} {r['id']}: 가격(price) 누락/0 이하")
for m in S["materials"]:
    if "craft" in m:
        cr = m["craft"]
        ref(cr["book"], f"05 {m['id']}", {"books"})
        mats(cr["materials"], f"05 {m['id']}")
        if m["id"] not in by.get(cr["book"], {}).get("unlocks", []):
            E(f"05 {m['id']}: 비전서 {cr['book']} unlocks 누락")
fc = Counter(r["class"] for r in S["food_recipes"])
if fc["seomin"] < 9 or fc["sura"] < 9 or set(fc) != {"seomin", "sura"}:
    E(f"11 서민·수라 각 9종 이상 필요 ({dict(fc)})")
if any(r["tier"] < 2 for r in S["food_recipes"]):
    E("11 요리는 2등급 이상(1등급 요리 폐지)")
# 재료군·대체 사슬: 참조 · 등급 오름차순
for ln, v in LINES.items():
    ts = []
    for x in v["items"]:
        if ref(x, f"00 crafting.lines.{ln}", MATS):
            ts.append(by[x].get("tier", 1))
    if ts != sorted(ts):
        E(f"00 crafting.lines.{ln}: 등급이 오름차순이 아님 {ts}")
for x in OV.get("crafting", {}).get("no_substitute", []):
    ref(x, "00 crafting.no_substitute", MATS)
# 무역품 등급 사슬: 등급 = 기본 + grade, 가격 공식, 도감 명칭
for sp in S["specialties"]:
    gr = sp.get("grade", 0)
    if sp["kind"] != "crafted" and sp["base_price"] != 20 * 3 ** (sp["tier"] - 1):
        E(f"03 {sp['id']}: 가격 {sp['base_price']} ≠ 공식")
    if gr > 0:
        if not sp.get("real_name") or not sp.get("desc"):
            E(f"03 {sp['id']}: 등급품은 도감용 real_name·desc 필요")
        base = [b for b in S["specialties"] if b.get("line") == sp.get("line") and b.get("grade", 0) == 0]
        if len(base) != 1 or base[0]["tier"] + gr != sp["tier"]:
            E(f"03 {sp['id']}: 사슬 기본품/등급 불일치")
for f in S["foods"]:
    if "unpack" in f:
        ref(f["unpack"]["to"], f"04 {f['id']}.unpack", {"foods"})
    if "unit_of" in f:
        ref(f["unit_of"], f"04 {f['id']}.unit_of", {"foods"})
for sr in S["specialty_recipes"]:
    ref(sr["produces"], f"03 {sr['id']}", {"specialties"})
    mats(sr["materials"], f"03 {sr['id']}")
for sp in S["specialties"]:
    ref(sp["node"], f"03 {sp['id']}", {"nodes"})
for tq in S["trade_quests"]:
    if tq.get("reward_item"):
        ref(tq["reward_item"], f"03 {tq['id']}.reward_item")
    if tq.get("consign") and not tq.get("margin", 1) < 1:
        E(f"03 {tq['id']}: 위탁(consign) 운임 margin 은 1 미만")
    ref(tq["item"], f"03 {tq['id']}", {"specialties"})
    ref(tq["from"], f"03 {tq['id']}", {"nodes"})
    ref(tq["to"], f"03 {tq['id']}", {"nodes"})
for g_ in S["life_gear"]:
    if "craft" in g_:
        ref(g_["craft"]["book"], f"06 {g_['id']}", {"books"})
        mats(g_["craft"]["materials"], f"06 {g_['id']}")
    if "skill" in g_:
        ref(g_["skill"], f"06 {g_['id']}", {"skills"})
for m in S["mounts"]:
    a = m["acquire"]
    if a["type"] == "quest":
        route(a["route"], m["tier"], f"07 {m['id']}")
    if (m["tier"] <= 3) != (a["type"] == "shop"):
        E(f"07 {m['id']}: 1~3 가게 판매 / 4~5 퀘스트 규칙 위반")
    if a["type"] == "shop" and a.get("facility") != ("ferry" if m["terrain"] == "water" else "yeokcham"):
        E(f"07 {m['id']}: 말은 역참(yeokcham), 배는 나루터(ferry)에서 팔아야 함")
    ref(m["skill"], f"07 {m['id']}", {"skills"})

# ================================================================ 모작·포획구
if len(S["mojak"]) != 24 or len({(m["family"], m["slot"], m["tier"]) for m in S["mojak"]}) != 24:
    E("16 모작 유·불·선×4부위×4·5등급 = 24 불일치")
for m in S["mojak"]:
    w = f"16 {m['id']}"
    mats(m["materials"], w)
    if not m.get("craft_anywhere") and m.get("facility") != "forge":
        E(f"{w}: craft_anywhere 또는 facility=forge 필요")
    if ref(m["original"], w, {"items"}):
        o = by[m["original"]]["stats"]
        for k, v in m["stats"].items():
            if o.get(k):
                r = v / o[k]
                if not 0.66 <= r <= 0.84:  # 정수 반올림 허용
                    E(f"{w}: {k} 비율 {r:.2f}")
if len({(c["family"], c["tier"]) for c in S["capture"]}) != 20:
    E("08 포획구 4계통×5등급 불일치")

# ================================================================ 적·스킬·동료·클래스
statuses = {s["id"] for s in ST["battle"]}
for sk in S["skills"]:
    st = sk.get("effects", {}).get("status")
    if st and st["id"] not in statuses:
        E(f"14 {sk['id']}: 상태이상 {st['id']} 미정의")
    for k in sk.get("effects", {}).get("passive", {}).get("knowledge", {}):
        if k not in KNOW:
            E(f"14 {sk['id']}: 지식 키 {k}")
fl0, fl1 = OV["battle"]["flee_normal"]
for e in S["enemies"]:
    w = f"12 {e['id']}"
    for s in e["skills"]:
        ref(s, w, {"skills"})
    for s in e.get("pattern", []):  # 보스 기술 순환: 기술 id 또는 basic
        if s != "basic":
            ref(s, w + " pattern", {"skills"})
    for s in e.get("skills", []):  # 방어막·기 모으기 기술의 참조
        eff_ = by.get(s, {}).get("effects", {}) if isinstance(by.get(s), dict) else {}
        if "charge" in eff_:
            ref(eff_["charge"]["skill"], w + " charge", {"skills"})
    for d in e.get("drops", []):
        ref(d["id"], w)
    if e.get("boss_tier"):
        if e["flee_rate"] != 0 or e["capturable"]:
            E(f"{w}: 보스 도주 0%·포획 불가")
    elif not fl0 <= e["flee_rate"] <= fl1:
        E(f"{w}: 도주율 {e['flee_rate']}")
    # 특수 행동(SpecialSystem): 모든 적에게 방법이 하나는 있고, 방법마다 비용·전승 한 줄이 있다
    if not e.get("gimmicks"):
        E(f"{w}: 특수 행동 방법이 없음")
    gkeys = [g_["type"] + ":" + g_.get("item", "") for g_ in e.get("gimmicks", [])]
    if len(gkeys) != len(set(gkeys)):
        E(f"{w}: 특수 행동 중복 {gkeys}")
    for g_ in e.get("gimmicks", []):
        gt = g_["type"]
        if gt not in ("persuade", "bribe", "lure", "ward", "purify", "riddle", "debate"):
            E(f"{w}: 특수 행동 종류 {gt}")
        if not g_.get("note"):
            E(f"{w}: {gt} 전승 한 줄(note) 없음")
        if gt in ("lure", "ward"):
            if int(g_.get("qty", 0)) < 1 or not g_.get("clue"):
                E(f"{w}: {gt} qty·clue 필요")
            ref(g_.get("item", ""), w)
        if gt == "bribe" and int(g_.get("money", 0)) <= 0:
            E(f"{w}: 뇌물 액수 없음")
        if gt == "persuade" and not 1 <= int(g_.get("min_rank", 0)) <= 5:
            E(f"{w}: 설득 신분 {g_.get('min_rank')}")
        if gt in ("purify", "riddle", "debate") and not g_.get("minigame"):
            E(f"{w}: {gt} 미니게임 없음")
        if "boss" in g_ and not (e.get("boss_tier") and set(g_["boss"]) <= {"atk_pct", "def_pct"} and all(-0.5 <= v < 0 for v in g_["boss"].values())):
            E(f"{w}: 보스 약화 값 {g_['boss']}")
        if "requires_item" in g_:
            ref(g_["requires_item"], w)
        mg = g_.get("minigame")
        if mg and mg != "rhythm":
            ref(mg, w, {"minigames"})
    for r in e.get("spawn_conditions", {}).get("regions", []):
        if r != "*" and r not in adj:
            E(f"{w}: 출현 권역 {r}")
    for n in e.get("spawn_conditions", {}).get("nodes", []):
        ref(n, w, {"nodes"})
    if e.get("capturable") and "capture_profile" not in e:
        E(f"{w}: 포획 가능 적은 capture_profile 필요")
# 협동 기술: 꼬리표가 모두 실제로 있고, 영령·신령 1명 규칙과 exclusive_with 안에서 짤 수 있어야 한다
_JOBS = {c.get("job", {}).get("id") for c in S["companions"]}
_STORY = {t for c in S["companions"] for t in c.get("story_tags", [])}


def _tag_ok(c, tag):
    k, v = tag.split(":", 1)
    return {"job": c.get("job", {}).get("id") == v, "story": v in c.get("story_tags", []), "family": c.get("family") == v}.get(k, False)


def _party_ok(cs):
    ids = [c["id"] for c in cs]
    return (len(set(ids)) == len(ids) and sum(c.get("companion_kind", "mortal") != "mortal" for c in cs) <= 1
            and not any(x in ids for c in cs for x in c.get("exclusive_with") or []))


for sk in [s for s in S["skills"] if s.get("owner") == "joint"]:
    w = f"14 {sk['id']}"
    j = sk.get("joint", {})
    need = j.get("need", [])
    if not sk["id"].startswith("sk_jt_") or not 2 <= len(need) <= 3 or not j.get("line") or not j.get("cond"):
        E(f"{w}: 협동 기술은 sk_jt_ 이름, 꼬리표 2~3개, line·cond 가 있어야 한다")
    if j.get("ai") not in ("open", "heal", "guard", "break"):
        E(f"{w}: 자동 전투 쓰임 {j.get('ai')}")
    for tag in need:
        k, v = tag.split(":", 1)
        if v not in {"job": _JOBS, "story": _STORY, "family": {"yu", "bul", "seon"}}.get(k, set()):
            E(f"{w}: 없는 꼬리표 {tag}")
    seats = [[c for c in S["companions"] if _tag_ok(c, tag)] for tag in need]
    if not any(_party_ok(cs) for cs in itertools.product(*seats)):
        E(f"{w}: 이 조건으로 짤 수 있는 일행이 없다")
    if "trio" in sk and not any(_party_ok(cs) for x in seats for cs in itertools.product(*seats, x)):
        E(f"{w}: 셋이 맞는 일행을 짤 수 없는데 trio 가 있다")
for c in S["companions"]:
    w = f"13 {c['id']}"
    for s in c["skills"]:
        ref(s, w, {"skills"})
    for k in list(c.get("knowledge", {})) + list(c.get("knowledge_add", {})):
        if k not in KNOW:
            E(f"{w}: 지식 키 {k}")
    route(c["recruit"]["route"], c["tier"], w)
    # 동료 승급: 시작 1~3등급, 승급 퀘스트는 시작+1 … max_tier 연속, 트리거 = 신분·동행·지식·시작 장소
    cp_cfg = OV.get("companion_promotion", {})
    if cp_cfg:
        if c["tier"] not in cp_cfg["start_tiers"]:
            E(f"{w}: 시작 등급 {c['tier']} (허용 {cp_cfg['start_tiers']})")
        want = list(range(c["tier"] + 1, c.get("max_tier", cp_cfg["max_tier"]) + 1))
        got = [q["tier"] for q in c.get("promotion", [])]
        if got != want:
            E(f"{w}: 승급 퀘스트 등급 {got} ≠ {want}")
        if sum(c["knowledge_add"].values()) != c["tier"]:
            E(f"{w}: 시작 지식 합 {sum(c['knowledge_add'].values())} ≠ 시작 등급 {c['tier']}")
        for q in c.get("promotion", []):
            wq = f"{w} {q['id']}"
            route(q["route"], q["tier"], wq)
            ref(q["trigger_node"], wq, {"nodes"})
            if q["route"][0] != q["trigger_node"]:
                E(f"{wq}: 동선 시작 ≠ 트리거 장소")
            if q["min_rank"] != q["tier"]:
                E(f"{wq}: min_rank {q['min_rank']} ≠ 등급 {q['tier']}")
            for k in q["requires"].get("knowledge", {}):
                if k not in KNOW:
                    E(f"{wq}: 지식 키 {k}")
    if c.get("awakened_skill"):
        ref(c["awakened_skill"], w, {"skills"})
    bq = c.get("bond_quest")
    if bq:
        route(bq["route"], bq["tier"], f"{w} {bq['id']}", bq.get("rules", "route_rules"))
for c in S["classes"]:
    w = f"19 {c['id']}"
    for s in c["skills"]:
        ref(s, w, {"skills"})
    for i in c["start"]["items"]:
        ref(i, w)
    ref(c["scenario"], w, {"mains"})
for inst in S["instances"]:
    w = f"17 {inst['id']}"
    route(inst["route"], inst["tier"], w)
    if inst["minigame"] not in BATTLE_MG:
        E(f"{w}: 전투 미니게임 {inst['minigame']}")
    if not 3 <= len(inst["waves"]) <= 5:
        E(f"{w}: 웨이브 수 {len(inst['waves'])}")
    for wv in inst["waves"]:
        for eid in wv:
            ref(eid, w, {"enemies"})
    if "boss" in inst and inst["boss"] not in inst["waves"][-1]:
        E(f"{w}: 보스는 마지막 웨이브")
    for d in inst["rewards"].get("items", []):
        ref(d["id"], w)

# ================================================================ 상태·미니게임·이벤트·보조
recipe_ids = {r["id"] for r in S["herbal"]}
for f in ST["field"]:
    for c in f["cure_by"]:
        if c not in recipe_ids and c not in ("spring", "inn_rest_2", "hyeminseo"):
            E(f"18 {f['id']}: 치료 수단 {c}")
for m in S["minigames"]:
    w = f"21 {m['id']}"
    if m["impl"] not in IMPLS:
        E(f"{w}: impl {m['impl']}")
    if m.get("knowledge") and m["knowledge"] not in KNOW:
        E(f"{w}: 지식 {m['knowledge']}")
    if m["impl"] == "quiz":
        bank = m["params"].get("bank", [])
        if len(bank) < m["params"].get("need", 1):
            E(f"{w}: 문항 수 부족")
        for qq in bank:
            if not 0 <= qq["answer"] < len(qq["options"]):
                E(f"{w}: 정답 인덱스 오류 '{qq['q'][:20]}'")
    if m["impl"] == "trace" and len(m["params"].get("points", [])) < 3:
        E(f"{w}: 획순 점 부족")
for t, mg in MG_DOC["node_type_default"].items():
    ref(mg, f"21 node_type_default.{t}", {"minigames"})


def check_stages(stages, tier, w, free=False):
    _ids = [s["node"] for s in stages]
    if not free:   # route_free = 퀘스트팩 장/이벤트 중 자동 보정으로도 규칙에 못 맞춘 것(런타임 미검사, docs/시나리오_동선보정.txt 에 경고)
        route([x for i, x in enumerate(_ids) if i == 0 or _ids[i - 1] != x], tier, w)   # 같은 노드에서 잇달아 하는 행동 = 노드 1곳
    for s in stages:
        ref(s["node"], w, {"nodes"})
        if s["action"] == "minigame":
            ref(s["minigame"], w, {"minigames"})
        if s["action"] == "deliver":
            ref(s["item"], w)
        if s["action"] == "battle":
            _sc = s.get("enemy_scale", 1.0)
            if _sc != 1.0 and not (tier <= 2 and 0.4 <= _sc < 1.0 or tier == 3 and 1.0 < _sc <= 1.5 or tier >= 4 and 1.0 < _sc <= 3.0):
                E(f"{w}: enemy_scale {_sc} (1·2등급은 0.4~1, 3등급은 1~1.5, 4·5등급은 1~3)")
            for wv in s["waves"] + [v for alt in s.get("waves_if", []) for v in alt["waves"]]:
                for eid in wv:
                    ref(eid, w, {"enemies"})
        if s["action"] == "instance":
            ref(s["instance"], w, {"instances"})


class_ids_ev = {c["id"] for c in S["classes"]}
for ev in S["events"]:
    w = f"20 {ev['id']}"
    check_stages(ev["stages"], ev["tier"], w, ev.get("route_free", False))
    tr = ev.get("trigger", {})
    if "region" in tr and tr["region"] not in adj:
        E(f"{w}: 트리거 권역")
    if "node" in tr:
        ref(tr["node"], w, {"nodes"})
    for tk in ("landmark_unlocked", "landmark_visited"):
        if tk in tr and tr[tk] not in lm_by_id:
            E(f"{w}: 트리거 명소 {tr[tk]} 없음")
    if "has_archetype" in tr and tr["has_archetype"] not in ARCHETYPES:
        E(f"{w}: 트리거 아키타입 {tr['has_archetype']}")
    if "class" in tr and tr["class"] not in class_ids_ev:
        E(f"{w}: 트리거 직업 {tr['class']} 없음")
    b = ev.get("blockade")
    if b:
        ref(b["node"], w, {"nodes"})
        ref(b["detour"]["a"], w, {"nodes"})
        ref(b["detour"]["b"], w, {"nodes"})
    if ev.get("deadline_days", 0) <= 0:
        W(f"{w}: 기한 없음(Fail-safe 미적용)")
for mn in S["mains"]:
    ref(mn["class"], f"20 {mn['id']}", {"classes"})
    for ch in mn["chapters"]:
        check_stages(ch["stages"], ch["tier"], f"20 {mn['id']} ch{ch['chapter']}", ch.get("route_free", False))
# ================================================================ 23 튜토리얼·시나리오·도움말
TUT = load("23_tutorial.json")
tut_ids = {st["tutorial"] for st in TUT["steps"]}
main_ids = {m["id"] for m in S["mains"]}
for m in S["mains"]:  # 오프닝 프롤로그: 제목 카드 정보와 삽화·글이 있는 카드 3장
    pro = m.get("opening_prologue")
    if pro is None:
        continue
    for k in ("era", "place", "name"):
        if not str(pro.get(k, "")).strip():
            E(f"20 {m['id']}.opening_prologue.{k} 비어 있음")
    if len(pro.get("cards", [])) < 1:
        E(f"20 {m['id']}.opening_prologue 카드 없음")
    for c in pro.get("cards", []):
        if not str(c.get("illust", "")).startswith("ill_") or not str(c.get("text", "")).strip():
            E(f"20 {m['id']}.opening_prologue 카드에 illust(ill_*)·text 필요")
COUNTERS = {"open_facilities", "open_map", "buy", "sell", "craft", "unpack", "heritage", "battle_win", "trade_accept", "trade_done",
            "save", "event_stage", "gather", "camp", "donate", "commission_accept", "commission", "rival_done"}
for sc in TUT["scenarios"]:
    w = f"23 {sc['id']}"
    ref(sc["class"], w, {"classes"})
    ref(sc["start_node"], w, {"nodes"})
    for it in sc.get("items", {}):
        ref(it, w)
    if sc.get("main") and sc["main"] not in main_ids:
        E(f"{w}: 메인 시나리오 {sc['main']} 없음")
    if sc.get("tutorial") and sc["tutorial"] not in tut_ids:
        E(f"{w}: 튜토리얼 {sc['tutorial']} 단계 없음")
for mn in S["mains"]:
    if mn.get("scenario") and mn["scenario"] not in {sc["id"] for sc in TUT["scenarios"]}:
        E(f"20 {mn['id']}: 시나리오 {mn['scenario']} 없음")
for tp in TUT["tips"]:
    if tp["tutorial"] not in tut_ids or not tp.get("at") or not tp.get("text", "").strip():
        E(f"23 {tp['id']}: 귀띔에 tutorial·at·text 필요")
    if "node" in tp:
        ref(tp["node"], f"23 {tp['id']}", {"nodes"})
for st in TUT["steps"] + [{**tp, "cond": tp["until"]} for tp in TUT["tips"]]:
    w, c = f"23 {st['id']}", st["cond"]
    t = c["type"]
    if t == "counter" and c["key"] not in COUNTERS:
        E(f"{w}: 카운터 키 {c['key']}")
    elif t == "at_node":
        ref(c["node"], w, {"nodes"})
    elif t == "has_item":
        ref(c["item"], w)
    elif t == "heritage":
        ref(c["id"], w, {"heritage"})
    elif t == "event_progress" and c["event"] not in main_ids | {e["id"] for e in S["events"]}:
        E(f"{w}: 이벤트 {c['event']} 없음")
    elif t not in ("ack", "counter", "visited", "at_node", "has_item", "event_progress", "equipped", "has_companion", "heritage"):
        E(f"{w}: 조건 종류 {t}")
if len({h["id"] for h in TUT["help"]}) != len(TUT["help"]):
    E("23 도움말 id 중복")

terms = [s["term"] for s in SIDE["seasonal"]]
if len(terms) != 24 or len(set(terms)) != 24:
    E("22 세시풍속 24절기 불일치")
for sc in SIDE["hwacheop"]["scenes"]:
    f = sc["trigger"].get("facility")
    if f and f not in FACILITIES:
        E(f"22 화첩 {sc['id']}: 시설 {f}")
mats(SIDE["takbon"]["materials"], "22 takbon")
ref(SIDE["takbon"]["complete_bonus"]["item"], "22 takbon")
sheets_all = sorted({n for r in S["regions"] for n in r["daedong_sheets"]})
if sheets_all != list(range(1, 23)):
    E(f"대동여지도 22첩 배분 누락: {sorted(set(range(1, 23)) - set(sheets_all))}")

# ================================================================ 도(道) 명성 · 동료 무게 · 명성 예산
covered = [r for p in OV["provinces"] for r in p["regions"]]
if sorted(covered) != sorted(adj):
    E(f"provinces 가 17권역을 정확히 한 번씩 덮지 않음: {sorted(set(adj) - set(covered))}")
for pv in OV["provinces"]:
    ref(pv["capital"], f"province {pv['id']}.capital", {"nodes"})
    if by.get(pv["capital"], {}).get("type") != "city" or by[pv["capital"]]["region"] not in pv["regions"]:
        E(f"province {pv['id']}: 감영은 해당 도의 대도시여야 함")
    req = pv.get("standing_req", [])
    if len(req) != OV["town_dev"]["max"] or req != sorted(req):
        E(f"province {pv['id']}: standing_req 5단계 단조 증가 필요 — economy_sim.py --write 실행")
    elif req[-1] > pv.get("standing_max", 0):
        E(f"province {pv['id']}: 5단계 요건이 도 최대 명성 초과")
for c in S["companions"]:
    if c.get("carry_bonus", -1) < 0:
        E(f"13 {c['id']}: carry_bonus 필요")
for e in S["enemies"]:
    b = e.get("capture_profile", {}).get("companion_bonuses", {})
    if b and ("flat_hp" in b or "flat_def" in b):
        E(f"12 {e['id']}: 동료 스탯 합산 필드 금지(지식·무게만)")
    if e.get("capturable") and "carry" not in b:
        E(f"12 {e['id']}: companion_bonuses.carry 필요")
rb = OV["rank"].get("reputation_budget", {})
if not rb or not (rb["min"] <= rb["reference"] <= rb["max"]):
    E("rank.reputation_budget 없음/순서 오류 — economy_sim.py --write 실행")
elif not 0.1 <= rb["r5_share_of_max"] <= 0.5:
    W(f"Rank 5 임계가 최대 명성의 {rb['r5_share_of_max']*100:.0f}% — 설계 범위 확인")
if not 0 < OV["economy"]["heritage_discovery_share"] < 1:
    E("heritage_discovery_share 는 0~1")

# ================================================================ 신분
th = [r["threshold"] for r in OV["rank"]["table"]]
if th != sorted(th) or th[0] != 0 or len(set(th)) != len(th):
    E(f"신분 임계 단조 증가 아님 {th}")
if OV["rank"]["formula"].get("a", 0) <= 0:
    E("rank.formula 미적합 — tools/economy_sim.py --write 실행 필요")

# ================================================================ 24 대화·서사 (tools/gen_story.py + data_src/story/edits)
STORY = load("24_story.json")
TOWNSFOLK = load("25_townsfolk.json")
ECON = load("26_world_economy.json")
ROAD = load("27_road_events.json")
AUDIO_DOC = load("28_audio.json")
_item_ids = {r["id"] for f, k in (("03_specialties.json", "specialties"), ("04_food_staples.json", "foods"), ("05_materials.json", "materials"), ("10_herbs.json", "herbs"))
             for r in load(f).get(k, [])}
_node_ids = {n["id"] for n in load("regions.json").get("nodes", [])}
_job_seen = set()
for j in load("29_outpost_jobs.json").get("jobs", []):
    if j.get("id") in _job_seen or j.get("node") in _job_seen:
        E(f"29 {j.get('id')}: id 또는 node 중복")
    _job_seen |= {j.get("id"), j.get("node")}
    if j.get("node") not in _node_ids:
        E(f"29 {j.get('id')}: 없는 지점 {j.get('node')}")
    for x in j.get("reward_items", []):
        if x not in _item_ids:
            E(f"29 {j.get('id')}: 없는 아이템 {x}")
    if not (j.get("reward_items") or j.get("money_per_tier") or j.get("xp")) or not j.get("name") or not j.get("desc"):
        E(f"29 {j.get('id')}: name/desc/보상 누락")
_sits = load("29_outpost_jobs.json").get("situations", [])
for s in _sits:
    if not s.get("name") or not s.get("line") or not 1.0 <= s.get("mult", 1.0) <= 1.5:
        E(f"29 situations {s.get('id')}: name/line 누락 또는 배율 범위(1.0~1.5) 밖")
for sea in range(4):  # 어느 철·어느 종류의 의뢰든 사정이 셋 이상
    for kind in ("items", "money", "xp"):
        if sum(1 for s in _sits if sea in s.get("seasons", [sea]) and kind in s.get("kinds", [kind])) < 3:
            E(f"29 situations: 계절 {sea}·{kind} 의뢰에 쓸 사정이 셋보다 적음")
for k, t in load("22_side_systems.json").get("board_commissions", {}).get("types", {}).items():
    if sum(1 for x in t.get("lines", []) if x.get("t") and not x.get("seasons")) < 3:
        E(f"22 board_commissions {k}: 늘 쓰는 첫 문장(lines)이 셋보다 적음")
REQ_KEYS = {"rank", "money", "items", "knowledge", "party", "class", "flag", "visited",
            "landmark_unlocked", "landmark_visited", "not_landmark_visited", "archetype_here", "has_archetype",
            "value", "job", "bond"}   # value=가치관 횟수, job=직능, bond=동료 친밀도
FX_KEYS = {"knowledge_xp", "money", "money_share", "money_keep", "money_mult", "give", "take", "flag", "reputation", "recruit", "rumor", "unlock_landmark",
           "value", "note", "bond", "homestead", "tire", "hours"}   # value=가치관 누적, note=알림 한 줄, bond=동료 친밀도(DialogueSystem.apply_effects)
NPC_ROLES = {"official", "monk", "elder", "soldier", "merchant", "shaman", "scholar", "fisher", "innkeeper", "traveler", "sejong_spirit"}
NPC_ROLES |= {r["id"] for r in TOWNSFOLK.get("roles", []) if "id" in r}
NPC_ROLES |= {p.stem[4:] for p in (ROOT / "assets" / "portraits").glob("npc_*.png")}
for m in STORY.get("minigames", []):
    if m["id"] in by:
        E(f"24 minigames: id 중복 {m['id']}")
    by[m["id"]], sheet[m["id"]] = m, "minigames"
    if m.get("impl") not in IMPLS:
        E(f"24 {m['id']}: impl {m.get('impl')}")
qids = set()
for it in S["items"]:
    if it.get("acquire", {}).get("type") == "quest":
        qids.add("q_" + it["id"])
for m in S["mounts"]:
    if m.get("acquire", {}).get("type") == "quest":
        qids.add("q_" + m["id"])
for c in S["companions"]:
    if c.get("recruit", {}).get("route"):
        qids.add("q_" + c["id"])
    for pq in c.get("promotion", []):
        qids.add(pq["id"])
    if c.get("bond_quest"):
        qids.add(c["bond_quest"]["id"])
for inst in S["instances"]:
    qids.add("q_" + inst["id"])
QROUTE = {}
for it in S["items"] + S["mounts"]:
    a = it.get("acquire", {})
    if a.get("type") == "quest":
        QROUTE["q_" + it["id"]] = a["route"]
for c in S["companions"]:
    if c.get("recruit", {}).get("route"):
        QROUTE["q_" + c["id"]] = c["recruit"]["route"]
    for pq in c.get("promotion", []):
        QROUTE[pq["id"]] = pq["route"]
    if c.get("bond_quest"):
        QROUTE[c["bond_quest"]["id"]] = c["bond_quest"]["route"]
for q in STORY.get("quests", []):
    w = f"24 퀘스트 {q['id']}"
    if q["id"] in qids or q["id"] in by:
        E(f"{w}: id 중복")
    qids.add(q["id"])
    QROUTE[q["id"]] = q["route"]
    if q.get("type") not in OV["economy"]["quest_type_mult"]:
        E(f"{w}: quest_type_mult 에 {q.get('type')} 없음")
    route(q["route"], q["tier"], w, q.get("rules", "route_rules"))
    if len(set(q["route"])) != len(q["route"]):
        E(f"{w}: 동선 중복 노드")
    rw = q.get("reward", {})
    if "item" in rw:
        ref(rw["item"], w, {"specialty_recipes", "specialties", "items", "books", "foods", "materials", "herbs", "food_recipes", "herbal_recipes"})
    if "fallback_item" in rw:
        ref(rw["fallback_item"], w, {"specialty_recipes", "specialties", "items", "books", "foods", "materials", "herbs"})
    if "learn_skill" in rw:
        ref(rw["learn_skill"], w, {"skills"})
    if "heritage_unlock" in rw:
        ref(rw["heritage_unlock"], w, {"heritage"})
        if q["route"][-1] != rw["heritage_unlock"]:
            E(f"{w}: 전설 동선의 마지막은 그 유산이어야 함")
    av = q.get("avail", {})
    if "region" in av and av["region"] not in adj:
        E(f"{w}: avail.region {av['region']}")
    for k in ("heritage_resolved", "heritage_unvisited"):
        if k in av:
            ref(av[k], w, {"heritage"})
    if "scenario" in av and av["scenario"] not in {s["id"] for s in TUT.get("scenarios", [])}:
        E(f"{w}: avail.scenario {av['scenario']} 없음")
    for k in set(av) - {"region", "not_has", "heritage_resolved", "heritage_unvisited", "scenario", "ending_done", "rumor_required", "min_knowledge", "prereq_quest"}:
        E(f"{w}: avail 키 {k} — RouteQueue.story_available 이 모름")
    for k in av.get("min_knowledge", {}):
        if k not in KNOW:
            E(f"{w}: avail.min_knowledge 지식 키 {k}")
    ur = q.get("unlock_requirements", {})
    if isinstance(ur, dict):
        for tk in ("landmark_unlocked", "landmark_visited"):
            if tk in ur and ur[tk] not in lm_by_id:
                E(f"{w}: unlock_requirements 명소 {ur[tk]} 없음")
q_by_id_chk = {q["id"]: q for q in STORY.get("quests", []) if "id" in q}
for q in STORY.get("quests", []):
    qid = q.get("id", "")
    w = f"24 퀘스트 {qid}"
    pq = q.get("avail", {}).get("prereq_quest")
    if pq:
        if pq not in q_by_id_chk:
            E(f"{w}: avail.prereq_quest '{pq}' 없음")
        elif int(q_by_id_chk[pq].get("min_rank", 1)) > int(q.get("min_rank", 1)):
            E(f"{w}: 선행 '{pq}'(rank {q_by_id_chk[pq].get('min_rank')}) > 후속(rank {q.get('min_rank')})")
        seen_c, cur_c = {qid}, pq
        while cur_c in q_by_id_chk:
            if cur_c in seen_c:
                E(f"{w}: prereq_quest 순환 참조 감지 ({cur_c})")
                break
            seen_c.add(cur_c)
            cur_c = q_by_id_chk[cur_c].get("avail", {}).get("prereq_quest")
for hid, qid in STORY.get("lore_gate", {}).items():
    ref(hid, f"24 lore_gate {hid}", {"heritage"})
    if qid not in qids and qid not in {e_["id"] for e_ in S["events"]}:  # 전설 퀘스트 또는 탐험 이벤트(20)가 유산 잠금을 푼다
        E(f"24 lore_gate {hid}: 퀘스트·이벤트 {qid} 없음")
for hid, alt in STORY.get("lore_gate_alt", {}).items():
    wa = f"24 lore_gate_alt {hid}"
    ref(hid, wa, {"heritage"})
    if hid not in STORY.get("lore_gate", {}):
        E(f"{wa}: lore_gate 에 없는 유산")
    tp = alt.get("type") if isinstance(alt, dict) else None
    if tp == "knowledge":
        if alt.get("key") not in KNOW or not 1 <= int(alt.get("level", 0)) <= 10:
            E(f"{wa}: 지식 조건 오류 {alt}")
    elif tp == "landmark":
        if alt.get("id") not in lm_by_id:
            E(f"{wa}: 명소 {alt.get('id')} 없음")
    elif tp == "heritage":
        if ref(alt.get("id", ""), wa, {"heritage"}) and alt.get("id") == hid:
            E(f"{wa}: 자기 자신 참조")
    else:
        E(f"{wa}: 알 수 없는 대체 해금 타입 {tp}")
comp_ids = {c["id"] for c in S["companions"]}
class_ids = {c["id"] for c in S["classes"]}
n_scene = n_choice = 0


def check_fx(fx, wc):
    for k in set(fx) - FX_KEYS:
        E(f"{wc}: 알 수 없는 효과 키 {k}")
    if "money_share" in fx and not (0 < fx["money_share"] <= 1 and fx.get("money_keep", 0) > 0):
        E(f"{wc}: money_share 는 0~1, 여비로 남길 money_keep 도 함께 적는다")
    for k in fx.get("knowledge_xp", {}):
        if k not in KNOW:
            E(f"{wc}: 지식 키 {k}")
    for d_ in (fx.get("give", {}), fx.get("take", {})):
        for iid in d_:
            ref(iid, wc)
    for cid in ([fx["recruit"]] if isinstance(fx.get("recruit"), str) else fx.get("recruit", [])):
        if cid not in comp_ids:
            E(f"{wc}: 동료 {cid} 없음")
    for nid in ([fx["rumor"]] if isinstance(fx.get("rumor"), str) else fx.get("rumor", [])):
        ref(nid, wc, {"nodes"})


# ---- 확장 대사 줄(docs/대사_작성_지침.md) — tools/scenario_lib.py LINE_* 와 같은 값
LINE_KEYS = {"line_id", "who", "role_type", "text", "hero_variants", "emotion", "reaction", "illust", "scene_desc", "glossary_refs"}
GLOSSARY = STORY.get("glossary", {})   # data_src/story/dialogue_rules.json 쉬운 말 사전
_rules = ROOT / "data_src" / "story" / "dialogue_rules.json"
GLOSSARY_BASE = json.loads(_rules.read_text(encoding="utf-8"))["language_rules"]["hanja_to_easy_korean"] if _rules.exists() else GLOSSARY   # 풀이 없이 쓰면 경고하는 낱말(기본 사전만)
SFX_TODO = set()   # 아직 음원이 없는 대사 효과음 se_* (런타임은 이름의 낱말로 비슷한 기존 음원을 씀)
EMOTIONS = {"neutral", "warm", "serious", "determined", "surprised", "humorous", "sad", "angry"}
ROLE_TYPES = {"npc", "companion", "boss", "hero", "narration"}
ANIMS = {"nod", "shake_head", "gasp", "strike_pose", "sigh"}
SFX_ALIAS = {
    "se_paper_rustle", "se_sword_draw", "se_drum_hit", "se_chime",
    "se_illust_chime_soft", "se_illust_heritage_resonance", "se_illust_folktale_chime",
    "se_illust_comic_pop", "se_illust_compass_chime", "se_illust_sesi_chime",
    "se_illust_craft_reuse", "se_illust_page_turn_chime",
}   # DialogueSystem.SFX_ALIAS
SITUATIONAL = {"minigame_dialogue": {"before", "on_success", "on_fail"}, "battle_dialogue": {"intro_banter", "victory", "defeat"},
               "deliver_dialogue": {"on_hand_over", "on_complete"}}
enemy_ids = {e["id"] for e in S["enemies"]}
_exc = ROOT / "data_src" / "story" / "illust_exceptions.json"
ILLUST_EXC = json.loads(_exc.read_text(encoding="utf-8")).get("quests", {}) if _exc.exists() else {}   # 사람이 허용한 선별 기준 밖 퀘스트
FINAL_PROMO = {p["id"] for c in S["companions"] for p in c.get("promotion", []) if int(p.get("tier", 0)) == int(c.get("max_tier", 5))}
ILLUSTS = {}   # illust_id → (프롬프트, 장면 설명, 위치) — gen_asset_manifest 가 같은 규칙으로 모음
n_line_ext = 0


def check_who(who, w):
    base = who
    if "@" in who:
        base, expr = who.rsplit("@", 1)
        if not re.match(r"^[A-Za-z0-9_]+$", expr):
            E(f"{w}: 잘못된 표정 태그 {who}")
    if base in ("hero", "narration", "") or base in comp_ids:
        return base
    if base.startswith("npc:"):
        parts = base.split(":", 2)
        if len(parts) < 3 or parts[1] not in NPC_ROLES:
            E(f"{w}: NPC 화자 형식 npc:<역할>:<이름> — {who}")
        return base
    if base.startswith("enemy:"):
        if base[6:] not in enemy_ids:
            E(f"{w}: 적 화자 {base[6:]} 없음")
        return base
    if base in enemy_ids:
        return base
    E(f"{w}: 알 수 없는 화자 {who}")
    return base


def check_line(ln, w):
    """확장 줄 필드 검사(기본 {who, text} 줄은 그대로 통과)"""
    global n_line_ext
    if not isinstance(ln, dict):
        E(f"{w}: 대사 줄은 객체")
        return
    if "bgm" in ln and ln["bgm"] not in ("sad", "festival", "tense", "ghost"):   # 그 줄부터 바뀌는 장면 음악(DialogueView)
        E(f"{w}: bgm {ln['bgm']} (가능: sad·festival·tense·ghost)")
    extra = set(ln) - LINE_KEYS - {"req", "bgm"}   # req: 앞서 고른 선택에 따라 보이는 여운 줄(DialogueSystem.play_quest 가 거른다)
    if extra:
        E(f"{w}: 대사 줄 키 {sorted(extra)} (가능: {', '.join(sorted(LINE_KEYS | {'req'}))})")
    if isinstance(ln.get("req"), dict):
        bad_req = set(ln["req"]) - REQ_KEYS
        if bad_req:
            E(f"{w}: 줄 req 키 {sorted(bad_req)} (가능: {', '.join(sorted(REQ_KEYS))})")
    if set(ln) - {"who", "text"}:
        n_line_ext += 1
    base = check_who(str(ln.get("who", "")), w)
    if not str(ln.get("text", "")).strip():
        E(f"{w}: 빈 대사")
    hv = ln.get("hero_variants")
    if hv is not None:
        if not isinstance(hv, dict) or any(not isinstance(v, str) or not v.strip() for v in hv.values()):
            E(f"{w}: hero_variants 는 {{직업키: 비어있지 않은 문장}}")
    if "emotion" in ln and ln["emotion"] not in EMOTIONS:
        E(f"{w}: emotion {ln['emotion']} (가능: {', '.join(sorted(EMOTIONS))})")
    rt = ln.get("role_type")
    if rt is not None:
        want = ("hero" if base == "hero" else "narration" if base in ("", "narration") else "npc" if base.startswith("npc:")
                else "companion" if base in comp_ids else "boss")
        if rt not in ROLE_TYPES:
            E(f"{w}: role_type {rt} (가능: {', '.join(sorted(ROLE_TYPES))})")
        elif rt != want:
            E(f"{w}: role_type {rt} ≠ 화자 {ln.get('who')} ({want})")
    rc = ln.get("reaction")
    if rc is not None:
        if not isinstance(rc, dict) or set(rc) - {"sfx", "anim", "follow_up", "illust_sfx"}:
            E(f"{w}: reaction 은 {{sfx, anim, follow_up, illust_sfx}}")
        else:
            for skey in ("sfx", "illust_sfx"):
                sfx = rc.get(skey)
                if sfx and sfx not in AUDIO_DOC.get("sfx", {}) and sfx not in SFX_ALIAS:
                    if re.match(r"^se_[a-z0-9_]+$", str(sfx)):
                        SFX_TODO.add(sfx)
                    else:
                        E(f"{w}: reaction.{skey} {sfx} — 28_audio 효과음 이름 또는 se_<영문 소문자>")
            if rc.get("anim") and rc["anim"] not in ANIMS:
                E(f"{w}: reaction.anim {rc['anim']} (가능: {', '.join(sorted(ANIMS))})")
    il = ln.get("illust")
    if il is not None:
        if not isinstance(il, dict) or set(il) - {"needed", "illust_id", "illust_prompt"}:
            E(f"{w}: illust 는 {{needed, illust_id, illust_prompt}}")
        elif il.get("needed"):
            iid = il.get("illust_id")
            if not iid or not re.match(r"^ill_[a-z0-9_]+$", str(iid)):
                E(f"{w}: illust.needed 면 illust_id 필요(ill_로 시작, 영문 소문자·숫자·_)")
            elif not str(il.get("illust_prompt") or "").strip():
                E(f"{w}: illust {iid}: illust_prompt 비어 있음")
            else:
                ILLUSTS.setdefault(iid, (il["illust_prompt"], ln.get("scene_desc", ""), w))


    # 쉬운 말: glossary_refs 는 사전에 있어야 하고 본문에 '말(풀이)' 로 나와야 함. 사전 낱말을 풀이 없이 쓰면 경고
    text = str(ln.get("text", ""))
    refs = ln.get("glossary_refs", [])
    if not isinstance(refs, list):
        E(f"{w}: glossary_refs 는 목록")
        refs = []
    for g in refs:
        if g not in GLOSSARY:
            E(f"{w}: glossary_refs '{g}' 가 쉬운 말 사전(data_src/story/dialogue_rules.json)에 없음")
        elif not re.search(rf"{re.escape(g)}[가-힣]{{0,2}}\(", text):
            W(f"{w}: '{g}' 첫 등장은 '{g}(풀이)' 형식으로")
    if set(ln) - {"who", "text"}:
        for g, easy in GLOSSARY_BASE.items():
            # 앞글자가 한글인 무관한 단어 내부('시선도' 등)와 '제자리'·'현무암' 오탐을 제외하고 검사
            pat = r"(?<![가-힣])제자(?!리)" if g == "제자" else r"(?<![가-힣])현무(?!암)" if g == "현무" else rf"(?<![가-힣]){re.escape(g)}"
            if re.search(pat, text) and g not in refs and not re.search(rf"{re.escape(g)}[가-힣]{{0,2}}\(", text):
                W(f"{w}: 어려운 말 '{g}' → '{easy}' 로 바꾸거나 '{g}({easy})' + glossary_refs")
    check_korean_josa_and_leaks(text, w)
    if isinstance(hv, dict):
        for hk, htxt in hv.items():
            check_korean_josa_and_leaks(str(htxt), f"{w}.{hk}")


RE_PAREN_JOSA = re.compile(r"([가-힣])\s*\([^()]+\)(을|를|이|가|은|는|과|와|으로|로)(?=[\s.,!?~…·]|$)")
RE_QUOTE_JOSA = re.compile(r"([가-힣])([』」》'\"”’])(을|를|이|가|은|는|과|와|으로|로)(?=[\s.,!?~…·]|$)")
RE_BARE_RO = re.compile(r"([가-힣]{2,})(로)(?=\s+(?:향해|갑시다|가|떠나|돌아|오|내려|올라|건너|향하|나서))")
RE_BARE_EURO = re.compile(r"([가-힣]{2,})(으로)(?=\s+(?:향해|갑시다|가|떠나|돌아|오|내려|올라|건너|향하|나서))")
RE_UI_LEAK = re.compile(r"(【(?:전설|전우치|김만덕|박문수|인연)|\(통합\)|\(통합판\)|전승 서사\s*—|[2-5]등급\s*—|동료 영입:|비전 전수:)")


def _batchim(ch):
    code = ord(ch)
    if code < 0xAC00 or code > 0xD7A3:
        return None
    jong = (code - 0xAC00) % 28
    return (jong != 0, jong == 8)


def _josa_mismatch(has_b, is_r, j):
    if j == "을" and not has_b:
        return "를"
    if j == "를" and has_b:
        return "을"
    if j == "이" and not has_b:
        return "가"
    if j == "가" and has_b:
        return "이"
    if j == "은" and not has_b:
        return "는"
    if j == "는" and has_b:
        return "은"
    if j == "과" and not has_b:
        return "와"
    if j == "와" and has_b:
        return "과"
    if j == "으로" and (not has_b or is_r):
        return "로"
    if j == "로" and (has_b and not is_r):
        return "으로"
    return None


def check_korean_josa_and_leaks(txt, w):
    for m in RE_PAREN_JOSA.finditer(txt):
        b = _batchim(m.group(1))
        if b:
            want = _josa_mismatch(b[0], b[1], m.group(2))
            if want:
                E(f"{w}: 괄호 앞 '{m.group(1)}' 받침 조사 불일치 '{m.group(0)}' → '{want}'")
    for m in RE_QUOTE_JOSA.finditer(txt):
        b = _batchim(m.group(1))
        if b:
            want = _josa_mismatch(b[0], b[1], m.group(3))
            if want:
                E(f"{w}: 따옴표 앞 '{m.group(1)}' 받침 조사 불일치 '{m.group(0)}' → '{want}'")
    for m in RE_BARE_RO.finditer(txt):
        stem = m.group(1)
        b = _batchim(stem[-1])
        if b and b[0] and not b[1] and not re.search(r"(?:스스로|실로|참로)$", stem):
            E(f"{w}: 조사 오기 '{m.group(0)}' → '{stem}으로'")
    for m in RE_BARE_EURO.finditer(txt):
        stem = m.group(1)
        b = _batchim(stem[-1])
        if b and (not b[0] or b[1]):
            E(f"{w}: 조사 오기 '{m.group(0)}' → '{stem}로'")
    lm = RE_UI_LEAK.search(txt)
    if lm:
        E(f"{w}: 대사 내 UI/메타 표기 누출 '{lm.group(1)}'")


def check_situational(src, w):
    for kind, parts in SITUATIONAL.items():
        blk = src.get(kind)
        if blk is None:
            continue
        if not isinstance(blk, dict) or set(blk) - parts:
            E(f"{w}: {kind} 칸은 {', '.join(sorted(parts))}")
            continue
        for part, ls in blk.items():
            if not isinstance(ls, list) or not ls:
                E(f"{w}: {kind}.{part} 는 대사 줄 목록")
                continue
            for j, ln in enumerate(ls):
                check_line(ln, f"{w} {kind}.{part}[{j}]")


def check_scene(sc, w):
    global n_scene, n_choice
    n_scene += 1
    bg = sc.get("bg", "")
    if bg and not bg.startswith("res://") and bg not in by:
        E(f"{w}: 배경 {bg} 없음")
    if bg.startswith("res://") and not (ROOT / bg[len("res://"):]).exists():
        E(f"{w}: 배경 파일 없음 {bg}")
    lines_ = sc.get("lines", [])
    if not lines_ and not sc.get("choices"):
        E(f"{w}: 대사 없음")
    for who in sc.get("cast", []):
        check_who(who, w)
    lids = [ln.get("line_id") for ln in lines_ if isinstance(ln, dict) and ln.get("line_id")]
    if len(set(lids)) != len(lids):
        E(f"{w}: line_id 중복")
    for j, ln in enumerate(lines_):
        check_line(ln, f"{w} 줄{j}")
    check_situational(sc, w)
    chs = sc.get("choices", [])
    ids_ = [c.get("id") for c in chs]
    if len(set(ids_)) != len(ids_):
        E(f"{w}: 선택지 id 중복")
    if chs and all(c.get("req") for c in chs):
        W(f"{w}: 조건 없는 선택지가 하나도 없음(모두 비활성일 수 있음)")
    for c in chs:
        n_choice += 1
        wc = f"{w} 선택지 {c.get('id')}"
        req, fx = c.get("req", {}), c.get("effects", {})
        for k in set(req) - REQ_KEYS:
            E(f"{wc}: 알 수 없는 조건 키 {k}")
        check_fx(fx, wc)
        for k in req.get("knowledge", {}):
            if k not in KNOW:
                E(f"{wc}: 지식 키 {k}")
        for iid in req.get("items", {}):
            ref(iid, wc)
        for cid in ([req["party"]] if isinstance(req.get("party"), str) else req.get("party", [])):
            if cid not in comp_ids:
                E(f"{wc}: 동료 {cid} 없음")
        for cl in ([req["class"]] if isinstance(req.get("class"), str) else req.get("class", [])):
            if cl not in class_ids:
                E(f"{wc}: 직업 {cl} 없음")
        for nd in ([req["visited"]] if isinstance(req.get("visited"), str) else req.get("visited", [])):
            ref(nd, wc, {"nodes"})


for key, nv in STORY.get("narratives", {}).items():
    w = f"24 서사 {key}"
    if not key.startswith("quest:") or key[6:] not in qids:
        E(f"{w}: 연결된 퀘스트 없음")
        continue
    rt = QROUTE.get(key[6:])
    if rt is not None and len(nv.get("steps", [])) != len(rt):
        E(f"{w}: steps {len(nv.get('steps', []))}개 ≠ 동선 {len(rt)}노드")
    if nv.get("status") not in ("draft", "edited", "final"):
        E(f"{w}: status {nv.get('status')} (draft|edited|final)")
    for part in ("intro", "outro"):
        if part in nv:
            check_scene(nv[part], f"{w}.{part}")
    for i, st in enumerate(nv.get("steps", [])):
        check_scene(st, f"{w}.steps[{i}]")
    check_situational(nv, w)
    # 하이라이트 일러스트 선별: 퀘스트 서사는 5등급 전설 · 동료 영입(q_cp_*)만
    qrow = next((q for q in STORY.get("quests", []) if q["id"] == key[6:]), {})
    ok_il = key[6:].startswith("q_cp_") or (qrow.get("type") == "lore" and int(qrow.get("tier", 0)) >= 5)         or key[6:] in ILLUST_EXC         or key[6:] in FINAL_PROMO   # 동료 마지막 승급(서사 완성) — Gemini 원고 기준
    if not ok_il:
        v12_prefixes = ("ill_sesi_", "ill_exp_cluster_", "ill_heritage_obj_", "ill_craft_", "ill_yasa_")
        for part, sc_ in [("intro", nv.get("intro")), ("outro", nv.get("outro"))] + [(f"steps[{i}]", s_) for i, s_ in enumerate(nv.get("steps", []))]:
            for ln in (sc_ or {}).get("lines", []):
                if isinstance(ln, dict) and (ln.get("illust") or {}).get("needed"):
                    iid = str(ln["illust"].get("illust_id") or "")
                    if not iid.startswith(v12_prefixes):
                        W(f"{w}.{part}: 하이라이트 일러스트 {iid} — 선별 기준 밖(5등급 전설·동료 영입·시나리오 도입/결말만)")
for e in S["events"]:
    for i, st in enumerate(e.get("stages", [])):
        check_situational(st, f"20 {e['id']} 단계 {i}")
        if "dialogue" in st:
            check_scene(st["dialogue"], f"20 {e['id']} 단계 {i} dialogue")
        if "effects" in st:
            check_fx(st["effects"], f"20 {e['id']} 단계 {i} effects")
        _lt = st.get("later")  # 뒷이야기: 단계 later{who, nodes, days} 와 모든 선택지의 later 한 줄이 짝이다
        if _lt is not None:
            check_who(_lt.get("who", ""), f"20 {e['id']} 단계 {i} later")
            if not _lt.get("nodes") or not isinstance(_lt.get("days"), int):
                E(f"20 {e['id']} 단계 {i} later: nodes·days 필요")
            for nd in _lt.get("nodes", []):
                ref(nd, f"20 {e['id']} 단계 {i} later", {"nodes"})
        if any(bool(str(c.get("later", "")).strip()) != (_lt is not None) for c in st.get("choices", [])):
            E(f"20 {e['id']} 단계 {i}: 뒷이야기(later)는 단계와 모든 선택지에 함께 적는다")
        for c in st.get("choices", []):
            check_fx(c.get("effects", {}), f"20 {e['id']} 단계 {i} 선택지 {c.get('id')}")
            _fx = c.get("effects", {})
            for _r in [c.get("req", {})] + c.get("req", {}).get("any", []):   # '또는 어사' 같은 대안 조건 속 직업 이름까지
                for cl in ([_r["class"]] if isinstance(_r.get("class"), str) else _r.get("class", [])):
                    if cl not in class_ids:
                        E(f"20 {e['id']} 단계 {i} 선택지 {c.get('id')}: 직업 {cl} 없음")
            if _fx.get("hours") and i < len(e["stages"]) - 1 and e.get("deadline_days"):
                E(f"20 {e['id']} 단계 {i} 선택지 {c.get('id')}: 기한 있는 이야기 중간에는 hours 를 쓰지 않는다")
            if (_fx.get("money", 0) < 0 or _fx.get("take") or _fx.get("tire")) and not any(
                    not o.get("req") and o["effects"].get("money", 0) >= 0 and not o["effects"].get("take") and not o["effects"].get("tire")
                    for o in st["choices"]):
                E(f"20 {e['id']} 단계 {i}: 대가 있는 선택 곁에 조건도 대가도 없는 길이 하나는 있어야 한다")
for m in S["mains"]:
    for ch in m.get("chapters", []):
        for i, st in enumerate(ch.get("stages", [])):
            check_situational(st, f"20 {m['id']} {ch.get('chapter')}장 {i}")
            if "dialogue" in st:
                check_scene(st["dialogue"], f"20 {m['id']} {ch.get('chapter')}장 {i} dialogue")
            if "effects" in st:
                check_fx(st["effects"], f"20 {m['id']} {ch.get('chapter')}장 {i} effects")
            for b in st.get("effects_if", []) + st.get("waves_if", []):   # 앞에서 고른 선택에 따라 달라지는 보답·적 편성
                check_fx(b.get("effects", {}), f"20 {m['id']} {ch.get('chapter')}장 {i} effects_if")
                for k in set(b["req"]) - REQ_KEYS:
                    E(f"20 {m['id']} {ch.get('chapter')}장 {i}: 알 수 없는 조건 키 {k}")
            for c in st.get("choices", []):
                check_fx(c.get("effects", {}), f"20 {m['id']} {ch.get('chapter')}장 {i} 선택지 {c.get('id')}")
                for k in set(c.get("req", {})) - REQ_KEYS:
                    E(f"20 {m['id']} {ch.get('chapter')}장 {i}: 알 수 없는 조건 키 {k}")
MG_ALL = {m["id"]: m for m in S["minigames"] + STORY.get("minigames", [])}
for hid, v in STORY.get("mg_variants", {}).items():
    w = f"24 mg_variants {hid}"
    ref(hid, w, {"heritage"})
    m = MG_ALL.get(v.get("minigame"))
    if not m:
        E(f"{w}: 미니게임 {v.get('minigame')} 없음")
        continue
    pr, impl = v.get("params", {}), m["impl"]
    if impl == "quiz":
        bank = pr.get("bank", m.get("params", {}).get("bank", []))
        if len(bank) < int(pr.get("need", 1)):
            E(f"{w}: 문항 {len(bank)} < need {pr.get('need')}")
        for qq in bank:
            if len(qq.get("options", [])) < 2 or not 0 <= int(qq.get("answer", -1)) < len(qq["options"]):
                E(f"{w}: 문항 형식 오류 {qq.get('q', '')[:20]}")
    elif impl == "sliding" and not 3 <= int(pr.get("size", 3)) <= 5:
        E(f"{w}: size {pr.get('size')}")
    elif impl == "trace" and len(pr.get("points", m.get("params", {}).get("points", []))) < 3:
        E(f"{w}: 부적 점 3개 미만")
    elif impl == "timing" and not 0 < float(pr.get("zone", 0.1)) < 0.5:
        E(f"{w}: zone {pr.get('zone')}")
    elif impl == "gauge":
        b = pr.get("band", m.get("params", {}).get("band", [40, 60]))
        if not 0 <= b[0] < b[1] <= 100:
            E(f"{w}: band {b}")

# ================================================================ 25 거점 엑스트라 NPC
tf_seen = set()
for role in TOWNSFOLK.get("roles", []):
    rid = role.get("id", "")
    w = f"25 {rid}"
    if not rid or rid in tf_seen:
        E(f"{w}: id 누락/중복")
    tf_seen.add(rid)
    wh = role.get("where", {})
    for nid in wh.get("nodes", []):
        ref(nid, w, {"nodes"})
    for rg in wh.get("regions", []):
        if rg not in adj:
            E(f"{w}: 권역 {rg} 없음")
    for fc in wh.get("facilities", []):
        if fc not in FACILITIES:
            E(f"{w}: 시설 {fc} 없음")
    if not role.get("lines"):
        E(f"{w}: 대사(lines) 비어 있음")

# ================================================================ 26 팔도 교역 세계
SOLAR_24 = {"입춘", "우수", "경칩", "춘분", "청명", "곡우", "입하", "소만", "망종", "하지", "소서", "대서",
            "입추", "처서", "백로", "추분", "한로", "상강", "입동", "소설", "대설", "동지", "소한", "대한"}
boom_ids = set()
for b in ECON.get("boom_templates", []):
    bid = b.get("id", "")
    w = f"26 boom {bid}"
    if not bid or bid in boom_ids:
        E(f"{w}: id 누락/중복")
    boom_ids.add(bid)
    for rg in b.get("target_regions", []):
        if rg != "*" and rg not in adj:
            E(f"{w}: 권역 {rg} 없음")
    if not 0.3 <= float(b.get("sell_mult", 1.0)) <= 3.0 or not 0.3 <= float(b.get("buy_mult", 1.0)) <= 3.0:
        E(f"{w}: 배율 범위 오류")
fair_ids = set()
for f in ECON.get("seasonal_fairs", []):
    fid = f.get("id", "")
    w = f"26 fair {fid}"
    if not fid or fid in fair_ids:
        E(f"{w}: id 누락/중복")
    fair_ids.add(fid)
    ref(f.get("node", ""), w, {"nodes"})
    if f.get("region") not in adj:
        E(f"{w}: 권역 {f.get('region')} 없음")
    for tm in f.get("solar_terms", []):
        if tm not in SOLAR_24:
            E(f"{w}: 절기 {tm} 오류")
rival_ids = set()
for rv in ECON.get("rivals", []):
    rid = rv.get("id", "")
    w = f"26 rival {rid}"
    if not rid or rid in rival_ids:
        E(f"{w}: id 누락/중복")
    rival_ids.add(rid)
    ref(rv.get("home_node", ""), w, {"nodes"})
    for rg in rv.get("regions", []):
        if rg not in adj:
            E(f"{w}: 권역 {rg} 없음")

# ================================================================ 27 노상 돌발 이벤트 · 동료 한마디
re_ids = set()
for ev in ROAD.get("road_events", []):
    eid = ev.get("id", "")
    w = f"27 road_event {eid}"
    if not eid or eid in re_ids:
        E(f"{w}: id 누락/중복")
    re_ids.add(eid)
    for rg in ev.get("regions", []):
        if rg != "*" and rg not in adj:
            E(f"{w}: 권역 {rg} 없음")
    check_scene(ev.get("dialogue", {}), w)
cs_ids = {s.get("id") for s in ROAD.get("choice_scenes", [])}
for s in ROAD.get("choice_scenes", []):
    w = f"27 choice_scene {s.get('id')}"
    if s.get("enabled", True):
        check_scene(s.get("dialogue", {}), w)
        for rls in s.get("dialogue", {}).get("result_lines", {}).values():
            check_scene({"lines": rls}, w + " 결과")
    if s.get("after") and s["after"].get("scene") not in cs_ids:
        E(f"{w}: after.scene {s['after'].get('scene')} 없음")
_ports = load("31_sea.json").get("ports", [])
_nodes27 = [n_ for n_ in load("regions.json").get("nodes", [])]
for s in ROAD.get("road_events", []) + ROAD.get("choice_scenes", []):   # 자리·때 조건
    w = f"27 {s.get('id')}"
    for k_ in ("near", "nodes"):
        for nd in s.get(k_, []):
            if nd != "@port":
                ref(nd, f"{w} {k_}", {"nodes"})
    for f_ in s.get("facilities", []):
        if f_ not in FACILITIES:
            E(f"{w}: 시설 {f_} 없음")
    if s.get("day") and s.get("night"):
        E(f"{w}: day 와 night 를 함께 쓸 수 없음")
    if set(s.get("seasons", [])) - {0, 1, 2, 3}:
        E(f"{w}: seasons 는 0~3")
    if set(s.get("weathers", [])) - {"clear", "rain", "storm", "snow", "fog"}:
        E(f"{w}: weathers {s['weathers']}")
    if set(s.get("terrains", [])) - {"road", "trail", "mountain", "village_outskirt", "water"}:
        E(f"{w}: terrains {s['terrains']}")
    if s.get("kind") == "node_enter":   # 나올 곳이 한 군데도 없으면 오류
        want_ = [x for nd in s.get("nodes", []) for x in (_ports if nd == "@port" else [nd])]
        if not any((not s.get("node_types") or n_["type"] in s["node_types"]) and (not want_ or n_["id"] in want_)
                   and (not s.get("facilities") or set(s["facilities"]) & set(n_.get("facilities", [])))
                   and ("*" in s.get("regions", ["*"]) or n_["region"] in s["regions"]) for n_ in _nodes27):
            E(f"{w}: 조건에 맞는 장소가 없음")
RIVALS = load("32_rivals.json")   # 경쟁자
_job_kinds = set(load("22_side_systems.json").get("board_commissions", {}).get("types", {}))
for k_, g_ in RIVALS.get("kinds", {}).items():
    if k_ not in _job_kinds or (g_ != "trade" and g_ not in RIVALS.get("groups", {})):
        E(f"32 kinds {k_}: 청부 종류나 무리 이름 {g_} 없음")
for k_ in _job_kinds - set(RIVALS.get("kinds", {})):
    E(f"32 kinds: 청부 {k_} 을 두고 겨루는 무리가 없음")
for rg in RIVALS.get("guilds", {}):
    if rg not in adj:
        E(f"32 guilds: 권역 {rg} 없음")
for k_, t_ in RIVALS.get("expired", {}).items():
    if t_.count("%s") != 1:
        E(f"32 expired {k_}: 이름 자리 %s 하나 필요")
for p_ in load("33_story_paths.json").get("paths", []):   # 이야기로 열리는 길
    w = f"33 {p_.get('id')}"
    ref(p_.get("a", ""), w, {"nodes"})
    ref(p_.get("b", ""), w, {"nodes"})
    if p_.get("kind") not in ("border", "ferry") or not p_.get("req") or not p_.get("lines"):
        E(f"{w}: 종류·여는 조건·알림 글 확인")
MUSEUM = load("35_museum.json")   # 박물관 소장품·녹음 해설 (tools/heritage/apply_links.py)
for i_, m_ in MUSEUM["items"].items():
    ref(i_, f"35 {i_}")
    if m_.get("rel") not in ("same", "near", "kind", "tool", "about") or not all(m_.get(k) for k in ("name", "holder", "era", "material")):
        E(f"35 {i_}: 관계·이름·소장·시대·재질 확인")
for i_, p_ in MUSEUM["photos"].items():
    ref(i_, f"35 photos {i_}", {"heritage"})
    if len(p_["file"]) != 22 or not p_["name"] or p_["era"] not in ("대한제국", "일제강점기"):
        E(f"35 photos {i_}: 번호·설명·시대 확인")
for i_, u_ in MUSEUM["voice"].items():
    ref(i_, f"35 voice {i_}", {"heritage"})
    if not u_.startswith("http") or not u_.endswith(".mp3"):
        E(f"35 voice {i_}: 주소 {u_}")
MOUNTAINS = load("34_mountains.json")   # 큰 산 답사
for m_ in MOUNTAINS.get("mountains", []):
    w = f"34 {m_.get('id')}"
    for nd in m_["starts"] + ([] if m_["bg"].startswith("res://") else [m_["bg"]]):
        ref(nd, w, {"nodes"})
    if m_["bg"].startswith("res://") and not (ROOT / m_["bg"][6:]).exists():
        E(f"{w}: 배경 그림 없음 {m_['bg']}")
    for s_ in m_["stories"]:
        if s_ not in {q_.get("id") for q_ in load("24_story.json").get("quests", [])}:
            ref(s_, w)
    if m_["page"] not in {p_.get("id") for p_ in load("30_travelogue.json").get("pages", [])}:
        E(f"{w}: 유람록 쪽 {m_['page']} 없음")
    for rn_, r_ in m_["routes"].items():
        for h_ in r_.get("herbs", {}):
            ref(h_, w)
        if "fight" in r_ and not r_["fight"].get("won"):
            E(f"{w} {rn_}: 싸움에 이긴 뒤 글(won) 없음")
        for wv_ in r_.get("fight", {}).get("waves", []):
            for en_ in wv_:
                ref(en_, w)
        for fk_ in r_["forks"]:
            if len(fk_["choices"]) != 2 or any(c_["ease"] not in MOUNTAINS["preps"] for c_ in fk_["choices"]):
                E(f"{w} {rn_}: 갈림길은 두 길이고 채비 이름이 맞아야 함")
SEA = load("31_sea.json")   # 항구와 물길
for nd in SEA.get("ports", []):
    ref(nd, f"31 ports {nd}", {"nodes"})
for l_ in SEA.get("links", []):
    if l_[0] not in SEA["ports"] or l_[1] not in SEA["ports"] or not l_[2] > 0:
        E(f"31 links {l_}: 항구 목록에 없거나 거리가 0")
for b_ in SEA.get("boats", {}):
    ref(b_, f"31 boats {b_}")
_sea_links = {frozenset(l_[:2]) for l_ in SEA.get("links", [])}
for nd, ls_ in SEA["wrecks"].items():
    if isinstance(ls_, list):
        ref(nd, f"31 wrecks {nd}", {"nodes"})
        if not ls_ or any(frozenset(l_) not in _sea_links for l_ in ls_):
            E(f"31 wrecks {nd}: links 에 없는 물길")
_ranks = len(SEA["fights"]["toll"])
for k_, f_ in SEA["fights"]["foes"].items():
    if len(f_["waves"]) != _ranks or len(f_["scale"]) != _ranks:
        E(f"31 fights {k_}: 신분별 칸 수가 toll 과 다름")
    for eid in (e_ for wv_ in f_["waves"] for e_ in wv_):
        ref(eid, f"31 fights {k_}", {"enemies"})
for s in ROAD.get("choice_scenes", []):
    d_ = s.get("dialogue", {})
    if (s.get("kind") == "sea_fight") != (d_.get("sea_fight") in SEA["fights"]["foes"]):
        E(f"27 choice_scene {s.get('id')}: kind sea_fight 와 dialogue.sea_fight(31 fights.foes) 가 맞지 않음")
    if s.get("kind") == "sea_fight" and [c_.get("act") for c_ in d_["choices"]] != ["fight", "flee", "pay"]:
        E(f"27 choice_scene {s.get('id')}: 바다 싸움 선택지는 fight·flee·pay 차례")
TRAVELOGUE = load("30_travelogue.json")   # 숨은 곳 발견 글 · 유람록
for nd in TRAVELOGUE.get("reveals", {}):
    ref(nd, f"30 reveals {nd}", {"nodes"})
_tl_ids = set()
for p_ in TRAVELOGUE.get("pages", []):
    w = f"30 유람록 {p_.get('id')}"
    _tl_node = None if p_.get("climb") else p_.get("node")  # 산에 올라 쓰는 쪽은 걸어가서 쓰는 쪽과 장소가 같아도 된다
    if p_.get("id") in _tl_ids or (_tl_node and _tl_node in _tl_ids):
        E(f"{w}: id 또는 장소 중복")
    _tl_ids |= {p_.get("id"), _tl_node}
    ref(p_.get("node", ""), w, {"nodes"})
    check_scene({"cast": p_.get("cast", []), "lines": p_.get("lines", [])}, w)
    if len(p_.get("records", [])) != 3:
        E(f"{w}: 남길 한 줄은 셋이어야 함")
    if len(p_.get("note", [])) != 2:
        E(f"{w}: 각색 안내(note) 없음")
    for k in p_.get("knowledge_xp", {}):
        if k not in KNOW:
            E(f"{w}: 지식 키 {k}")
bn_ids = set()
for bn in ROAD.get("banter", []):
    bid = bn.get("id", "")
    w = f"27 banter {bid}"
    if not bid or bid in bn_ids:
        E(f"{w}: id 누락/중복")
    bn_ids.add(bid)
    if bn.get("companion") not in comp_ids:
        E(f"{w}: 동료 {bn.get('companion')} 없음")
    if bn.get("trigger") not in ("arrive", "camp"):
        E(f"{w}: trigger {bn.get('trigger')}")
    for rg in bn.get("regions", []):
        if rg != "*" and rg not in adj:
            E(f"{w}: 권역 {rg} 없음")
    for nd in bn.get("nodes", []):
        ref(nd, w, {"nodes"})
    check_korean_josa_and_leaks(str(bn.get("text", "")), w)

# ================================================================ 28 오디오 카탈로그
for sec in ("bgm", "sfx"):
    for akey, entry in AUDIO_DOC.get(sec, {}).items():
        w = f"28 {sec}.{akey}"
        p = str(entry.get("path", ""))
        if not p.startswith("res://assets/audio/"):
            E(f"{w}: 잘못된 경로 {p}")
        if not isinstance(entry.get("volume_db"), (int, float)):
            E(f"{w}: volume_db 숫자 필요")

# ================================================================ 보고
cnt = {"01": "heritage", "02": "items", "03": "specialties", "04": "foods", "05": "materials", "06": "life_gear", "07": "mounts",
       "08": "capture", "09": "herbal", "10": "herbs", "11": "food_recipes", "12": "enemies", "13": "companions", "14": "skills",
       "15": "books", "16": "mojak", "17": "instances", "19": "classes", "21": "minigames"}
print("=" * 72)
print("시트 커버리지 (현재 / 목표)")
for s in OV["sheets"]:
    k = cnt.get(s["no"])
    if k is None:
        continue
    n = len(S[k])
    print(f"  {s['no']} {s['name']:<24} {n:>4} / {s['target_count']:<4} {'완비' if n >= s['target_count'] else ''}")
print(f"  월드: 권역 {len(S['regions'])} · 노드 {len(S['nodes'])} · 간선 {len(REG['edges'])} · 국경 {len(REG['border_links'])} · 뱃길 {len(REG['sea_routes'])}")
print(f"  이벤트 {len(S['events'])} + 메인 {len(S['mains'])}×{len(S['mains'][0]['chapters'])}장 · 동선 큐 검증 {routes_checked}건")
print(f"  24 대화·서사: 퀘스트 {len(STORY.get('quests', []))} · 서사 {len(STORY.get('narratives', {}))} · 장면 {n_scene} · 선택지 {n_choice}"
      f" · 전설 잠금 {len(STORY.get('lore_gate', {}))} · 미니게임 변형 {len(STORY.get('mg_variants', {}))}")
print(f"  확장 대사 줄 {n_line_ext} · 하이라이트 일러스트 {len(ILLUSTS)} · 쉬운 말 사전 {len(GLOSSARY)}"
      + (f" · 음원 제작 필요 효과음 {len(SFX_TODO)}: {', '.join(sorted(SFX_TODO))}" if SFX_TODO else ""))
print("  신분 임계:", th, f"≈ {OV['rank']['formula']['a']:,.0f}·(L−1)^{OV['rank']['formula']['k']}",
      f"· 명성 예산 최대 {rb.get('max', 0):,} / 기준 {rb.get('reference', 0):,} / 최소 {rb.get('min', 0):,}")
print("  도 5단계 요건:", {p["name"]: p["standing_req"][-1] for p in OV["provinces"]})
for w_ in warnings:
    print("  [경고]", w_)
print("=" * 72)
if errors:
    for e_ in errors:
        print("  [오류]", e_)
    print(f"FAIL — 오류 {len(errors)}건")
    sys.exit(1)
print(f"PASS — 레코드 {len(by)}건, 오류 0, 경고 {len(warnings)}")
