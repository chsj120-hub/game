#!/usr/bin/env python3
"""Phase Q: 퀘스트 중복 대청소 · 54선 정제 편입 · 권역3/전국6 제한 · 소문/지식/명소 게이트 · 보상/랭크 정비 ·
8대 지식(예 신설) · 학식 5랭크 패시브 · 농5 식량절약 · 모작 대장간 전용화.

모든 data/*.json 변경을 멱등하게 적용한다.
"""
import hashlib
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import DATA, ROOT, SRC, load, save  # noqa: E402

ABSORBED_NODE_MAP = {
    "ND_06_STUPA_BUYEOJEONGRIMSAJIOCHEUNGSEOKTAP": ("ND_06_TOWN_BUYEO", None),
    "ND_08_SCENIC_SUNCHEONSEONAMSASEUNGSEONGYO": ("ND_08_TEMPLE_JOGYESANSEONAMSA", None),
    "ND_09_SHRINE_ANDONGHAHOETALMITBYEONGSANTAL": ("ND_09_CITY_ANDONGDAEDOHOBU", None),
    "ND_10_RUIN_TONGYEONG12GONGBANGYETTEO": ("ND_10_FORT_TONGYEONGTONGJEYEONG", None),
    "ND_11_SHRINE_BONGSANTALCHUMSEONGHWANGDANG": ("ND_11_CITY_BONGSANGUN", None),
    "ND_14_FORT_UIJUJEONGGUNYEONG": ("ND_14_CITY_UIJUMOK", None),
}

INTEGRATED_LORE_MAP = {
    "q_lore_002": "q_lore_001",
    "q_lore_n082": "q_lore_001",
    "q_lore_n042": "q_lore_063",
    "q_lore_n044": "q_lore_063",
    "q_lore_n105": "q_lore_122",
    "q_lore_n123": "q_lore_n125",
    "q_lore_n164": "q_lore_n165",
    "q_lore_n166": "q_lore_n165",
    "q_lore_n327": "q_lore_n326",
}

CITY_EVENT_REWARDS = {
    "ev_city_hanyang_palace_order": {"item": "item_exorcism_talisman", "knowledge_xp": {"yu": 35, "sa": 25}},
    "ev_city_hanyang_gyujanggak_map": {"item": "mat_mulberry", "knowledge_xp": {"sa": 40, "yu": 25}},
    "ev_city_hanyang_yukuijeon": {"item": "sp_hanyang_tarak", "knowledge_xp": {"sang": 40}},
    "ev_city_gyeongju_tomb_raiders": {"item": "item_caltrops", "knowledge_xp": {"sa": 35, "gong": 20}},
    "ev_city_gyeongju_cheomseongdae": {"item": "item_scent_pouch", "knowledge_xp": {"seon": 35, "sa": 25}},
    "ev_city_pyeongyang_bubyeokru": {"item": "sp_pyeongyang_chilgi", "knowledge_xp": {"ye": 40, "sa": 20}},
    "ev_city_pyeongyang_merchants": {"item": "sp_pyeongyang_nokdu", "knowledge_xp": {"sang": 40}},
    "ev_city_jeonju_wanpanbon": {"item": "sp_jeonju_hanji", "knowledge_xp": {"ye": 35, "gong": 25}},
    "ev_city_jeonju_gyeonggijeon": {"item": "item_caravan_pack", "knowledge_xp": {"yu": 35, "sa": 25}},
    "ev_city_gaeseong_songsang": {"item": "sp_gaeseong_insam", "knowledge_xp": {"sang": 45}},
    "ev_city_dongrae_waegwan": {"item": "sp_namhae_yuja", "knowledge_xp": {"sang": 35, "gong": 20}},
    "ev_city_andong_dosan": {"item": "sp_andong_po", "knowledge_xp": {"yu": 45}},
    "ev_city_gangneung_ojukheon": {"item": "sp_uljin_daege", "knowledge_xp": {"ye": 40, "yu": 20}},
    "ev_city_gwangju_mudeung": {"item": "sp_damyang_bamboo", "knowledge_xp": {"yu": 30, "sa": 25}},
    "ev_city_chuncheon_soyang": {"item": "sp_chuncheon_jat", "knowledge_xp": {"nong": 30, "ye": 25}},
    "ev_city_sangju_persimmon": {"item": "sp_sangju_gotgam", "knowledge_xp": {"sang": 30, "nong": 25}},
}

KEEP_UNLOCKED_LORE = {"q_lore_sanbang_vein", "q_lore_jeju_dragon"}


def upsert_rows(rows, additions):
    by_id = {r["id"]: i for i, r in enumerate(rows)}
    added = 0
    for item in additions:
        rid = item["id"]
        if rid in by_id:
            rows[by_id[rid]] = dict(item)
        else:
            rows.append(dict(item))
            by_id[rid] = len(rows) - 1
            added += 1
    return added


def stable_roll(seed_str, mod=10):
    return int(hashlib.md5(seed_str.encode("utf-8")).hexdigest()[:8], 16) % mod


VALID_NPC_ROLES = {
    "official", "monk", "elder", "soldier", "merchant",
    "shaman", "scholar", "fisher", "innkeeper", "traveler", "storyteller",
}


def clean_line(ln, node_names):
    who = str(ln.get("who", "narration"))
    if who.startswith("npc:"):
        parts = who.split(":", 2)
        if len(parts) == 3:
            role, nm = parts[1], parts[2]
            if role == "artisan":
                role = "merchant"
            elif role not in VALID_NPC_ROLES:
                role = "elder"
            who = f"npc:{role}:{nm}"
    text = str(ln.get("text", "")).strip()
    for nid, nm in node_names.items():
        if nid in text:
            text = text.replace(nid, nm)
    text = re.sub(r"ND_\d{2}_[A-Z0-9_]+", "근처 고을", text)
    return {"who": who, "text": text}


def main():
    pack_path = SRC / "quest_pack_54_v2.json"
    if not pack_path.exists():
        sys.exit(f"[phase_q_quests] 54선 원본 없음: {pack_path}")

    pack = json.loads(pack_path.read_text(encoding="utf-8"))
    pd_cfg = json.loads((SRC / "phase_d_world.json").read_text(encoding="utf-8"))
    explicit_merges = pd_cfg.get("explicit_merges", {})

    ov = load("00_overview.json")
    reg_doc = load("regions.json")
    nodes = {n["id"]: n for n in reg_doc["nodes"]}
    node_names = {n["id"]: n["name"] for n in reg_doc["nodes"]}
    lm_ids = {lm["id"] for n in reg_doc["nodes"] for lm in n.get("landmarks", [])}
    nodes_by_reg = defaultdict(list)
    for n in reg_doc["nodes"]:
        if not n.get("hidden"):
            nodes_by_reg[n["region"]].append(n["id"])

    ck = load("19_classes_knowledge.json")
    her_doc = load("01_heritage.json")
    her_by_id = {h["id"]: h for h in her_doc["heritage"]}
    fd_doc = load("04_food_staples.json")
    hb_doc = load("10_herbs.json")
    mt_doc = load("05_materials.json")
    mj_doc = load("16_mojak_gear.json")
    ev_doc = load("20_events.json")
    st_doc = load("24_story.json")

    # ------------------------------------------------------------
    # A. 00_overview.json: 제한 · 동선 규칙 · 배율 · 서점 가격 · 지식 상한
    # ------------------------------------------------------------
    ov["quest_limits"] = {
        "per_region": 3,
        "global": 6,
        "exempt_types": ["hero_mandatory", "post_ending", "intro"],
        "rumor_chance_inn": 0.65,
        "rumor_chance_field": 0.35,
        "rumor_per_knowledge": 0.05,
    }
    ov["side_quest_rules"] = {
        "1": {"nodes": [2, 3], "scope": "adjacent", "regions": [1, 2]},
        "2": {"nodes": [2, 3], "scope": "adjacent", "regions": [1, 2]},
        "3": {"nodes": [2, 4], "scope": "adjacent", "regions": [1, 3]},
    }
    qtm = ov.setdefault("economy", {}).setdefault("quest_type_mult", {})
    qtm.update({
        "lore": {"rep": 0.30, "money": 0.0},
        "folktale": {"rep": 0.50, "money": 0.35},
        "folktale_comedy": {"rep": 0.50, "money": 0.35},
        "folktale_warm": {"rep": 0.50, "money": 0.35},
        "lore_comedy": {"rep": 0.50, "money": 0.35},
        "recipe_comedy": {"rep": 0.50, "money": 0.35},
        "idiom_quest": {"rep": 0.45, "money": 0.30},
        "trade_story": {"rep": 0.50, "money": 0.15},
        "trade_comedy": {"rep": 0.50, "money": 0.15},
        "intro": {"rep": 0.40, "money": 0.20},
        "hero_mandatory": {"rep": 1.50, "money": 0.0},
        "post_ending": {"rep": 2.50, "money": 0.0},
    })
    fac = ov.setdefault("facilities", {})
    fac.setdefault("bookstore", {})["knowledge_book_price"] = {"base": 120, "growth": 1.7}
    fac["knowledge_caps"] = {"bookstore_max_rank": 5, "facility_max_rank": 7}

    # ------------------------------------------------------------
    # B. 19_classes_knowledge.json: 8대 지식(예 ye 신설) · pas_nong · 학식 5랭크 패시브
    # ------------------------------------------------------------
    kn = ck.setdefault("knowledge", {})
    if "ye" not in kn.get("life", []):
        kn["life"].append("ye")
    kn.setdefault("names", {})["ye"] = "예(예술·풍류)"
    xs = kn.setdefault("xp_sources", {})
    xs.update({
        "bookstore_read": 120,
        "craft_gong": 18,
        "cook_nong": 18,
        "herbal_nong": 18,
        "gather_nong": 14,
        "hunt_nong": 12,
        "search_sa": 6,
        "hyanggyo_yu": 45,
        "hyanggyo_sa": 20,
        "camp_meditate_seon": 25,
        "camp_perform_ye": 28,
        "camp_tinker_gong": 16,
        "shrine_seon": 45,
    })
    ck.setdefault("life_effects", {})["ye"] = {
        "camp_bond_pct": 0.10,
        "camp_fatigue": 2,
        "heritage_rep_pct": 0.01,
    }
    passives_new = {
        "pas_nong": {
            "id": "pas_nong",
            "name": "농자천하지대본",
            "req": {"nong": 5},
            "effects": {
                "camp_food_save_chance": 0.50,
                "camp_satiety_bonus": 0.35,
                "gather_double_chance": 0.20,
            },
        },
        "pas_ye": {
            "id": "pas_ye",
            "name": "풍류명인",
            "req": {"ye": 5},
            "effects": {"camp_perform_buff": True, "inn_discount": 0.20},
        },
        "pas_yu": {
            "id": "pas_yu",
            "name": "경세제민",
            "req": {"yu": 5},
            "effects": {"gwana_rep_mult": 0.10, "damage_vs": {"human": 0.08}, "persuade_bonus": 0.15},
        },
        "pas_bul": {
            "id": "pas_bul",
            "name": "자비광명",
            "req": {"bul": 5},
            "effects": {"heal_bonus": 0.15, "damage_vs": {"ghost": 0.10}},
        },
        "pas_seon": {
            "id": "pas_seon",
            "name": "청풍도골",
            "req": {"seon": 5},
            "effects": {"damage_vs": {"yokai": 0.10, "dragon": 0.10}, "res_all": 0.12},
        },
    }
    fp = ck.setdefault("four_passives", [])
    fp_by_id = {p["id"]: i for i, p in enumerate(fp)}
    for pid, pobj in passives_new.items():
        if pid in fp_by_id:
            fp[fp_by_id[pid]] = pobj
        else:
            fp.append(pobj)

    # ------------------------------------------------------------
    # C. 16_mojak_gear.json: 모작 야외 단조 제거 → 대장간 전용
    # ------------------------------------------------------------
    mj_doc["_schema"] = "16_고유제작_전투장착[모작] 24종. 유·불·선 × 4부위 × 4·5등급. 원본 스탯의 70~80%. 대장간(forge)에서 단조. 레시피 해금: 원본 장비 상점 매각 시 또는 1단계 이상 진행 후 포기/패배 시."
    for m in mj_doc.get("mojak", []):
        m["craft_anywhere"] = False
        m["facility"] = "forge"

    # ------------------------------------------------------------
    # D. 밸런스 무해 풍미 소모품 5종(flv_*) 추가
    # ------------------------------------------------------------
    cat_map = {c["flavor_id"]: c for c in pack.get("flavor_consumables_catalog", [])}
    upsert_rows(fd_doc["foods"], [
        {
            "id": "flv_josamosa_acorn_pack",
            "name": cat_map["flv_josamosa_acorn_pack"]["flavor_name"],
            "kind": "ration",
            "tier": 1,
            "satiety": 30,
            "weight": 1.0,
            "price": 10,
            "icon_item": "food_rice_mal",
            "desc": cat_map["flv_josamosa_acorn_pack"]["flavor_desc"],
        },
        {
            "id": "flv_yuja_sour_tea_pack",
            "name": cat_map["flv_yuja_sour_tea_pack"]["flavor_name"],
            "kind": "ration",
            "tier": 2,
            "satiety": 25,
            "weight": 0.6,
            "price": 25,
            "icon_item": "food_jocheong",
            "effect": {"heal_pct": 0.12, "fatigue": -15},
            "desc": cat_map["flv_yuja_sour_tea_pack"]["flavor_desc"],
        },
    ])
    upsert_rows(hb_doc["herbs"], [
        {
            "id": "flv_toad_lucky_herb",
            "name": cat_map["flv_toad_lucky_herb"]["flavor_name"],
            "tier": 1,
            "source": "quest",
            "regions": ["*"],
            "price": 18,
            "weight": 0.3,
            "icon_item": "herb_danggwi",
            "desc": cat_map["flv_toad_lucky_herb"]["flavor_desc"],
        }
    ])
    upsert_rows(mt_doc["materials"], [
        {
            "id": "flv_mask_chin_strap_silk",
            "name": cat_map["flv_mask_chin_strap_silk"]["flavor_name"],
            "tier": 2,
            "kind": "textile",
            "weight": 0.3,
            "price": 28,
            "icon_item": "mat_silk_thread",
            "desc": cat_map["flv_mask_chin_strap_silk"]["flavor_desc"],
        },
        {
            "id": "flv_cauldron_lid_iron",
            "name": cat_map["flv_cauldron_lid_iron"]["flavor_name"],
            "tier": 1,
            "kind": "metal",
            "weight": 1.0,
            "price": 16,
            "icon_item": "mat_iron",
            "desc": cat_map["flv_cauldron_lid_iron"]["flavor_desc"],
        },
    ])

    # ------------------------------------------------------------
    # E. 기존 24_story.json 중복 정리 + 보상·지식/소문 게이트
    # ------------------------------------------------------------
    lore_gate = st_doc.setdefault("lore_gate", {})
    narratives = st_doc.setdefault("narratives", {})

    # 1) 설화 중복 제거 (q_folk_15~24 + 신규 각색과 겹치는 base_quest_ref 13건)
    folk_dups = {f"q_folk_{i}_" for i in range(15, 25)}
    folk_replaced = {
        x["base_quest_ref"]
        for x in pack["items"]
        if x.get("record_subtype") == "folktale_oral_adaptation" and str(x.get("base_quest_ref", "")).startswith("q_folk_")
    }
    drop_qids = set(INTEGRATED_LORE_MAP.keys()) | {"q_rcp_her_n024", "q_rcp_her_n032"} | folk_replaced
    for q in st_doc["quests"]:
        if any(q["id"].startswith(p) for p in folk_dups):
            drop_qids.add(q["id"])

    # 통합 전설 secondary_unlock 통합 & lore_gate 리매핑
    for hid, qid in list(lore_gate.items()):
        if qid in INTEGRATED_LORE_MAP:
            lore_gate[hid] = INTEGRATED_LORE_MAP[qid]

    kept_quests = []
    folk_bonus_items = ["food_jocheong", "item_caravan_pack", "food_honey", "item_scent_pouch", "mat_jade", "item_caltrops", "food_matsutake"]
    folk_idx = 0

    for q in st_doc["quests"]:
        qid = q["id"]
        if qid in drop_qids:
            narratives.pop("quest:" + qid, None)
            continue

        # 통합 전설 secondary_unlock 보강
        if qid in INTEGRATED_LORE_MAP.values():
            extra_hers = sorted({hid for hid, tq in lore_gate.items() if tq == qid and hid != q["route"][-1]})
            if extra_hers:
                rw = q.setdefault("reward", {})
                sec = rw.get("secondary_unlock", [])
                if isinstance(sec, str):
                    sec = [sec] if sec else []
                for eh in extra_hers:
                    if eh not in sec:
                        sec.append(eh)
                rw["secondary_unlock"] = sec

        qt = q.get("type", "")
        tier = int(q.get("tier", 1))
        av = q.setdefault("avail", {})
        rw = q.setdefault("reward", {})

        if qt == "lore":
            # 지식 XP 추가 (해금만 하고 끝나는 허무함 해소)
            hid = q["route"][-1]
            fac_k = her_by_id.get(hid, {}).get("faction", "")
            kxp = {"sa": 25}
            if fac_k in ("yu", "bul", "seon"):
                kxp[fac_k] = 20
            rw["knowledge_xp"] = kxp
            if qid not in KEEP_UNLOCKED_LORE:
                av["min_knowledge"] = {"sa": 3 if tier <= 4 else 4}
                if stable_roll(qid) < 6:
                    av["rumor_required"] = True

        elif qt == "recipe":
            av.pop("not_has", None)
            if tier >= 2:
                av["min_knowledge"] = {"gong": tier - 1}
            if stable_roll(qid) < 5:
                av["rumor_required"] = True
            rw["fallback_item"] = "mat_steel" if tier >= 3 else "mat_celadon_clay"
            rw["fallback_knowledge_xp"] = {"gong": 35 + tier * 5}

        elif qt == "folktale":
            av["min_knowledge"] = {"sa": 1}
            av["rumor_required"] = True
            rw["knowledge_xp"] = {"sa": 20, "ye": 15}
            rw["item"] = folk_bonus_items[folk_idx % len(folk_bonus_items)]
            folk_idx += 1

        elif qt == "hero_mandatory":
            if "3장 필수" in q.get("name", ""):
                q["min_rank"] = 3
            else:
                q["min_rank"] = 4
            if "박문수" in q.get("name", ""):
                rw["money"] = 1200 if q["min_rank"] == 3 else 1800
                rw["item"] = "item_scent_pouch" if q["min_rank"] == 3 else "item_caravan_pack"
            elif "전우치" in q.get("name", ""):
                rw["money"] = 1200 if q["min_rank"] == 3 else 1800
                rw["item"] = "item_exorcism_talisman" if q["min_rank"] == 3 else "item_bigyeok"

        kept_quests.append(q)

    # ------------------------------------------------------------
    # F. 54선 정제 편입 (노드 리매핑 · 오타 수정 · 기계 대사 제거 · 게이트 부착)
    # ------------------------------------------------------------
    def remap_node(nid):
        if nid in nodes:
            return nid, None
        if nid in ABSORBED_NODE_MAP:
            return ABSORBED_NODE_MAP[nid]
        if nid in explicit_merges:
            sp = explicit_merges[nid]
            return sp["target"], sp.get("landmark_id")
        return None, None

    t1_first_reg = set()
    added_54 = 0
    for item in pack["items"]:
        qid = item["quest_id"].replace("-", "_")
        if qid == "q_idiom_05_gyeolcho_boeun":
            pass
        name = item["name"]
        name = name.replace("결자해지(解鈴結鈴)", "결자해지(結者解之)").replace("화목제(和睦濟)", "화기애애(和氣靄靄)")
        qt = item["type"]
        tier = int(item.get("tier", 1))
        reg = item["region"]

        # 동선 리매핑 + 중복 제거
        raw_route = item.get("route", [])
        mapped_route = []
        linked_landmarks = []
        for nid in raw_route:
            rn, lid = remap_node(nid)
            if rn and rn in nodes and rn not in mapped_route:
                if tier == 1 and nodes[rn]["region"] != reg:
                    continue
                mapped_route.append(rn)
            if lid and lid in lm_ids and lid not in linked_landmarks:
                linked_landmarks.append(lid)
        if len(mapped_route) < 2:
            for cand in nodes_by_reg.get(reg, []):
                if cand not in mapped_route:
                    mapped_route.append(cand)
                    if len(mapped_route) >= 2:
                        break
        if tier <= 2 and len(mapped_route) > 3:
            mapped_route = [mapped_route[0], mapped_route[1], mapped_route[-1]]

        # 시작 조건 / 지식 / 소문 / 명소 게이트
        av = {"region": mapped_route[0][:6] if mapped_route[0].startswith("ND_") else reg}
        # regions lookup for mapped_route[0]
        av["region"] = nodes[mapped_route[0]]["region"]

        is_starter = (tier == 1 and av["region"] not in t1_first_reg)
        if is_starter:
            t1_first_reg.add(av["region"])
        else:
            if tier >= 2 or stable_roll(qid, 10) < 7:
                av["rumor_required"] = True

        mk = {}
        if not is_starter and tier >= 2:
            if qt == "idiom_quest":
                mk["yu"] = 1 if tier == 2 else 2
            elif qt in ("recipe_comedy",):
                mk["gong"] = 1 if tier == 2 else 2
            elif qt in ("trade_comedy",):
                mk["sang"] = 1 if tier == 2 else 2
            else:
                mk["sa"] = 1 if tier == 2 else 2
        if mk:
            av["min_knowledge"] = mk

        # 보상 정제 (풍미 소모품 + 지식 XP + 엽전)
        src_rw = item.get("reward", {})
        kxp = dict(src_rw.get("knowledge_xp", {}))
        if qt == "idiom_quest" and ("시" in name or "화목" in name or "다홍" in name or "풍류" in name):
            kxp["ye"] = kxp.get("ye", 0) + 20
        elif qt in ("folktale_warm", "recipe_comedy"):
            kxp["ye"] = kxp.get("ye", 0) + 15
        rw = {
            "money": int(src_rw.get("money", 250 * tier)),
            "knowledge_xp": kxp,
        }
        flv = src_rw.get("flavor_consumable", {}).get("flavor_item_id")
        if flv:
            rw["item"] = flv

        qobj = {
            "id": qid,
            "name": name,
            "tier": tier,
            "type": qt,
            "rules": "side_quest_rules",
            "min_rank": int(item.get("min_rank", 1)),
            "route": mapped_route,
            "reward": rw,
            "avail": av,
        }
        if linked_landmarks:
            qobj["unlock_requirements"] = {"landmark_unlocked": linked_landmarks[0]}

        # 서사(narratives): 고유 intro + 단계별 깔끔한 현장 대사 + 고유 outro + 말없는 감사 소품
        story_src = item.get("story", {})
        intro_lines = [clean_line(l, node_names) for l in story_src.get("intro", {}).get("lines", [])]
        outro_lines = [clean_line(l, node_names) for l in story_src.get("outro", {}).get("lines", [])]
        prop = item.get("unspoken_thanks_prop") or {}
        if prop.get("scene_desc"):
            outro_lines.append({"who": "narration", "text": f"{prop['scene_desc']} ({prop.get('item_name', '작은 답례품')})"})

        steps = []
        src_stages = item.get("stages", [])
        for si, snid in enumerate(mapped_route):
            snm = node_names.get(snid, snid)
            st_txt = ""
            if si < len(src_stages):
                st_txt = str(src_stages[si].get("text", "")).strip()
            for r_id, r_nm in node_names.items():
                st_txt = st_txt.replace(r_id, r_nm)
            st_txt = re.sub(r"ND_\d{2}_[A-Z0-9_]+", snm, st_txt)
            if not st_txt or "미니게임" in st_txt or "방해 무리" in st_txt:
                st_txt = f"{snm} 일대를 살피며 사람들의 이야기를 들어 본다."
            steps.append({
                "bg": snid,
                "cast": ["hero", "npc:traveler:고을 길손"],
                "lines": [
                    {"who": "npc:traveler:고을 길손", "text": f"{snm}까지 오셨군요. {st_txt}"},
                    {"who": "hero", "text": f"{snm}에서 단서를 확인했습니다. 계속 나아가 봅시다."},
                ],
            })

        narratives["quest:" + qid] = {
            "status": "edited",
            "title": name,
            "intro": {
                "bg": mapped_route[0],
                "cast": ["hero", "npc:elder:고을 어르신"],
                "lines": intro_lines or [{"who": "hero", "text": f"{name} 의뢰를 살피러 갑니다."}],
            },
            "steps": steps,
            "outro": {
                "bg": mapped_route[-1],
                "cast": ["hero", "npc:elder:고을 어르신"],
                "lines": outro_lines or [{"who": "hero", "text": f"{name}을(를) 무사히 마쳤습니다!"}],
            },
        }
        kept_quests.append(qobj)
        added_54 += 1

    # 기존 동일 ID 54선이 재실행 시 중복되지 않도록 id 기준으로 정리
    dedup_q = {}
    for q in kept_quests:
        dedup_q[q["id"]] = q
    st_doc["quests"] = list(dedup_q.values())

    # ------------------------------------------------------------
    # G. 대도시 이벤트 16편 보상 다양화
    # ------------------------------------------------------------
    for ev in ev_doc.get("events", []):
        eid = ev.get("id", "")
        if eid in CITY_EVENT_REWARDS:
            ev["reward"] = dict(CITY_EVENT_REWARDS[eid])

    save("00_overview.json", ov)
    save("19_classes_knowledge.json", ck)
    save("04_food_staples.json", fd_doc)
    save("10_herbs.json", hb_doc)
    save("05_materials.json", mt_doc)
    save("16_mojak_gear.json", mj_doc)
    save("20_events.json", ev_doc)
    save("24_story.json", st_doc)

    print(f"[phase_q_quests] 정리 제거 {len(drop_qids)}건 · 54선 편입 {added_54}건 → 24_story 총 퀘스트 {len(st_doc['quests'])}건 · 지식 {len(kn['life'])+len(kn['academic'])}종 · 모작 대장간 전용화 완료")


if __name__ == "__main__":
    main()
