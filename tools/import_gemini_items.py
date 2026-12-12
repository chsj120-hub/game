#!/usr/bin/env python3
"""Gemini 가 만든 아이템 묶음(gemini_items.json)을 이 게임의 규칙에 맞춰 overrides 로 만든다.

  python tools/import_gemini_items.py data_src/gemini_import/gemini_items_2026-12-12.json
  python tools/import_gemini_items.py --now  # 만든 60_gemini_items.json 만 지금 data/ 에 반영(아래 설명)

주의: `overrides.py apply` 는 파이프라인 중간 단계용이라 완성된 data/ 에 단독으로 돌리면 동료·스킬 설명 등 뒤 단계 결과를
지웁니다(2026-12-12 확인). 그래서 --now 는 이 파일의 새 행·값만 넣습니다. 다음 파이프라인에서는 overrides 단계가 같은 파일을 읽어 똑같이 넣습니다.

변환 규칙(검증기·게임 규칙에 맞추기)
 - 특산품: 등급사슬 기본품이 없으므로 kind basic·grade 0 으로, 가격은 공식 20*3^(tier-1), line 은 고유값. 노드 id 는 실제 id 로 바로잡음.
 - 1등급 요리는 폐지 규칙이라 2등급으로 올리고 포만감을 키움. 조리서(bk_food_jumak)가 풀어 주도록 unlocks 에 추가.
 - 4·5등급 장비는 상점 판매가 아니라 대장간 제작(acquire.type forge, 조리서·재료·min_rank). 아이콘은 기존 것을 재사용.
 - 4·5등급 재료·약초·식량(산지 있음)은 일반 장터·약방에서 팔지 않으므로(TradeSystem) 채집·사냥으로만 얻는다.
 - descriptions → 기존 아이템 desc(비어 있던 것)를 채움. origins 는 각 행의 regions 와 같아 쓰지 않음.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "data_src" / "overrides" / "60_gemini_items.json"
NODE_FIX = {"ND_11_TOWN_JAERYEON" + "G": "ND_11_TOWN_JAERYEONGHYEONCHISO", "ND_11_TOWN_JAERYEONG": "ND_11_TOWN_JAERYEONGHYEONCHISO"}
ICON = {"bk_mar_hwando": "eq_w2_hwando", "bk_mar_spear": "eq_w3_dangpa", "bk_mar_bow": "eq_w3_hwaseon", "bk_mar_flail": "eq_w3_pyeongon"}


# 점검 결과(Gemini 2026-12-12)에 따른 산지 조정 — MAP_03 강원북·04 강원남·05 충북·06 충남·07 전북·08 전남·09 경북·10 경남·11 황해북·12 황해남·13 평남·14 평북·15 함남·16 함북
REGION_FIX = {"food_wild_leek": ["MAP_01", "MAP_02", "MAP_05", "MAP_06", "MAP_11", "MAP_12"],
              "food_sea_lettuce": ["MAP_07", "MAP_08", "MAP_10", "MAP_11", "MAP_12"],
              "food_sweet_fish": ["MAP_03", "MAP_04", "MAP_09", "MAP_13", "MAP_14"],
              "food_jeju_okdom": ["MAP_17", "MAP_08", "MAP_10"],
              "food_baekdu_snow_pheasant": ["MAP_03", "MAP_14", "MAP_15", "MAP_16"]}


def main(src):
    g = json.loads(Path(src).read_text(encoding="utf-8"))
    add = {}
    sp = []
    for r in g["specialties"]:
        t = int(r["tier"])
        row = {k: v for k, v in r.items() if k not in ("source_note", "line", "kind", "grade", "base_price", "node")}
        row.update({"kind": "basic", "grade": 0, "tier": t, "base_price": 20 * 3 ** (t - 1),
                    "line": "trade_" + r["id"][3:], "node": NODE_FIX.get(r["node"], r["node"]), "note": r.get("source_note", "")})
        sp.append(row)
    add["03_specialties.json:specialties"] = sp
    for sec, fn, key in [("foods", "04_food_staples.json", "foods"), ("materials", "05_materials.json", "materials"), ("herbs", "10_herbs.json", "herbs")]:
        rows = []
        for r in g[sec]:
            row = {k: v for k, v in r.items() if k != "source_note"}
            row["note"] = r.get("source_note", "")
            if sec == "herbs" and int(r["tier"]) >= 4:
                row["source"] = "gather"  # 4·5등급 약초는 약방에서 팔지 않으므로 산지에서 채집(등급 ≤ 계급+1)
            if sec == "materials":
                row.pop("kind", None)  # daily_gather 는 기존 V12 생활 채집물 39종 전용(테스트가 개수를 셈)
            if r["id"] in REGION_FIX:
                row["regions"] = REGION_FIX[r["id"]]
            rows.append(row)
        add[f"{fn}:{key}"] = rows
    eq = []
    for r in g["equipment"]:
        c = r["craft"]
        row = {k: v for k, v in r.items() if k not in ("craft", "acquire")}
        row["icon_item"] = ICON.get(c["book"], "eq_w2_hwando")
        row["acquire"] = {"type": "forge", "book": c["book"], "min_rank": int(r["tier"]), "materials": c["materials"]}
        eq.append(row)
    add["02_equipment.json:items"] = eq
    rec = []
    for r in g["food_recipes"]:
        row = {k: v for k, v in r.items() if k not in ("source_note",)}
        row["note"] = r.get("source_note", "")
        if int(row["tier"]) < 2:  # 1등급 요리 폐지
            row["tier"] = 2
            row["effect"] = {**row["effect"], "satiety": round(row["effect"]["satiety"] * 1.5)}
            row["price"] = max(35, int(row.get("price", 35)))
        rec.append(row)
    add["11_food_recipes.json:recipes"] = rec
    # 조리서가 새 요리를 풀어 줌
    books = json.loads((ROOT / "data" / "15_recipe_books.json").read_text(encoding="utf-8"))["books"]
    unlocks = {}
    for r in rec:
        unlocks.setdefault(r["book"], []).append(r["id"])
    for r in eq:  # 제작 장비는 비전서 unlocks 에 있어야 함(검증기 규칙)
        unlocks.setdefault(r["acquire"]["book"], []).append(r["id"])
    rows = {}
    for b in books:
        if b["id"] in unlocks:
            rows[b["id"]] = {"unlocks": [u for u in b.get("unlocks", []) if u not in unlocks[b["id"]]] + unlocks[b["id"]]}
    for d in g["descriptions"]:
        rows.setdefault(d["id"], {})["desc"] = d["desc"]
    OUT.write_text(json.dumps({"_about": "tools/import_gemini_items.py 가 만든 파일. Gemini 아이템 묶음(2026-12-12).", "rows": rows, "add": add},
                              ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("추가", {k: len(v) for k, v in add.items()}, "· 행 수정", len(rows))


def apply_now():
    sys.path.insert(0, str(ROOT / "tools"))
    from common import load, save
    from overrides import get_path, leaves, row_index, set_path
    ov = json.loads(OUT.read_text(encoding="utf-8"))
    names = sorted(p.name for p in (ROOT / "data").glob("*.json"))
    docs = {fn: load(fn) for fn in names}
    idx = row_index(docs)
    dirty = set()
    for sk, rows in ov["add"].items():
        fn, _, key = sk.partition(":")
        have = {r.get("id") for r in docs[fn][key]}
        docs[fn][key] = [r for r in docs[fn][key] if not (r.get("generated") == "override" and r.get("id") in {x["id"] for x in rows})]
        for r in rows:
            docs[fn][key].append({**r, "generated": "override"})
        dirty.add(fn)
    idx = row_index(docs)
    n = 0
    for rid, patch in ov["rows"].items():
        if rid not in idx:
            continue
        fn, _, row = idx[rid]
        for path, val in leaves(patch):
            if get_path(row, path) != val:
                set_path(row, path, val)
                dirty.add(fn)
                n += 1
    for fn in sorted(dirty):
        save(fn, docs[fn])
    print("반영", sorted(dirty), "· 값", n)


if __name__ == "__main__":
    if sys.argv[1] == "--now":
        apply_now()
    else:
        main(sys.argv[1])
        import gen_affixes  # 60 이 만든 행에 붙는 장비 효과 패치를 다시 합친다(overrides.py 는 rows 패치를 add 보다 먼저 적용)
        gen_affixes.main()
