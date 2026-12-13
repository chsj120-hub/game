#!/usr/bin/env python3
"""Phase A: 재료 계통 18종 · 조선 무기/장비/행장/전술·여정 소모품 확충 · 제작 우위 · 적 28종 드랍 · 가격·스킬 보정.

모든 data/*.json 변경을 멱등하게 적용한다.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import SRC, load, save  # noqa: E402


def upsert_rows(rows, additions):
    by_id = {r["id"]: i for i, r in enumerate(rows)}
    added, updated = 0, 0
    for item in additions:
        rid = item["id"]
        if rid in by_id:
            rows[by_id[rid]] = dict(item)
            updated += 1
        else:
            rows.append(dict(item))
            by_id[rid] = len(rows) - 1
            added += 1
    return added, updated


def min_item_price(m, by_id, lines, rice_base=50):
    if "group" in m:
        cands = lines.get(m["group"], {}).get("items", [])
        ps = []
        for cid in cands:
            r = by_id.get(cid, {})
            if r.get("unit_of"):
                ps.append(max(4, int(round(rice_base * float(r.get("unit_ratio", 0.1)) * 1.1))))
            elif isinstance(r.get("base_price"), (int, float)):
                ps.append(int(r["base_price"]))
            elif isinstance(r.get("price"), (int, float)):
                ps.append(int(r["price"]))
        return min(ps) if ps else 10
    cid = m["id"]
    r = by_id.get(cid, {})
    if r.get("unit_of"):
        return max(4, int(round(rice_base * float(r.get("unit_ratio", 0.1)) * 1.1)))
    if isinstance(r.get("base_price"), (int, float)):
        return int(r["base_price"])
    if isinstance(r.get("price"), (int, float)):
        return int(r["price"])
    return max(5, int(r.get("tier", 1)) * 12)


def main():
    src = load(SRC / "phase_a_balance.json")
    ov = load("00_overview.json")
    eq_doc = load("02_equipment.json")
    sp_doc = load("03_specialties.json")
    fd_doc = load("04_food_staples.json")
    mt_doc = load("05_materials.json")
    lg_doc = load("06_life_gear.json")
    hr_doc = load("09_herbal_recipes.json")
    hb_doc = load("10_herbs.json")
    fr_doc = load("11_food_recipes.json")
    en_doc = load("12_enemies.json")
    sk_doc = load("14_skills.json")
    bk_doc = load("15_recipe_books.json")
    st_doc = load("18_status_effects.json")
    story_doc = load("24_story.json")

    # 1. 상태이상 · 스킬
    st_doc["field"] = [f for f in st_doc.get("field", []) if f.get("id") != "BUFF_SCENT_WARD"]
    upsert_rows(st_doc.setdefault("field_buffs", []), src.get("field_buffs", []))
    upsert_rows(sk_doc["skills"], src.get("skills", []))
    for sk in sk_doc["skills"]:
        if sk["id"] == "sk_mt_donkey":
            sk["effects"] = {"field_carry": 15}

    # 2. 기초 식재료 · 약재 · 제작재료/소모품
    n_fd = upsert_rows(fd_doc["foods"], src.get("foods", []))[0]
    n_hb = upsert_rows(hb_doc["herbs"], src.get("herbs", []))[0]
    n_mt = upsert_rows(mt_doc["materials"], src.get("materials", []))[0]

    # 특산물 craft_trait 반영
    sp_traits = src.get("specialty_traits", {})
    for sp in sp_doc["specialties"]:
        if sp["id"] in sp_traits:
            sp["craft_trait"] = sp_traits[sp["id"]]

    # 통합 인덱스 (tier 정렬 & 가격 계산용)
    by_id = {}
    for lst in (fd_doc["foods"], hb_doc["herbs"], mt_doc["materials"], sp_doc["specialties"]):
        for r in lst:
            by_id[r["id"]] = r

    # 3. 00_overview crafting.lines 18종+ 확장 (모든 items 오름차순)
    lines = ov.setdefault("crafting", {}).setdefault("lines", {})
    expanded_lines = {
        "meat": ("육류", [
            "food_chicken", "food_hare", "food_pork", "food_beef", "food_pheasant",
            "food_boar", "food_venison", "food_bear", "food_white_deer",
        ]),
        "meat_game": ("수렵육", ["food_hare", "food_pheasant", "food_boar", "food_venison", "food_bear", "food_white_deer"]),
        "grain": ("곡물(한 말)", ["food_rice_mal", "food_barley_mal", "food_millet_mal", "food_bean", "food_red_bean"]),
        "flour": ("가루(진말·메밀)", ["sp_uiju_jinmal", "food_buckwheat"]),
        "tuber": ("구황·서류", ["food_songgi", "food_acorn", "food_kudzu", "food_potato", "food_sweet_potato", "food_buckwheat"]),
        "fish": ("어패류", [
            "food_fresh_fish", "food_anchovy", "sp_hamgyeong_myeongtae", "sp_gadeok_daegu", "sp_ongjin_daeha",
            "food_croaker", "food_squid", "sp_yeonggwang_gulbi", "sp_uljin_daege", "sp_jeju_jeonbok",
        ]),
        "veg": ("채소·버섯", ["food_kongnamul", "food_radish", "food_wild_greens", "sp_jeju_miyeok", "food_shiitake", "food_matsutake"]),
        "fruit_nut": ("과실·견과", ["sp_boeun_daechu", "sp_sangju_gotgam", "sp_bongsan_bae", "sp_namhae_yuja", "sp_chuncheon_jat", "sp_jeju_gamgyul"]),
        "salt_season": ("소금·장·감미", ["mat_salt", "mat_jang", "mat_jayeom", "mat_jukyeom", "food_jocheong", "food_chili", "sp_yeonan_chamgireum", "mat_rock_salt", "food_honey"]),
        "dairy_brew": ("다류·유제품·주류", ["sp_pyeongyang_nokdu", "sp_hanyang_tarak", "sp_gochang_bokbunja", "sp_hadong_jakseol"]),
        "herb_basic": ("기초 약재", [
            "herb_daechu", "herb_saenggang", "herb_ssuk", "herb_bakha", "herb_gamcho", "herb_gilgyeong",
            "herb_jakyak", "herb_danggwi", "herb_cheongung", "herb_baekchul", "herb_jinpi", "herb_hwanggi",
        ]),
        "herb_cool": ("청열·풍 약재", ["herb_geumeunhwa", "herb_gugija", "herb_maekmundong", "herb_omija", "herb_hwangnyeon", "herb_cheonma"]),
        "herb_tonic": ("보약·삼류", [
            "herb_bokryeong", "herb_sukjihwang", "sp_gaeseong_insam", "herb_yukgye",
            "herb_insam", "herb_yeongji", "sp_gaeseong_hongsam", "sp_ganggye_sam", "herb_sansam",
        ]),
        "herb_rare": ("진귀 약재", ["herb_seokcheong", "herb_nokyong", "herb_dongchunghacho", "herb_uhwang", "herb_ungdam", "herb_yongnoehyang", "herb_sahyang"]),
        "metal": ("금속", [
            "mat_iron", "mat_copper", "mat_tin", "mat_bronze", "mat_brass", "sp_anseong_yugi",
            "mat_steel", "mat_mercury", "mat_silver", "mat_black_iron", "mat_gold", "mat_meteor_iron",
        ]),
        "wood": ("목재·죽재", [
            "mat_bamboo", "sp_damyang_bamboo", "mat_pine", "mat_wood", "mat_oak", "mat_ginkgo",
            "mat_birch", "mat_chunyang_pine", "mat_rosewood",
        ]),
        "leather": ("가죽·비늘", [
            "mat_rabbit_hide", "mat_wolf_hide", "mat_cowhide", "mat_boar_hide", "mat_deer_hide",
            "mat_bear_hide", "mat_tiger_hide", "sp_uiju_dambi", "mat_imugi_scale", "mat_dragon_scale",
        ]),
        "stone": ("돌·옥·광물", ["mat_granite", "mat_basalt", "mat_white_clay", "mat_bluestone", "mat_celadon_clay", "mat_jade", "mat_cinnabar", "mat_sarira_crystal"]),
        "fiber": ("섬유·옷감", ["mat_hemp", "mat_cotton", "sp_jeju_malchong", "sp_jeonju_hanji", "mat_silk_thread", "sp_hansan_mosi", "sp_andong_po", "mat_silk_cloth"]),
        "monster": ("요괴·원혼 부산물", ["mat_dokkaebi_shard", "mat_yokai_charcoal", "mat_ghost_silk", "mat_gumiho_fur"]),
    }
    for k, (nm, raw_items) in expanded_lines.items():
        sorted_items = [iid for _, _, iid in sorted((int(by_id[iid].get("tier", 1)), idx, iid) for idx, iid in enumerate(raw_items) if iid in by_id)]
        lines[k] = {"name": nm, "items": sorted_items}
    # 기존 다른 계통도 혹시 모를 tier 순서 보정
    for k, v in lines.items():
        if k not in expanded_lines:
            v["items"] = [iid for _, _, iid in sorted((int(by_id[iid].get("tier", 1)), idx, iid) for idx, iid in enumerate(v.get("items", [])) if iid in by_id)]

    # 4. 장비 & 행장 & 요리 & 탕약 추가
    n_eq = upsert_rows(eq_doc["items"], src.get("equipment", []))[0]
    shop_crafts = src.get("shop_craft_recipes", {})
    for it in eq_doc["items"]:
        if it["id"] in shop_crafts:
            it["craft"] = shop_crafts[it["id"]]
    n_lg = upsert_rows(lg_doc["life_gear"], src.get("life_gear", []))[0]
    n_fr = upsert_rows(fr_doc["recipes"], src.get("food_recipes", []))[0]
    n_hr = upsert_rows(hr_doc["recipes"], src.get("herbal_recipes", []))[0]

    # 기존 육류 요리 food_beef / food_pheasant → group:"meat" 전환 (멧돼지/반달곰 고기 등 상위 육류 대체+품질 가산)
    for rec in fr_doc["recipes"]:
        if rec["id"] in ("fr_gukbap", "fr_seolleongtang", "fr_tteokguk", "fr_miyeokguk", "fr_jeonju_bibimbap"):
            new_ing = []
            for m in rec.get("ingredients", []):
                if m.get("id") in ("food_beef", "food_pheasant"):
                    new_ing.append({"group": "meat", "qty": m["qty"]})
                else:
                    new_ing.append(m)
            rec["ingredients"] = new_ing

    # 5. 요리·탕약·무예 비전서 가격 전수 보정
    for rec in fr_doc["recipes"]:
        cost = sum(min_item_price(m, by_id, lines) * int(m.get("qty", 1)) for m in rec.get("ingredients", []))
        rec["price"] = max(20, int(round(max(cost * 1.3, int(rec.get("tier", 2)) * 18) / 5.0)) * 5)
    for rec in hr_doc["recipes"]:
        cost = sum(min_item_price(m, by_id, lines) * int(m.get("qty", 1)) for m in rec.get("ingredients", []))
        rec["price"] = max(25, int(round(max(cost * 1.35, int(rec.get("tier", 1)) * 22) / 5.0)) * 5)

    # 6. 비전서 24권 해금 목록 동기화 + 무예 비전서 상점 판매 지원
    bk_map = {b["id"]: b for b in bk_doc["books"]}
    def ensure_unlock(bid, item_id):
        b = bk_map.get(bid)
        if b and item_id not in b["unlocks"]:
            b["unlocks"].append(item_id)

    for it in eq_doc["items"]:
        acq = it.get("acquire", {})
        if acq.get("type") == "forge" and acq.get("book"):
            ensure_unlock(acq["book"], it["id"])
        if it.get("craft", {}).get("book"):
            ensure_unlock(it["craft"]["book"], it["id"])
    for m in mt_doc["materials"]:
        if m.get("craft", {}).get("book"):
            ensure_unlock(m["craft"]["book"], m["id"])
    for g in lg_doc["life_gear"]:
        if g.get("craft", {}).get("book"):
            ensure_unlock(g["craft"]["book"], g["id"])
    for rec in fr_doc["recipes"] + hr_doc["recipes"]:
        if rec.get("book"):
            ensure_unlock(rec["book"], rec["id"])

    martial_prices = {
        "bk_mar_hwando": (220, 1), "bk_mar_armor": (240, 1), "bk_mar_bow": (240, 1), "bk_mar_boots": (180, 1),
        "bk_mar_charm": (200, 1), "bk_mar_spear": (220, 1), "bk_mar_shield": (260, 2), "bk_mar_flail": (250, 2),
    }
    for b in bk_doc["books"]:
        if b["id"] in martial_prices:
            pr, mr = martial_prices[b["id"]]
            b["price"] = pr
            b["min_rank"] = mr
            b["sold_at"] = {"facility": "forge", "regions": ["*"]}

    # 7. 몬스터 28종 드랍 테이블 배정
    drops_map = src.get("enemy_drops", {})
    for en in en_doc["enemies"]:
        if en["id"] in drops_map:
            en["drops"] = drops_map[en["id"]]

    # 8. 제작 유도 퀘스트 2편 추가 (24_story.json)
    existing_q = {q["id"]: i for i, q in enumerate(story_doc.get("quests", []))}
    for q in src.get("quests", []):
        if q["id"] in existing_q:
            story_doc["quests"][existing_q[q["id"]]] = q
        else:
            story_doc["quests"].append(q)
        r0, r1, r2 = q["route"]
        story_doc["narratives"]["quest:" + q["id"]] = {
            "status": "edited",
            "title": q["name"],
            "intro": {"bg": r0, "cast": ["hero"], "lines": [
                {"who": "npc:merchant:도편수", "text": q["summary"]},
                {"who": "hero", "text": "재료를 모아 반드시 명품 무구를 완성해 보겠다."},
            ]},
            "steps": [
                {"bg": r0, "cast": ["hero"], "lines": [{"who": "npc:merchant:장인", "text": "첫 번째 도면과 원재료의 출처를 짚어 두었소. 다음 고을로 향하시오."}]},
                {"bg": r1, "cast": ["hero"], "lines": [{"who": "npc:official:군기시 서리", "text": "조정 규격 도면을 내어 주겠소. 마지막 명장 공방에서 쇠를 벼려 보시오."}]},
                {"bg": r2, "cast": ["hero"], "lines": [{"who": "npc:merchant:명장", "text": "비전서를 쥐어 드렸소! 이제 재료를 모아 직접 대장간에서 명품을 빚을 수 있소."}]},
            ],
            "outro": {"bg": r2, "cast": ["hero"], "lines": [{"who": "hero", "text": f"{q['name']}의 비법이 내 손안에 들어왔다."}]},
        }

    for fn, doc in [
        ("00_overview.json", ov), ("02_equipment.json", eq_doc), ("03_specialties.json", sp_doc),
        ("04_food_staples.json", fd_doc), ("05_materials.json", mt_doc), ("06_life_gear.json", lg_doc),
        ("09_herbal_recipes.json", hr_doc), ("10_herbs.json", hb_doc), ("11_food_recipes.json", fr_doc),
        ("12_enemies.json", en_doc), ("14_skills.json", sk_doc), ("15_recipe_books.json", bk_doc),
        ("18_status_effects.json", st_doc), ("24_story.json", story_doc),
    ]:
        save(fn, doc)

    print(
        f"[phase_a_balance] 계통 {len(lines)}종 · 식재료+{n_fd} · 약재+{n_hb} · 재료/소모품+{n_mt} · "
        f"장비+{n_eq} · 행장+{n_lg} · 요리+{n_fr} · 탕약+{n_hr} · 적 드랍 {len(drops_map)}종"
    )


if __name__ == "__main__":
    main()
