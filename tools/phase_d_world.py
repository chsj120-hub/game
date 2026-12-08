#!/usr/bin/env python3
"""Phase D 월드 통합·특별 건물·권역 시설 균형·대도시 이벤트 빌더.

data_src/phase_d_world.json 선언을 읽어 data/*.json(regions, 01~26) 에 반영한다.
- 중복/부속 유적 노드를 부모 사찰·산성·서원으로 통합
- 도시/마을 내부·인접(5km 이내) 소형 명소 노드를 도시 내 landmarks(특별 건물/명소)로 흡수
- 9종 특별 건물 아키타입 배치 & 대도시 전용 이벤트 추가
- 권역별 시설 균형(공방·병영·나루·혜민서·목공소·암시장·독립 거점 기능) 반영
- 모든 데이터(유산·동료·장비·인스턴스·이벤트·서사·튜토리얼·주민·경제)의 노드 참조 및 동선 규칙 자동 복구
"""
import json
import math
import sys
from collections import defaultdict, deque
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import DATA, ROOT, SRC, load, save  # noqa: E402

CFG_PATH = SRC / "phase_d_world.json"

DATA_FILES_WITH_NODES = [
    "01_heritage.json",
    "02_equipment.json",
    "03_specialties.json",
    "07_mounts.json",
    "12_enemies.json",
    "13_companions.json",
    "17_instances.json",
    "20_events.json",
    "22_side_systems.json",
    "23_tutorial.json",
    "24_story.json",
    "25_townsfolk.json",
    "26_world_economy.json",
]


def km_dist(a, b):
    return math.hypot((a[0] - b[0]) * 110.6, (a[1] - b[1]) * 88.0)


def px_dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def scene_bg_for_node(node):
    nid = node["id"]
    if (ROOT / "assets" / "scenes" / "nodes" / f"{nid}.png").exists():
        return f"res://assets/scenes/nodes/{nid}.png"
    ntype = node.get("type", "scenic")
    if (ROOT / "assets" / "scenes" / f"{ntype}.png").exists():
        return f"res://assets/scenes/{ntype}.png"
    return "res://assets/scenes/scenic.png"


def main():
    if not CFG_PATH.exists():
        sys.exit(f"[phase_d_world] 설정 없음: {CFG_PATH}")
    cfg = json.loads(CFG_PATH.read_text(encoding="utf-8"))
    ov = load("00_overview.json")
    reg_doc = load("regions.json")
    nodes = reg_doc["nodes"]
    by_id = {n["id"]: n for n in nodes}

    # 보호 노드 집합 (테스트 19개 + 원거리 독립 화이트리스트 + 지역 hub + 감영 capital + 뱃길 양단)
    protected = set(cfg.get("protected_nodes", []))
    for r in reg_doc["regions"]:
        protected.add(r["hub"])
    for pv in ov.get("provinces", []):
        protected.add(pv["capital"])
    for sr in reg_doc.get("sea_routes", []):
        protected.add(sr["a"])
        protected.add(sr["b"])

    her_doc = load("01_heritage.json")
    her_by_id = {h["id"]: h for h in her_doc["heritage"]}
    her_by_node = defaultdict(list)
    for h in her_doc["heritage"]:
        her_by_node[h["node"]].append(h)

    # 1. 리매핑 테이블 구성 (explicit_merges + auto_absorb_rules)
    remap = {}        # old_id -> target_id
    merge_meta = {}   # old_id -> {"mode": "merge"|"landmark", "landmark_id": str|None}

    for old_id, spec in cfg.get("explicit_merges", {}).items():
        if old_id not in by_id:
            continue
        tgt = spec["target"]
        if tgt not in by_id:
            sys.exit(f"[phase_d_world] explicit_merges 대상 없음: {old_id} -> {tgt}")
        remap[old_id] = tgt
        merge_meta[old_id] = {"mode": spec.get("mode", "merge"), "landmark_id": spec.get("landmark_id")}

    rules = cfg.get("auto_absorb_rules", {})
    mini_types = set(rules.get("mini_types", ["scenic", "stupa", "shrine", "tomb", "ruin", "seowon"]))
    temple_km = float(rules.get("temple_sub_km", 3.0))
    city_km = float(rules.get("city_absorb_km", 5.0))

    # 도시·사찰 후보군
    by_reg = defaultdict(list)
    for n in nodes:
        by_reg[n["region"]].append(n)

    for n in nodes:
        nid = n["id"]
        if nid in remap or nid in protected or n["type"] not in mini_types:
            continue
        geo = n.get("geo")
        if not geo:
            continue
        # ① 사찰/산성/서원 3km 이내 병합
        best_t, best_td = None, 1e9
        for cand in by_reg[n["region"]]:
            cid = cand["id"]
            if cid == nid or cid in remap or not cand.get("geo"):
                continue
            is_temple_host = (
                (cand["type"] in ("temple", "fort", "seowon") and cand.get("source") != "heritage450")
                or (cand["type"] == "temple" and n["type"] != "temple")
            )
            if not is_temple_host:
                continue
            d = km_dist(geo, cand["geo"])
            if d < best_td:
                best_td, best_t = d, cand
        if best_t and best_td < temple_km:
            remap[nid] = best_t["id"]
            merge_meta[nid] = {"mode": "merge", "landmark_id": None}
            continue

        # ② 도시/마을 5km 이내 → 특별 명소(monument)로 흡수
        best_s, best_sd = None, 1e9
        for cand in by_reg[n["region"]]:
            cid = cand["id"]
            if cid in remap or cand["type"] not in ("city", "town") or not cand.get("geo"):
                continue
            d = km_dist(geo, cand["geo"])
            if d < best_sd:
                best_sd, best_s = d, cand
        if best_s and best_sd < city_km:
            remap[nid] = best_s["id"]
            merge_meta[nid] = {"mode": "landmark", "landmark_id": None}

    # 이행적(transitive) 체인 해소
    def resolve(nid):
        seen = set()
        cur = nid
        while cur in remap and cur not in seen:
            seen.add(cur)
            cur = remap[cur]
        return cur

    remap = {k: resolve(v) for k, v in remap.items() if resolve(v) != k}

    # 2. 특별 건물 & 흡수 유산(landmarks) 구축
    landmarks_by_node = defaultdict(list)
    landmark_by_id = {}

    for sl in cfg.get("special_landmarks", []):
        node_id = resolve(sl["node"])
        entry = {
            "id": sl["id"],
            "name": sl["name"],
            "archetype": sl["archetype"],
            "unlock": dict(sl.get("unlock", {"type": "always"})),
            "desc": sl.get("desc", ""),
            "illust": sl.get("illust", "res://assets/scenes/scenic.png"),
            "cutscene": list(sl.get("cutscene", [])),
            "heritage_ids": list(sl.get("heritage_ids", [])),
            "source_nodes": [],
        }
        landmarks_by_node[node_id].append(entry)
        landmark_by_id[entry["id"]] = entry

    absorbed_her_ids = set()
    for old_id, tgt_id in remap.items():
        meta = merge_meta.get(old_id, {"mode": "merge", "landmark_id": None})
        if meta["mode"] != "landmark":
            continue
        old = by_id[old_id]
        hids = [h["id"] for h in her_by_node.get(old_id, [])]
        absorbed_her_ids.update(hids)
        lm_id = meta.get("landmark_id")
        if lm_id and lm_id in landmark_by_id:
            lm = landmark_by_id[lm_id]
            for hid in hids:
                if hid not in lm["heritage_ids"]:
                    lm["heritage_ids"].append(hid)
            lm["source_nodes"].append(old_id)
            if old.get("hidden") and lm["unlock"].get("type") == "rumor" and not lm.get("clue"):
                clue = old.get("discover", {}).get("clue")
                if clue:
                    lm["clue"] = clue
            if (ROOT / "assets" / "scenes" / "nodes" / f"{old_id}.png").exists():
                lm["illust"] = f"res://assets/scenes/nodes/{old_id}.png"
            continue

        gen_id = "lm_" + old_id.lower().removeprefix("nd_")
        if gen_id in landmark_by_id:
            lm = landmark_by_id[gen_id]
            for hid in hids:
                if hid not in lm["heritage_ids"]:
                    lm["heritage_ids"].append(hid)
            lm["source_nodes"].append(old_id)
            continue

        # 흡수된 도시/마을 명소 → monument 아키타입
        h_desc = ""
        if hids and her_by_id.get(hids[0], {}).get("desc"):
            h_desc = her_by_id[hids[0]]["desc"]
        elif old.get("note"):
            h_desc = old["note"]
        else:
            h_desc = f"{by_id[tgt_id]['name']} 일대에 자리한 유서 깊은 명소."
        unlock = {"type": "rumor"} if old.get("hidden", False) else {"type": "always"}
        if old.get("discover", {}).get("sa", 0) >= 3:
            unlock["sa"] = int(old["discover"]["sa"])
        cut = [
            {"who": "narration", "text": f"{old['name']}에 발을 들이자 오랜 세월이 빚어낸 고장의 정취가 한눈에 들어옵니다."}
        ]
        if hids:
            hnames = ", ".join(her_by_id[x]["name"] for x in hids[:2] if x in her_by_id)
            cut.append({"who": "narration", "text": f"이곳에는 [{hnames}] 유산의 자취가 고스란히 남아 있어 답사할 수 있습니다."})
        entry = {
            "id": gen_id,
            "name": old["name"],
            "archetype": "monument",
            "unlock": unlock,
            "desc": h_desc,
            "illust": scene_bg_for_node(old),
            "cutscene": cut,
            "heritage_ids": hids,
            "source_nodes": [old_id],
        }
        if old.get("discover", {}).get("clue"):
            entry["clue"] = old["discover"]["clue"]
        landmarks_by_node[tgt_id].append(entry)
        landmark_by_id[gen_id] = entry

    # 3. 노드 리스트 재구성 및 시설 밸런스 적용
    kept_nodes = [n for n in nodes if n["id"] not in remap]
    kept_by_id = {n["id"]: n for n in kept_nodes}

    fb = cfg.get("facility_balance", {})
    for nid, adds in fb.get("add", {}).items():
        nid = resolve(nid)
        if nid in kept_by_id:
            cur = set(kept_by_id[nid].get("facilities", []))
            cur.update(adds)
            kept_by_id[nid]["facilities"] = sorted(cur)
    for nid, rems in fb.get("remove", {}).items():
        nid = resolve(nid)
        if nid in kept_by_id:
            kept_by_id[nid]["facilities"] = sorted(
                f for f in kept_by_id[nid].get("facilities", []) if f not in set(rems)
            )
    add_if_type = fb.get("add_if_type", {})
    for n in kept_nodes:
        if n["type"] in add_if_type:
            cur = set(n.get("facilities", []))
            cur.update(add_if_type[n["type"]])
            n["facilities"] = sorted(cur)

    # landmarks 부착 (재실행 멱등성: 이미 생성된 명소·heritage_ids 보존)
    for n in kept_nodes:
        existing_lms = {lm["id"]: lm for lm in n.get("landmarks", []) if lm.get("id")}
        lms = list(landmarks_by_node.get(n["id"], []))
        seen_lm = {lm["id"]: lm for lm in lms}
        for lmid, old_lm in existing_lms.items():
            if lmid in seen_lm:
                cur_lm = seen_lm[lmid]
                for hid in old_lm.get("heritage_ids", []):
                    if hid not in cur_lm.setdefault("heritage_ids", []):
                        cur_lm["heritage_ids"].append(hid)
                for sn in old_lm.get("source_nodes", []):
                    if sn not in cur_lm.setdefault("source_nodes", []):
                        cur_lm["source_nodes"].append(sn)
            else:
                lms.append(old_lm)
        if lms:
            for lm in lms:
                if not lm.get("source_nodes"):
                    lm.pop("source_nodes", None)
                if not lm.get("heritage_ids"):
                    lm.pop("heritage_ids", None)
            n["landmarks"] = lms

    # 4. 간선(edges / border_links / sea_routes) 축약 + 연결성 복구
    def remap_edges(edge_list, keep_kind=True):
        out = []
        seen = set()
        for e in edge_list:
            a = resolve(e["a"])
            b = resolve(e["b"])
            if a == b or a not in kept_by_id or b not in kept_by_id:
                continue
            key = (min(a, b), max(a, b), e.get("kind", "") if keep_kind else "")
            if key in seen:
                continue
            seen.add(key)
            ne = dict(e)
            ne["a"], ne["b"] = a, b
            # 동일 권역 축약 간선은 실제 px 거리 기준으로 리 수 재보정
            if ne.get("li", 0) > 0 and ne.get("terrain") != "water":
                dpx = px_dist(kept_by_id[a]["pos"], kept_by_id[b]["pos"])
                ne["li"] = max(2.0, round(dpx / float(reg_doc.get("px_per_li", 20.0)), 1))
            out.append(ne)
        return out

    reg_doc["nodes"] = kept_nodes
    reg_doc["edges"] = remap_edges(reg_doc.get("edges", []))
    reg_doc["border_links"] = remap_edges(reg_doc.get("border_links", []))
    sea_in = list(reg_doc.get("sea_routes", []))
    existing_sea = {(min(resolve(s["a"]), resolve(s["b"])), max(resolve(s["a"]), resolve(s["b"]))) for s in sea_in}
    for sr in fb.get("sea_routes_add", []):
        k = (min(sr["a"], sr["b"]), max(sr["a"], sr["b"]))
        if k not in existing_sea and sr["a"] in kept_by_id and sr["b"] in kept_by_id:
            sea_in.append(sr)
            existing_sea.add(k)
    reg_doc["sea_routes"] = remap_edges(sea_in)

    # 그래프 연결성 BFS — 고립 컴포넌트 발생 시 같은 권역 가장 가까운 노드에 연결
    def check_connected():
        g = defaultdict(set)
        for e in reg_doc["edges"] + reg_doc["border_links"] + reg_doc["sea_routes"]:
            g[e["a"]].add(e["b"])
            g[e["b"]].add(e["a"])
        start = kept_nodes[0]["id"]
        vis, q = {start}, deque([start])
        while q:
            u = q.popleft()
            for v in g[u]:
                if v not in vis:
                    vis.add(v)
                    q.append(v)
        return vis

    vis = check_connected()
    reconnected = 0
    while len(vis) < len(kept_nodes):
        iso_nodes = [n for n in kept_nodes if n["id"] not in vis]
        comp_node = iso_nodes[0]
        # vis 중 같은 권역 가장 가까운 노드 연결
        same_reg_vis = [kept_by_id[vid] for vid in vis if kept_by_id[vid]["region"] == comp_node["region"]]
        pool = same_reg_vis if same_reg_vis else [kept_by_id[vid] for vid in vis]
        best_v = min(pool, key=lambda x: px_dist(comp_node["pos"], x["pos"]))
        dpx = px_dist(comp_node["pos"], best_v["pos"])
        reg_doc["edges"].append({
            "a": comp_node["id"],
            "b": best_v["id"],
            "li": max(2.0, round(dpx / float(reg_doc.get("px_per_li", 20.0)), 1)),
            "terrain": "road",
            "kind": "road",
        })
        reconnected += 1
        vis = check_connected()

    # 5. 전체 data/*.json 노드 ID 치환 + heritage/heritage_ids 재동기화 + 동선 복구
    def deep_remap(obj):
        if isinstance(obj, str):
            return remap.get(obj, obj)
        if isinstance(obj, list):
            return [deep_remap(x) for x in obj]
        if isinstance(obj, dict):
            return {k: deep_remap(v) for k, v in obj.items()}
        return obj

    loaded_docs = {}
    for fn in DATA_FILES_WITH_NODES:
        p = DATA / fn
        if not p.exists():
            continue
        doc = load(fn)
        loaded_docs[fn] = deep_remap(doc)

    # heritage / heritage_ids 를 01_heritage.json 기준으로 완전 동기화
    new_her_by_node = defaultdict(list)
    for h in loaded_docs["01_heritage.json"]["heritage"]:
        new_her_by_node[h["node"]].append(h["id"])
    for n in kept_nodes:
        n.pop("heritage", None)
        n.pop("heritage_ids", None)
        hids = new_her_by_node.get(n["id"], [])
        if len(hids) == 1:
            n["heritage"] = hids[0]
        elif len(hids) > 1:
            n["heritage_ids"] = sorted(hids)

    # 동선 충돌/중복/최소 길이 자동 복구 도우미
    adj_reg = {r["id"]: set(r["adjacent"]) for r in reg_doc["regions"]}
    sea_adj = defaultdict(set)
    for s in reg_doc["sea_routes"]:
        ra, rb = kept_by_id[s["a"]]["region"], kept_by_id[s["b"]]["region"]
        if ra != rb:
            sea_adj[ra].add(rb)
            sea_adj[rb].add(ra)

    # 권역별 보조 노드 우선순위(시/읍/역/사찰 중 hidden=False 우선)
    helpers_by_reg = defaultdict(list)
    for n in kept_nodes:
        if n["type"] in ("city", "town", "station", "temple", "fort"):
            helpers_by_reg[n["region"]].append(n["id"])

    def region_of_token(tok):
        if tok in kept_by_id:
            return kept_by_id[tok]["region"]
        if tok in her_by_id:
            return her_by_id[tok]["region"]
        return None

    route_repairs = []

    def repair_quest_route(qid, rt, tier, rules_key="route_rules", has_her_end=False):
        rule = ov[rules_key][str(tier)]
        n0, n1 = rule["nodes"]
        scope = rule["scope"]
        orig = list(rt)
        # 순서 보존 중복 제거
        dedup = []
        for x in rt:
            if x not in dedup:
                dedup.append(x)
        # 마지막이 유산이어야 하면 유지
        end_her = None
        if has_her_end and dedup and dedup[-1] in her_by_id:
            end_her = dedup[-1]

        # 허용 권역 집합
        cur_regs = [region_of_token(x) for x in dedup if region_of_token(x)]
        base_reg = cur_regs[0] if cur_regs else kept_nodes[0]["region"]
        while len(dedup) < n0:
            # candidate pool in allowed regions
            if scope == "same_region":
                cand_regs = [base_reg]
            elif scope == "adjacent":
                cand_regs = list({base_reg} | adj_reg.get(base_reg, set()) | sea_adj.get(base_reg, set()))
            else:
                cand_regs = list(adj_reg.keys())
            added = False
            # If adjacent/nationwide and needs more regions, pick neighbor region first
            if scope in ("adjacent", "nationwide"):
                r_min = rule.get("regions", [1, 17])[0]
                if len(set(region_of_token(x) for x in dedup)) < r_min:
                    cand_regs = [r for r in cand_regs if r not in set(region_of_token(x) for x in dedup)] or cand_regs
            for cr in cand_regs:
                for h_nid in helpers_by_reg.get(cr, []):
                    if h_nid not in dedup:
                        if end_her:
                            dedup.insert(-1, h_nid)
                        else:
                            dedup.append(h_nid)
                        added = True
                        break
                if added:
                    break
            if not added:
                break
        if len(dedup) > n1:
            if end_her:
                dedup = dedup[: n1 - 1] + [end_her]
            else:
                dedup = dedup[:n1]
        if dedup != orig:
            route_repairs.append((qid, orig, dedup))
        return dedup

    # (a) 02_equipment / 07_mounts quest routes
    for fn, key, prefix in (("02_equipment.json", "items", "q_"), ("07_mounts.json", "mounts", "q_")):
        for row in loaded_docs[fn][key]:
            acq = row.get("acquire", {})
            if acq.get("type") == "quest":
                acq["route"] = repair_quest_route(prefix + row["id"], acq["route"], row["tier"])

    # (b) 13_companions recruit & promotion
    for c in loaded_docs["13_companions.json"]["companions"]:
        rec = c.get("recruit", {})
        if rec.get("route"):
            rec["route"] = repair_quest_route("q_" + c["id"], rec["route"], c["tier"])
        for pq in c.get("promotion", []):
            pq["route"] = repair_quest_route(pq["id"], pq["route"], pq["tier"])
            pq["trigger_node"] = pq["route"][0]

    # (c) 17_instances
    for inst in loaded_docs["17_instances.json"]["instances"]:
        inst["route"] = repair_quest_route("q_" + inst["id"], inst["route"], inst["tier"])

    # (d) 24_story.json quests & narratives step count sync
    story = loaded_docs["24_story.json"]
    qroutes_len = {}
    for fn, key in (("02_equipment.json", "items"), ("07_mounts.json", "mounts")):
        for row in loaded_docs[fn][key]:
            if row.get("acquire", {}).get("type") == "quest":
                qroutes_len["q_" + row["id"]] = len(row["acquire"]["route"])
    for c in loaded_docs["13_companions.json"]["companions"]:
        if c.get("recruit", {}).get("route"):
            qroutes_len["q_" + c["id"]] = len(c["recruit"]["route"])
        for pq in c.get("promotion", []):
            qroutes_len[pq["id"]] = len(pq["route"])
    for inst in loaded_docs["17_instances.json"]["instances"]:
        qroutes_len["q_" + inst["id"]] = len(inst["route"])

    for q in story.get("quests", []):
        has_her = "heritage_unlock" in q.get("reward", {})
        q["route"] = repair_quest_route(q["id"], q["route"], q["tier"], q.get("rules", "route_rules"), has_her_end=has_her)
        qroutes_len[q["id"]] = len(q["route"])

    for qid, rlen in qroutes_len.items():
        narr = story.get("narratives", {}).get("quest:" + qid)
        if not narr:
            continue
        steps = narr.get("steps", [])
        if len(steps) > rlen:
            narr["steps"] = steps[:rlen]
        elif len(steps) < rlen and steps:
            while len(steps) < rlen:
                steps.append(dict(steps[-1]))
            narr["steps"] = steps

    # (e) 20_events.json events & main_scenarios stage route check + city_events 추가
    ev_doc = loaded_docs["20_events.json"]

    def repair_event_stages(eid, stages, tier, free=False):
        if free or not stages:
            return
        # validate_data.py L486: 연속 중복만 축약한 결과가 route_rules 에 맞아야 함
        compressed = [s["node"] for i, s in enumerate(stages) if i == 0 or stages[i - 1]["node"] != s["node"]]
        rule = ov["route_rules"][str(tier)]
        n0, n1 = rule["nodes"]
        scope = rule["scope"]
        regs = []
        for x in compressed:
            rg = region_of_token(x)
            if rg and rg not in regs:
                regs.append(rg)
        # 길이가 부족하면(원래 서로 다르던 두 노드가 합쳐져 1개가 된 경우) 같은 권역 helper 노드를 마지막 앞 또는 끝에 talk stage로 추가하거나 마지막 stage 노드 교체 검토
        if len(compressed) < n0:
            base_reg = regs[0] if regs else kept_nodes[0]["region"]
            # 기존 stage 중 중복된 마지막 stage를 인접 보조 노드로 옮기거나 전환 stage 삽입
            helper = next((h for h in helpers_by_reg.get(base_reg, []) if h not in compressed), None)
            if helper:
                stages.append({
                    "node": helper,
                    "action": "talk",
                    "who": stages[-1].get("who", "npc:official:아전"),
                    "text": f"{kept_by_id[helper]['name']} 방면의 전말을 마저 확인하고 갈무리합니다.",
                })
                route_repairs.append((eid, compressed, compressed + [helper]))
        elif len(compressed) > n1:
            # 드물게 초과 시 경고 기록
            route_repairs.append((eid + ":OVER", compressed, compressed))
        elif scope == "adjacent":
            r0, r1 = rule["regions"]
            if len(regs) < r0:
                base_reg = regs[0]
                nb_reg = next((r for r in adj_reg.get(base_reg, set()) if helpers_by_reg.get(r)), None)
                if nb_reg:
                    helper = helpers_by_reg[nb_reg][0]
                    stages.append({
                        "node": helper,
                        "action": "talk",
                        "who": stages[-1].get("who", "npc:traveler:길손"),
                        "text": f"{kept_by_id[helper]['name']}까지 기별을 전하며 여정을 잇습니다.",
                    })
                    route_repairs.append((eid + ":ADJ", compressed, compressed + [helper]))

    existing_ev_ids = {ev["id"] for ev in ev_doc.get("events", [])}
    for ce in cfg.get("city_events", []):
        if ce["id"] not in existing_ev_ids:
            ev_doc["events"].append(ce)
            existing_ev_ids.add(ce["id"])

    for ev in ev_doc.get("events", []):
        repair_event_stages(ev["id"], ev["stages"], ev["tier"], ev.get("route_free", False))
    for mn in ev_doc.get("main_scenarios", []):
        for ch in mn.get("chapters", []):
            repair_event_stages(f"{mn['id']}_ch{ch['chapter']}", ch["stages"], ch["tier"], ch.get("route_free", False))

    # 6. 저장
    save("regions.json", reg_doc)
    for fn, doc in loaded_docs.items():
        save(fn, doc)

    n_merges = sum(1 for v in merge_meta.values() if v["mode"] == "merge")
    n_absorbed = sum(1 for v in merge_meta.values() if v["mode"] == "landmark")
    total_lms = sum(len(n.get("landmarks", [])) for n in kept_nodes)
    print(
        f"[phase_d_world] 노드 {len(nodes)} → {len(kept_nodes)}개 "
        f"(통합삭제 {n_merges} · 명소흡수 {n_absorbed} · 재연결 {reconnected}) · "
        f"특별건물/명소 {total_lms}개 · 대도시 이벤트 +{len(cfg.get('city_events', []))}편 · "
        f"동선 보정 {len(route_repairs)}건"
    )
    for rid, before, after in route_repairs[:30]:
        print(f"  [보정] {rid}: {before} -> {after}")
    if len(route_repairs) > 30:
        print(f"  ... 외 {len(route_repairs) - 30}건")


if __name__ == "__main__":
    main()
