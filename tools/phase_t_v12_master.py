#!/usr/bin/env python3
"""Phase T: DAEDONG_GAME_MASTER_UNIFIED_V12.json 통합.

- 신규 퀘스트 59편 편입 (daily_custom 33 · exploration 16 · yasa 10) + 경제 배수 3종 등록
- 기존 활성 퀘스트 37편에 V12 유산·물건 일러스트(ill_heritage_obj_*) 및 illust_sfx 비파괴 반영
  (q_lore_jeju_dragon의 _keep 일러스트 ill_jeju_halla_dragon 보존, outro에 병행)
- 기존 18개 메인/지역 시나리오에 story_narration_mode 메타 및 대사 줄 reaction.illust_sfx 반영
- 6종 ill_craft_* 재활용 일러스트도 intro 하이라이트로 활성화해 총 63종 신규 일러스트 제작 연결
- 멱등 실행 보장
"""
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import DATA, ROOT, SRC, load, save  # noqa: E402

V12_PATH = SRC / "gemini_import" / "2026-12-08" / "DAEDONG_GAME_MASTER_UNIFIED_V12.json"

ABSORBED_NODE_MAP = {
    "ND_06_STUPA_BUYEOJEONGRIMSAJIOCHEUNGSEOKTAP": "ND_06_TOWN_BUYEO",
    "ND_08_SCENIC_SUNCHEONSEONAMSASEUNGSEONGYO": "ND_08_TEMPLE_JOGYESANSEONAMSA",
    "ND_09_SHRINE_ANDONGHAHOETALMITBYEONGSANTAL": "ND_09_CITY_ANDONGDAEDOHOBU",
    "ND_10_RUIN_TONGYEONG12GONGBANGYETTEO": "ND_10_FORT_TONGYEONGTONGJEYEONG",
    "ND_11_SHRINE_BONGSANTALCHUMSEONGHWANGDANG": "ND_11_CITY_BONGSANGUN",
    "ND_14_FORT_UIJUJEONGGUNYEONG": "ND_14_CITY_UIJUMOK",
}

QTYPE_MAP = {
    "daily_custom_quest": "daily_custom",
    "exploration_quest": "exploration",
    "yasa_quest": "yasa",
}

NPC_ROLE_MAP = {
    "villager": "elder",
    "farmer": "elder",
    "artisan": "merchant",
}
VALID_NPC_ROLES = {
    "official", "monk", "elder", "soldier", "merchant",
    "shaman", "scholar", "fisher", "innkeeper", "traveler", "storyteller",
}
EMOTIONS = {"neutral", "warm", "serious", "determined", "surprised", "humorous", "sad", "angry"}
ANIMS = {"nod", "shake_head", "gasp", "strike_pose", "sigh"}
ANIM_MAP = {"smile": "nod", "bow": "nod"}
KNOW_KEYS = {"yu", "bul", "seon", "sa", "gong", "nong", "sang", "ye"}
MINIGAME_MAP = {
    "mg_rhythm": "mg_jeonggan",
    "mg_rubbing": "mg_takbon",
    "mg_heritage_quiz": "mg_history_timeline",
}


def clean_text_nodes(text: str, node_names: dict, fallback_name: str = "근처 고을") -> str:
    s = str(text or "").strip()
    for nid, nm in node_names.items():
        if nid in s:
            s = s.replace(nid, nm)
    s = re.sub(r"ND_\d{2}_[A-Z0-9_]+", fallback_name, s)
    return s


def normalize_who(who: str, comp_ids: set, enemy_ids: set) -> str:
    s = str(who or "narration").strip()
    if not s or s == "narration" or s == "hero":
        return s or "narration"
    base, expr = (s.rsplit("@", 1) + [""])[:2] if "@" in s else (s, "")
    if base.startswith("npc:"):
        parts = base.split(":", 2)
        if len(parts) == 3:
            role, nm = parts[1], parts[2]
            role = NPC_ROLE_MAP.get(role, role)
            if role not in VALID_NPC_ROLES:
                role = "elder"
            base = f"npc:{role}:{nm}"
        else:
            base = "npc:elder:마을 어르신"
    elif base not in comp_ids and base not in enemy_ids and not base.startswith("enemy:"):
        base = "npc:elder:" + base
    return f"{base}@{expr}" if expr else base


def expected_role_type(who: str, comp_ids: set) -> str:
    base = who.rsplit("@", 1)[0]
    if base == "hero":
        return "hero"
    if base in ("", "narration"):
        return "narration"
    if base.startswith("npc:"):
        return "npc"
    if base in comp_ids:
        return "companion"
    return "boss"


def apply_glossary_annotations(text: str, refs: list, glossary_all: dict, glossary_base: dict) -> tuple[str, list]:
    out_text = text
    out_refs = []
    for g in refs or []:
        if g in glossary_all and re.search(rf"{re.escape(g)}[가-힣]{{0,2}}\(", out_text):
            out_refs.append(g)
    for g, easy in glossary_base.items():
        pat = r"(?<![가-힣])제자(?!리)" if g == "제자" else r"(?<![가-힣])현무(?!암)" if g == "현무" else rf"(?<![가-힣]){re.escape(g)}"
        if re.search(pat, out_text) and not re.search(rf"{re.escape(g)}[가-힣]{{0,2}}\(", out_text):
            out_text = re.sub(pat, f"{g}({easy})", out_text, count=1)
            if g in glossary_all and g not in out_refs:
                out_refs.append(g)
    return out_text, out_refs


def clean_line(
    ln: dict,
    node_names: dict,
    comp_ids: set,
    enemy_ids: set,
    glossary_all: dict,
    glossary_base: dict,
    fallback_node_name: str = "근처 고을",
) -> dict:
    who = normalize_who(ln.get("who", "narration"), comp_ids, enemy_ids)
    text = clean_text_nodes(ln.get("text", ""), node_names, fallback_node_name)
    text, refs = apply_glossary_annotations(text, ln.get("glossary_refs") or [], glossary_all, glossary_base)
    out = {"who": who, "text": text}
    out["role_type"] = expected_role_type(who, comp_ids)
    if ln.get("emotion") in EMOTIONS:
        out["emotion"] = ln["emotion"]
    rc = ln.get("reaction") or {}
    if isinstance(rc, dict) and rc:
        clean_rc = {}
        if rc.get("sfx"):
            clean_rc["sfx"] = rc["sfx"]
        if rc.get("illust_sfx"):
            clean_rc["illust_sfx"] = rc["illust_sfx"]
        anim = ANIM_MAP.get(rc.get("anim"), rc.get("anim"))
        if anim in ANIMS:
            clean_rc["anim"] = anim
        if rc.get("follow_up"):
            clean_rc["follow_up"] = clean_text_nodes(rc["follow_up"], node_names, fallback_node_name)
        if clean_rc:
            out["reaction"] = clean_rc
    il = ln.get("illust") or {}
    if isinstance(il, dict) and il.get("needed") and il.get("illust_id") and str(il["illust_id"]).startswith("ill_"):
        pr = str(il.get("illust_prompt") or ln.get("scene_desc") or "").strip()
        if pr:
            out["illust"] = {"needed": True, "illust_id": str(il["illust_id"]), "illust_prompt": pr}
    if ln.get("scene_desc"):
        out["scene_desc"] = clean_text_nodes(ln["scene_desc"], node_names, fallback_node_name)
    if refs:
        out["glossary_refs"] = refs
    return out


def main():
    if not V12_PATH.exists():
        sys.exit(f"[phase_t_v12_master] V12 원본 없음: {V12_PATH}")

    v12 = json.loads(V12_PATH.read_text(encoding="utf-8"))
    ov = load("00_overview.json")
    reg_doc = load("regions.json")
    st_doc = load("24_story.json")
    ev_doc = load("20_events.json")
    mat_doc = load("05_materials.json")
    pd_cfg = json.loads((SRC / "phase_d_world.json").read_text(encoding="utf-8"))
    explicit_merges = pd_cfg.get("explicit_merges", {})
    rules_path = SRC / "story" / "dialogue_rules.json"
    glossary_base = (
        json.loads(rules_path.read_text(encoding="utf-8"))["language_rules"]["hanja_to_easy_korean"]
        if rules_path.exists()
        else {}
    )
    glossary_all = st_doc.setdefault("glossary", {})
    for g, easy in glossary_base.items():
        glossary_all.setdefault(g, easy)

    nodes = {n["id"]: n for n in reg_doc["nodes"]}
    node_names = {n["id"]: n["name"] for n in reg_doc["nodes"]}
    nodes_by_reg = defaultdict(list)
    for n in reg_doc["nodes"]:
        if not n.get("hidden"):
            nodes_by_reg[n["region"]].append(n["id"])

    comp_ids = {c["id"] for c in load("13_companions.json").get("companions", [])}
    enemy_ids = {e["id"] for e in load("12_enemies.json").get("enemies", [])}

    valid_items = set()
    for fname, key in (
        ("02_equipment.json", "items"),
        ("03_specialties.json", "specialties"),
        ("03_specialties.json", "specialty_recipes"),
        ("04_food_staples.json", "foods"),
        ("05_materials.json", "materials"),
        ("10_herbs.json", "herbs"),
        ("15_recipe_books.json", "books"),
    ):
        for row in load(fname).get(key, []):
            if isinstance(row, dict) and "id" in row:
                valid_items.add(row["id"])

    # ------------------------------------------------------------
    # 1. 00_overview.json: 신규 3종 퀘스트 경제 배수 등록
    # ------------------------------------------------------------
    qtm = ov.setdefault("economy", {}).setdefault("quest_type_mult", {})
    qtm["daily_custom"] = {"rep": 0.7, "money": 0.8}
    qtm["exploration"] = {"rep": 1.0, "money": 0.9}
    qtm["yasa"] = {"rep": 0.9, "money": 0.7}

    # ------------------------------------------------------------
    # 2. V12 신규 59편 퀘스트 업서트 (daily_custom 33 / exploration 16 / yasa 10)
    # ------------------------------------------------------------
    def remap_node(nid: str):
        if nid in nodes:
            return nid
        if nid in ABSORBED_NODE_MAP:
            return ABSORBED_NODE_MAP[nid]
        if nid in explicit_merges:
            return explicit_merges[nid]["target"]
        return None

    quests = st_doc.setdefault("quests", [])
    q_idx = {q["id"]: i for i, q in enumerate(quests)}
    narratives = st_doc.setdefault("narratives", {})

    v12_quests = {
        x["quest_id"].replace("-", "_"): x
        for x in v12["quests_and_events"]["items"]
        if x.get("record_type") == "quest_edit"
    }

    added_new = 0
    for qid, src in v12_quests.items():
        raw_type = src.get("type", "")
        if raw_type not in QTYPE_MAP:
            continue
        qt = QTYPE_MAP[raw_type]
        tier = int(src.get("tier", 1))
        reg = str(src.get("region", "MAP_02"))

        mapped_route = []
        for nid in src.get("route", []):
            rn = remap_node(nid)
            if rn and rn in nodes and rn not in mapped_route:
                mapped_route.append(rn)
        if len(mapped_route) < 2:
            for cand in nodes_by_reg.get(reg, []):
                if cand not in mapped_route:
                    mapped_route.append(cand)
                    if len(mapped_route) >= 2:
                        break
        if len(mapped_route) > 3:
            mapped_route = [mapped_route[0], mapped_route[1], mapped_route[-1]]

        src_rw = src.get("reward") or {}
        kxp = {k: int(v) for k, v in (src_rw.get("knowledge_xp") or {}).items() if k in KNOW_KEYS and int(v) > 0}
        rw = {
            "money": int(src_rw.get("money", 350 * tier)),
            "knowledge_xp": kxp,
        }
        flv_id = (src_rw.get("flavor_consumable") or {}).get("flavor_item_id")
        crafted_id = src_rw.get("crafted_item_id")
        if flv_id and flv_id in valid_items:
            rw["item"] = flv_id
        elif crafted_id and crafted_id in valid_items:
            rw["item"] = crafted_id

        start_reg = nodes[mapped_route[0]]["region"]
        if qt == "exploration":
            rw["reveal_hidden_region"] = start_reg
            t_node = (src.get("discovery_link") or {}).get("target_node")
            rn_t = remap_node(t_node) if t_node else None
            if rn_t and rn_t in nodes:
                rw["reveal_hidden_node"] = rn_t

        av = {"region": start_reg}
        if qt in ("exploration", "yasa") and tier >= 2:
            av["rumor_required"] = True
            av["min_knowledge"] = {"sa": 1 if tier == 2 else 2}

        step_mg = None
        for si, st_src in enumerate(src.get("stages") or []):
            raw_mg = st_src.get("minigame")
            if raw_mg:
                mapped_mg = MINIGAME_MAP.get(raw_mg, raw_mg)
                s_idx = min(si, len(mapped_route) - 1)
                xp_key = "gong" if qt == "daily_custom" else ("ye" if qt == "yasa" else "sa")
                step_mg = {
                    "step_index": s_idx,
                    "minigame": mapped_mg,
                    "label": clean_text_nodes(str(src["name"]).split("—")[0].strip(), node_names, "")[:26],
                    "bonus_money": 80 + tier * 20,
                    "bonus_xp_key": xp_key,
                }
                break

        qobj = {
            "id": qid,
            "name": str(src["name"]),
            "tier": tier,
            "type": qt,
            "rules": "side_quest_rules",
            "min_rank": int(src.get("min_rank", 1)),
            "route": mapped_route,
            "reward": rw,
            "avail": av,
        }
        if step_mg:
            qobj["step_minigame"] = step_mg

        if qid in q_idx:
            quests[q_idx[qid]] = qobj
        else:
            quests.append(qobj)
            q_idx[qid] = len(quests) - 1
            added_new += 1

        # 서사 조립
        intro_raw = src.get("enriched_dialogues") or (src.get("story") or {}).get("intro", {}).get("lines") or []
        intro_lines = [
            clean_line(ln, node_names, comp_ids, enemy_ids, glossary_all, glossary_base, node_names.get(mapped_route[0], "근처 고을"))
            for ln in intro_raw
        ]
        if not intro_lines:
            intro_lines = [{"who": "hero", "role_type": "hero", "text": f"{src['name']} 의뢰를 살펴봅니다."}]

        # ill_craft_* (19편 daily_custom 재활용 일러스트) 활성화 → 게임 표시 & 6종 에셋 제작 대상 편입
        spec = src.get("illust_spec") or {}
        if isinstance(spec, dict) and str(spec.get("illust_id", "")).startswith("ill_craft_"):
            if "illust" not in intro_lines[0]:
                intro_lines[0]["illust"] = {
                    "needed": True,
                    "illust_id": spec["illust_id"],
                    "illust_prompt": str(spec.get("illust_prompt") or src["name"]),
                }
                intro_lines[0].setdefault("reaction", {})["illust_sfx"] = "se_illust_craft_reuse"

        outro_raw = (src.get("story") or {}).get("outro", {}).get("lines") or []
        outro_lines = [
            clean_line(ln, node_names, comp_ids, enemy_ids, glossary_all, glossary_base, node_names.get(mapped_route[-1], "근처 고을"))
            for ln in outro_raw
        ]
        prop = src.get("unspoken_thanks_prop") or {}
        if prop.get("scene_desc"):
            prop_txt = clean_text_nodes(
                f"{prop['scene_desc']} ({prop.get('item_name', '작은 답례품')})",
                node_names,
                node_names.get(mapped_route[-1], "근처 고을"),
            )
            outro_lines.append({"who": "narration", "role_type": "narration", "text": prop_txt, "emotion": "warm"})
        if not outro_lines:
            outro_lines = [{"who": "hero", "role_type": "hero", "text": f"{src['name']} 의뢰를 무사히 마쳤습니다."}]

        src_stages = src.get("stages") or []
        steps = []
        for si, snid in enumerate(mapped_route):
            snm = node_names.get(snid, snid)
            st_src = src_stages[si] if si < len(src_stages) else {}
            st_txt = clean_text_nodes(st_src.get("text", ""), node_names, snm)
            if not st_txt:
                st_txt = f"{snm} 일대를 돌며 단서와 일감을 살핀다."
            step_lines = []
            bd = st_src.get("before_dialogue")
            if isinstance(bd, dict) and bd.get("text"):
                step_lines.append(
                    clean_line(bd, node_names, comp_ids, enemy_ids, glossary_all, glossary_base, snm)
                )
            else:
                st_line_txt, st_refs = apply_glossary_annotations(
                    f"{snm}에 닿았다. {st_txt}", [], glossary_all, glossary_base
                )
                step_ln = {"who": "hero", "role_type": "hero", "text": st_line_txt}
                if st_refs:
                    step_ln["glossary_refs"] = st_refs
                step_lines.append(step_ln)
            steps.append({"bg": snid, "cast": ["hero"], "lines": step_lines})

        narratives["quest:" + qid] = {
            "status": "edited",
            "title": str(src["name"]),
            "intro": {"bg": mapped_route[0], "cast": ["hero"], "lines": intro_lines},
            "steps": steps,
            "outro": {"bg": mapped_route[-1], "cast": ["hero"], "lines": outro_lines},
        }

    # ------------------------------------------------------------
    # 3. 기존 활성 퀘스트 V12 일러스트(ill_heritage_obj_* 37종 등) · illust_sfx 병합
    # ------------------------------------------------------------
    updated_existing_ill = 0
    for qid, src in v12_quests.items():
        if src.get("type") in QTYPE_MAP or qid not in q_idx:
            continue
        nv = narratives.get("quest:" + qid)
        if not nv:
            continue
        v12_il_line = None
        for ln in src.get("enriched_dialogues") or []:
            il = ln.get("illust") if isinstance(ln, dict) else None
            if isinstance(il, dict) and il.get("needed") and il.get("illust_id"):
                v12_il_line = ln
                break
        if not v12_il_line:
            continue
        il_obj = {
            "needed": True,
            "illust_id": v12_il_line["illust"]["illust_id"],
            "illust_prompt": str(v12_il_line["illust"].get("illust_prompt", "")),
        }
        ill_sfx = (v12_il_line.get("reaction") or {}).get("illust_sfx", "")

        # q_lore_jeju_dragon은 기존 _keep 일러스트(ill_jeju_halla_dragon)를 intro에 보존하고 outro에 새 유산 일러스트 적용
        target_part = "outro" if qid == "q_lore_jeju_dragon" else "intro"
        part_dict = nv.get(target_part) or {}
        lines_list = part_dict.get("lines") or []
        if lines_list:
            tgt_ln = lines_list[0]
            if isinstance(tgt_ln, dict):
                tgt_txt = str(tgt_ln.get("text", "")).replace("도공 제자와", "견습 도공과")
                tgt_txt, tgt_refs = apply_glossary_annotations(
                    tgt_txt, tgt_ln.get("glossary_refs") or [], glossary_all, glossary_base
                )
                tgt_ln["text"] = tgt_txt
                if tgt_refs:
                    tgt_ln["glossary_refs"] = tgt_refs
                tgt_ln["illust"] = il_obj
                if ill_sfx:
                    rc = tgt_ln.setdefault("reaction", {})
                    if isinstance(rc, dict):
                        rc["illust_sfx"] = ill_sfx
                updated_existing_ill += 1

    # ------------------------------------------------------------
    # 4. 기존 18개 시나리오 story_narration_mode 및 illust_sfx 반영
    # ------------------------------------------------------------
    sc_v12 = {}
    illust_sfx_map = {}
    for sec in ("national_scenarios", "regional_scenarios"):
        for sc in v12[sec]["items"]:
            sid = sc["scenario_id"]
            sc_v12[sid] = sc
            for ch in sc.get("chapters", []):
                for ln in ch.get("dialogues", []):
                    il = ln.get("illust") if isinstance(ln, dict) else None
                    rc = ln.get("reaction") if isinstance(ln, dict) else None
                    if isinstance(il, dict) and il.get("illust_id") and isinstance(rc, dict) and rc.get("illust_sfx"):
                        illust_sfx_map[il["illust_id"]] = rc["illust_sfx"]

    sc_alias = {"ev_main_mandeok": "sc_jeju_mandeok"}
    sc_updated = 0
    sfx_lines_updated = 0
    for m in ev_doc.get("main_scenarios", []):
        mid = m.get("id", "")
        sid = sc_alias.get(mid) or ("sc_" + mid[len("ev_main_"):] if mid.startswith("ev_main_") else mid)
        vsc = sc_v12.get(sid)
        if not vsc:
            continue
        if vsc.get("story_narration_mode"):
            m["story_narration_mode"] = vsc["story_narration_mode"]
            sc_updated += 1
        for ch in m.get("chapters", []):
            for st in ch.get("stages", []):
                dlg = st.get("dialogue") or {}
                for ln in dlg.get("lines", []):
                    if not isinstance(ln, dict):
                        continue
                    il = ln.get("illust")
                    if isinstance(il, dict) and il.get("needed") and il.get("illust_id") in illust_sfx_map:
                        rc = ln.setdefault("reaction", {})
                        if isinstance(rc, dict) and not rc.get("illust_sfx"):
                            rc["illust_sfx"] = illust_sfx_map[il["illust_id"]]
                            sfx_lines_updated += 1

    # ------------------------------------------------------------
    # 5. V12 생활 채집 39종(05_materials) · 제작 33종(24_story) 완전 통합
    # ------------------------------------------------------------
    def _pick_gth_icon(gid: str, gname: str) -> str:
        s = f"{gid} {gname}"
        checks = [
            (("rice", "grain", "flour", "dough", "bean", "팥", "쌀", "콩", "곡식", "떡"), "food_rice_mal"),
            (("chestnut", "walnut", "밤", "호두", "엿", "honey"), "food_honey"),
            (("kelp", "clam", "salt", "미역", "바지락", "조개", "생선"), "food_fish_dried"),
            (("water", "dew", "spring", "샘물", "이슬", "물"), "mat_spring_water"),
            (("pine", "mugwort", "calamus", "herb", "tea", "fern", "나물", "찻잎", "솔잎", "쑥", "창포"), "herb_danggwi"),
            (("bamboo", "대나무", "나무", "장작", "bark", "wood"), "mat_bamboo"),
            (("mulberry", "hanji", "종이", "한지", "붓", "먹"), "mat_mulberry"),
            (("hemp", "silk", "cotton", "실", "삼베", "모시", "무명"), "mat_hemp"),
            (("iron", "tin", "metal", "철", "깡통", "징", "놋"), "mat_iron"),
            (("charcoal", "ash", "숯", "재", "불"), "mat_charcoal"),
            (("clay", "sand", "stone", "흙", "돌", "자갈"), "mat_clay"),
            (("leather", "가죽"), "mat_cowhide"),
        ]
        for kws, cand in checks:
            if any(k in s for k in kws) and cand in valid_items:
                return cand
        return "mat_hemp" if "mat_hemp" in valid_items else next(iter(valid_items))

    gcat_raw = v12.get("daily_gathering_catalog", [])
    mats_list = [m for m in mat_doc.get("materials", []) if str(m.get("kind", "")) != "daily_gather"]
    mat_ids = {m["id"]: i for i, m in enumerate(mats_list)}
    gth_added = 0
    for g in gcat_raw:
        gid = str(g.get("gather_id", "")).strip()
        if not gid:
            continue
        regs = sorted({
            str(sn.get("region", "")).strip()
            for sn in (g.get("spawn_nodes") or [])
            if isinstance(sn, dict) and str(sn.get("region", "")).strip() in nodes_by_reg or str(sn.get("region", "")).startswith("MAP_")
        })
        if not regs:
            regs = ["*"]
        row = {
            "id": gid,
            "name": str(g.get("gather_name", gid)),
            "tier": 1,
            "kind": "daily_gather",
            "price": 12,
            "weight": 0.2,
            "regions": regs,
            "method": str(g.get("method", "채집")),
            "icon_item": _pick_gth_icon(gid, str(g.get("gather_name", ""))),
            "desc": str(g.get("tool_hint", "세시·일상 풍속 채집 재료")),
        }
        if gid in mat_ids:
            mats_list[mat_ids[gid]] = row
        else:
            mat_ids[gid] = len(mats_list)
            mats_list.append(row)
        valid_items.add(gid)
        gth_added += 1
    mat_doc["materials"] = mats_list

    rcat_norm = []
    for rcp in v12.get("daily_crafting_recipes", []):
        if not isinstance(rcp, dict):
            continue
        rc = dict(rcp)
        mg = str(rc.get("craft_minigame", "") or "")
        if mg:
            rc["craft_minigame"] = MINIGAME_MAP.get(mg, mg)
        rcat_norm.append(rc)

    st_doc["daily_gathering_catalog"] = gcat_raw
    st_doc["daily_crafting_recipes"] = rcat_norm
    st_doc["illustration_strategy_v12"] = v12.get("illustration_strategy_v12", {})

    save("00_overview.json", ov)
    save("05_materials.json", mat_doc)
    save("20_events.json", ev_doc)
    save("24_story.json", st_doc)
    print(
        f"[phase_t_v12_master] 신규 퀘스트 {added_new}편(총 {len(quests)}편) · "
        f"기존 퀘스트 유산 일러스트 {updated_existing_ill}편 · 시나리오 {sc_updated}편(illust_sfx {sfx_lines_updated}줄) · "
        f"생활 채집 {gth_added}종/제작 {len(rcat_norm)}종 통합"
    )


if __name__ == "__main__":
    main()
