#!/usr/bin/env python3
"""일상 재료·요리 추가(조선 생활상 보완: 참기름·들기름·식초·장작·새끼줄·유지, 달걀·두부·마늘·김치·젓갈 — 메밀·조청·꿀·연안 참기름은 이미 있어 재사용).

  python tools/gen_daily.py        # data_src/overrides/62_daily_goods.json 만들기
  python tools/gen_daily.py --now  # 지금 data/ 에 바로 반영(overrides.py apply 단독 실행 금지 — 뒤 단계 결과를 지움)

상점 배분: 산지(regions)가 없는 물건은 ShopSupply 가 도별로 나눠 놓는다. 1등급 식재(kind ingredient)는 어디서나 팔리고,
나머지는 3개 도, 꿀·젓갈·메밀은 ShopSupply.AFFINITY 로 산지 도에만 둔다. 아이콘은 기존 것을 쓰다가 ChatGPT 그림이 오면 교체.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data_src" / "overrides" / "62_daily_goods.json"

MATS = [
    ("mat_sesame_oil", "참기름", 14, 0.4, "mat_jang", "볶은 참깨를 짜 낸 고소한 기름. 음식에 향을 더하고 등잔불을 밝힌다."),
    ("mat_perilla_oil", "들기름", 9, 0.4, "mat_jang", "들깨를 짠 기름. 나물밥에 두르면 고소하고, 종이에 먹여 방수에도 쓴다."),
    ("mat_vinegar", "막걸리 식초", 6, 0.4, "mat_jang", "막걸리가 시어져 만든 식초. 음식에 새콤한 맛을 내고 오래 두게 한다."),
    ("mat_firewood", "장작 한 단", 4, 1.5, "mat_wood", "아궁이와 화로에 넣는 마른 장작. 겨울 난방과 요리에 늘 모자란다."),
    ("mat_straw_rope", "새끼줄", 3, 0.5, "gth_rice_straw", "볏짚을 꼬아 만든 질긴 줄. 짐을 묶고 짚신을 엮는다."),
    ("mat_oil_paper", "유지(기름 먹인 종이)", 8, 0.2, "gth_mulberry_hanji_sheet", "들기름을 먹여 물에 강한 종이. 우산·등롱·짐 덮개에 쓴다."),
]
FOODS = [
    ("food_egg", "달걀", "ingredient", 1, 5, 10, 0.2, True, "mat_jang", "닭장에서 갓 거둔 달걀. 쪄 먹거나 밥에 얹으면 든든하다."),
    ("food_tofu", "두부", "ingredient", 1, 5, 14, 0.5, True, "food_bean", "메주콩을 갈아 굳힌 두부. 전골과 찌개에 두루 쓰인다."),
    ("food_garlic", "마늘", "ingredient", 1, 3, 6, 0.2, False, "herb_saenggang", "맵고 알싸한 마늘. 양념과 약재로 두루 쓰인다."),
    ("food_kimchi", "김치 한 독", "ingredient", 1, 8, 12, 0.6, False, "food_radish", "소금에 절여 삭힌 김치. 겨우내 밥상을 지킨다."),
    ("food_jeotgal", "젓갈 한 단지", "ingredient", 2, 14, 10, 0.5, False, "food_anchovy", "새우·멸치를 소금에 삭힌 젓갈. 한 숟갈이면 밥이 넘어간다."),
]
GONGBANG = "bk_tool_gongbang"
CRAFTS = [  # 새 재료의 쓰임: 공방 제작품(등롱·선물). 장작은 숯으로 굽는다(mat_charcoal 에 craft 추가)
    {"id": "item_oil_lantern", "name": "기름 등롱", "tier": 1, "price": 14, "weight": 0.6, "use": "night_torch", "icon_item": "item_torch",
     "note": "밤 행군 M_time 0.75→0.90, 사용 시 1개/밤 소모(횃불과 같은 효과, 바람에 강한 등롱)",
     "desc": "들기름 먹인 종이를 바른 등롱. 바람에 꺼지지 않아 밤길을 밝혀 준다.",
     "craft": {"book": GONGBANG, "facility": "gongbang", "materials": [{"id": "mat_perilla_oil", "qty": 1}, {"id": "mat_oil_paper", "qty": 1}, {"id": "mat_bamboo", "qty": 1}]}},
    {"id": "gift_misori", "name": "미투리 한 켤레", "tier": 1, "kind": "gift", "price": 30, "weight": 0.3, "icon_item": "eq_s1_jipsin", "gift_bond": 11, "gift_tags": ["artisan"],
     "desc": "삼과 새끼줄을 곱게 엮은 미투리. 길동무에게 건네면 친밀도가 오른다.",
     "craft": {"book": GONGBANG, "facility": "gongbang", "materials": [{"id": "mat_straw_rope", "qty": 2}, {"id": "mat_hemp", "qty": 1}]}},
    {"id": "gift_oiled_umbrella", "name": "지우산(기름 먹인 우산)", "tier": 2, "kind": "gift", "price": 70, "weight": 0.5, "icon_item": "gift_bamboo_fan", "gift_bond": 14,
     "gift_tags": ["scholar", "artisan"], "desc": "대나무 살에 기름종이를 바른 우산. 비 오는 날 건네면 마음이 따뜻해진다.",
     "craft": {"book": GONGBANG, "facility": "gongbang", "materials": [{"id": "mat_oil_paper", "qty": 2}, {"id": "mat_bamboo", "qty": 2}, {"id": "mat_perilla_oil", "qty": 1}]}},
    {"id": "gift_sesame_dasik", "name": "깨다식", "tier": 2, "kind": "gift", "price": 60, "weight": 0.2, "icon_item": "gift_honey_yakgwa", "gift_bond": 13,
     "gift_tags": ["scholar", "spiritual"], "desc": "참기름 낸 깨와 조청을 버무려 박아 낸 다식. 차와 함께 내면 고맙게 받는다.",
     "craft": {"book": GONGBANG, "facility": "gongbang", "materials": [{"id": "mat_sesame_oil", "qty": 1}, {"id": "food_jocheong", "qty": 1}, {"id": "food_rice", "qty": 1}]}},
]
JUMAK = {"class": "seomin", "tier": 2, "book": "bk_food_jumak", "cook_at": ["jumak_gamasot", "campfire"], "weight": 0.5, "perishable": True, "price": 35}
RECIPES = [
    ("fr_d_chamgireum_bibimbap", "참기름 비빔밥", [("food_rice_mal", 1), ("food_wild_greens", 1), ("mat_sesame_oil", 1)], 54, 0.10, "참기름을 두른 나물 비빔밥 식문화 참고"),
    ("fr_d_deulgireum_bap", "들기름 나물밥", [("food_barley_mal", 1), ("food_wild_greens", 1), ("mat_perilla_oil", 1)], 50, 0.10, "들기름 나물밥 서민 밥상 참고"),
    ("fr_d_dubu_jeongol", "두부 전골", [("food_tofu", 1), ("food_radish", 1), ("mat_jang", 1)], 50, 0.10, "두부 전골 조선 주막 음식 참고"),
    ("fr_d_gyeran_jjim", "달걀찜", [("food_egg", 1), ("mat_salt", 1), ("food_anchovy", 1)], 45, 0.09, "계란찜 조선 가정 반찬 참고"),
    ("fr_d_memil_guksu", "메밀 국수", [("food_buckwheat", 1), ("food_kimchi", 1), ("mat_vinegar", 1)], 52, 0.09, "메밀국수·동치미 국수 북방 향토음식 참고"),
    ("fr_d_jeotgal_ssambap", "젓갈 쌈밥", [("food_rice_mal", 1), ("food_jeotgal", 1), ("food_wild_greens", 1)], 52, 0.08, "젓갈과 쌈 밥상 참고"),
    ("fr_d_yakbap", "약밥", [("food_rice_mal", 1), ("food_chestnut", 1), ("food_jocheong", 1)], 56, 0.12, "정월 대보름 약밥(약식) 참고"),
]


def build():
    add = {"05_materials.json:materials": [], "04_food_staples.json:foods": [], "11_food_recipes.json:recipes": []}
    for i, n, p, w, ic, d in MATS:
        add["05_materials.json:materials"].append({"id": i, "name": n, "tier": 1, "price": p, "weight": w, "icon_item": ic, "desc": d})
    for i, n, k, t, p, sat, w, per, ic, d in FOODS:
        add["04_food_staples.json:foods"].append({"id": i, "name": n, "kind": k, "tier": t, "price": p, "satiety": sat, "weight": w,
                                                   "perishable": per, "icon_item": ic, "desc": d})
    ids = []
    for i, n, ing, sat, heal, note in RECIPES:
        ids.append(i)
        add["11_food_recipes.json:recipes"].append({"id": i, "name": n, **JUMAK, "ingredients": [{"id": a, "qty": q} for a, q in ing],
                                                    "effect": {"satiety": sat, "heal_pct": heal}, "note": note})
    add["05_materials.json:materials"] += CRAFTS
    # 조리서 unlocks: 60(Gemini)이 이미 만든 목록(있으면)에 이어 붙임
    cur = []
    g60 = ROOT / "data_src" / "overrides" / "60_gemini_items.json"
    if g60.exists():
        cur = json.loads(g60.read_text(encoding="utf-8")).get("rows", {}).get("bk_food_jumak", {}).get("unlocks", [])
    if not cur:
        bk = json.loads((ROOT / "data" / "15_recipe_books.json").read_text(encoding="utf-8"))["books"]
        cur = [b for b in bk if b["id"] == "bk_food_jumak"][0]["unlocks"]
    rows = {"bk_food_jumak": {"unlocks": [u for u in cur if u not in ids] + ids}}
    bk = json.loads((ROOT / "data" / "15_recipe_books.json").read_text(encoding="utf-8"))["books"]
    gcur = [b for b in bk if b["id"] == GONGBANG][0]["unlocks"]
    cids = [c["id"] for c in CRAFTS] + ["mat_charcoal"]
    rows[GONGBANG] = {"unlocks": [u for u in gcur if u not in cids] + cids}
    rows["mat_charcoal"] = {"craft": {"book": GONGBANG, "facility": "gongbang", "materials": [{"id": "mat_firewood", "qty": 2}]}}
    return {"_about": "tools/gen_daily.py 가 만든 파일(일상 재료·요리).", "rows": rows, "add": add}


def apply_now(ov):
    sys.path.insert(0, str(ROOT / "tools"))
    from common import load, save
    from overrides import get_path, leaves, row_index, set_path
    names = sorted(p.name for p in (ROOT / "data").glob("*.json"))
    docs = {fn: load(fn) for fn in names}
    dirty = set()
    gone = {"food_jogeong"}  # 이미 있던 조청(food_jocheong)과 겹쳐 뺀 id — 지난번 반영분을 치운다
    for fn in docs:
        for key, v in docs[fn].items():
            if isinstance(v, list):
                docs[fn][key] = [r for r in v if not (isinstance(r, dict) and r.get("id") in gone and r.get("generated") == "override")]
    for sk, rows in ov["add"].items():
        fn, _, key = sk.partition(":")
        new_ids = {x["id"] for x in rows}
        docs[fn][key] = [r for r in docs[fn][key] if not (r.get("generated") == "override" and r.get("id") in new_ids)]
        for r in rows:
            docs[fn][key].append({**r, "generated": "override"})
        dirty.add(fn)
    idx = row_index(docs)
    for rid, patch in ov["rows"].items():
        fn, _, row = idx[rid]
        for path, val in leaves(patch):
            if get_path(row, path) != val:
                set_path(row, path, val)
                dirty.add(fn)
    for fn in sorted(dirty):
        save(fn, docs[fn])
    print("반영", sorted(dirty))


if __name__ == "__main__":
    ov = build()
    OUT.write_text(json.dumps(ov, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("추가", {k: len(v) for k, v in ov["add"].items()})
    if "--now" in sys.argv:
        apply_now(ov)
