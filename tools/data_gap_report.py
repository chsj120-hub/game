"""부족한 데이터 점검 → docs/데이터_보강_AI용.md (제미나이에게 그대로 건네는 파일).

python tools/data_gap_report.py      data/ 는 읽기만 한다.
"""
import json
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs/데이터_보강_AI용.md"


def load(name):
    return json.loads((ROOT / "data" / name).read_text(encoding="utf-8"))


SHEETS = {  # 이름: (파일, 키)
    "장비": ("02_equipment.json", "items"),
    "특산품": ("03_specialties.json", "specialties"),
    "식량·음식 재료": ("04_food_staples.json", "foods"),
    "재료": ("05_materials.json", "materials"),
    "생활 행장": ("06_life_gear.json", "life_gear"),
    "탈것": ("07_mounts.json", "mounts"),
    "포획 도구": ("08_capture_tools.json", "tools"),
    "탕약(소모품)": ("09_herbal_recipes.json", "recipes"),
    "약초": ("10_herbs.json", "herbs"),
    "요리(소모품)": ("11_food_recipes.json", "recipes"),
}
rows = {k: load(f)[key] for k, (f, key) in SHEETS.items()}
enemies = load("12_enemies.json")["enemies"]
heritage = load("01_heritage.json")["heritage"]
companions = load("13_companions.json")["companions"]
world = load("regions.json")
regions = world["regions"]
node_region = {n["id"]: n.get("region") for n in world["nodes"]}


def has_icon(r):
    a = ROOT / "assets/icons"
    if r.get("icon") and (a / "common" / str(r["icon"])).exists():
        return True
    if (a / "items" / f"{r['id']}.png").exists():
        return True
    return bool(r.get("icon_item")) and (a / "items" / f"{r['icon_item']}.png").exists()


def table(head, body):
    out = ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)]
    out += ["| " + " | ".join(str(c) for c in line) + " |" for line in body]
    return "\n".join(out)


def names(lst):
    return ", ".join(f"{r['name']}(`{r['id']}`)" for r in lst) if lst else "없음"


# ---------------------------------------------------------------- 1. 지역별
cnt = defaultdict(Counter)
for r in rows["특산품"]:
    cnt[r.get("region")]["sp"] += 1
for sheet, key in [("식량·음식 재료", "food"), ("재료", "mat"), ("약초", "herb")]:
    for r in rows[sheet]:
        for g in r.get("regions") or []:
            cnt[g][key] += 1
for r in heritage:
    cnt[r.get("region")]["her"] += 1
for r in enemies:
    for g in (r.get("spawn_conditions") or {}).get("regions", []):
        cnt[g]["en"] += 1
for r in companions:
    for g in {node_region.get(n) for n in (r.get("recruit") or {}).get("route", [])}:
        cnt[g]["cp"] += 1
for n in world["nodes"]:
    cnt[n.get("region")]["node"] += 1

COLS = [("node", "거점"), ("her", "유산"), ("sp", "특산품"), ("food", "향토 식재료"), ("mat", "산지 재료"), ("herb", "산지 약초"), ("en", "전용 출현 적"), ("cp", "만나는 동료")]
region_table = table(["지역 id", "이름"] + [c[1] for c in COLS],
                     [[g["id"], g["name"]] + [cnt[g["id"]][c[0]] for c in COLS] for g in regions])
avg = {c[0]: sum(cnt[g["id"]][c[0]] for g in regions) / len(regions) for c in COLS}
thin = []
for g in regions:
    low = [f"{label} {cnt[g['id']][k]}개(평균 {avg[k]:.1f})" for k, label in COLS if k != "node" and cnt[g["id"]][k] < avg[k] * 0.5]
    if low:
        thin.append(f"- **{g['name']}** (`{g['id']}`): " + ", ".join(low))

# ---------------------------------------------------------------- 2. 등급별
TIERS = [1, 2, 3, 4, 5]
tier_table = table(["종류"] + [f"{t}등급" for t in TIERS] + ["합계"],
                   [[k] + [sum(1 for r in v if r.get("tier") == t) for t in TIERS] + [len(v)] for k, v in rows.items()])
slots = sorted({r["slot"] for r in rows["장비"]})
slot_table = table(["장비 칸"] + [f"{t}등급" for t in TIERS],
                   [[s] + [sum(1 for r in rows["장비"] if r["slot"] == s and r.get("tier") == t) for t in TIERS] for s in slots])
lslots = sorted({r["slot"] for r in rows["생활 행장"]})
lslot_table = table(["행장 칸"] + [f"{t}등급" for t in TIERS],
                    [[s] + [sum(1 for r in rows["생활 행장"] if r["slot"] == s and r.get("tier") == t) for t in TIERS] for s in lslots])

# ---------------------------------------------------------------- 3. 빠진 칸
need_desc = ["특산품", "식량·음식 재료", "재료", "약초", "장비"]
missing_table = table(["종류", "전체", "설명(desc) 없음", "그림 없음", "산지(regions) 없음"],
                      [[k, len(v), sum(1 for r in v if not r.get("desc")), sum(1 for r in v if not has_icon(r)),
                        sum(1 for r in v if not r.get("regions") and not r.get("region")) if k in ("식량·음식 재료", "재료", "약초", "특산품") else "-"]
                       for k, v in rows.items()])
desc_lists = []
for k in ["식량·음식 재료", "재료", "약초", "특산품"]:
    lst = [r for r in rows[k] if not r.get("desc")]
    desc_lists.append(f"### {k} — 설명 없는 {len(lst)}개\n{names(lst)}")
eq_nodesc = [r for r in rows["장비"] if not r.get("desc")]

no_origin = []
dropped = {d.get("id") for e in enemies for d in e.get("drops", [])}
for sheet in ["재료", "약초"]:
    for r in rows[sheet]:
        if not r.get("regions") and r["id"] not in dropped:
            no_origin.append(r)


def sample(sheet, pick=None):
    r = pick or max(rows[sheet][:60], key=len)
    return json.dumps(r, ensure_ascii=False)


def with_keys(sheet, *keys):
    for r in rows[sheet]:
        if all(r.get(k) for k in keys):
            return sample(sheet, r)
    return sample(sheet)


existing = "\n".join(f"### {k} ({len(v)})\n" + ", ".join(r["name"] for r in v) for k, v in rows.items() if k != "생활 행장")

doc = f"""# 데이터 보강 요청 (제미나이용)

조선 시대(1861년 무렵) 팔도를 여행하는 게임 「대동여지도 어드벤처」의 아이템 데이터입니다.
아래 표는 지금 있는 데이터를 센 것입니다. **부족한 곳을 자료 검색으로 채워서 JSON 파일로 돌려주세요.**

## 부탁하는 일 (위에서부터)

1. **지역이 얇은 곳 채우기** — 4절의 지역에 그 고장 특산품·향토 식재료·약초·재료를 지역당 3~6개.
   『세종실록지리지』 『신증동국여지승람』 『임원경제지』처럼 근거가 있는 산물을 우선하고, `source_note` 에 근거를 한 줄 적습니다.
2. **등급이 빈 칸 채우기** — 2절 표에서 0이거나 아주 적은 칸. 특히 1등급 요리가 하나도 없고, 4·5등급 식재료·약초·탕약이 거의 없습니다. 4·5등급 무기와 갑옷·신발도 적습니다.
3. **설명(desc) 채우기** — 5절 목록. 한 개당 1~2문장, 쉬운 말, 사실과 지어낸 것을 섞지 않기.
4. **산지 알려주기** — 6절의 재료·약초가 어느 지역에서 났는지 `regions` 로 (근거가 없으면 빼 주세요).
   형식: `"origins": [{{"id": "기존 id", "regions": ["MAP_08"], "source_note": "근거"}}]`

## 돌려줄 형식

파일 하나(`gemini_items.json`)에 아래 모양으로 담아 주세요. 필요 없는 항목은 빈 배열로 둡니다.

```json
{{
  "specialties": [], "foods": [], "materials": [], "herbs": [],
  "equipment": [], "food_recipes": [], "herbal_recipes": [],
  "descriptions": [{{"id": "기존 id", "desc": "설명"}}],
  "origins": []
}}
```

규칙
- 새 id 는 영문 소문자·숫자·밑줄. 앞머리: 특산품 `sp_`, 식재료 `food_`, 재료 `mat_`, 약초 `herb_`, 장비 `eq_`. 요리·탕약은 아래 예시의 앞머리를 따릅니다.
- 이미 있는 이름(7절)은 다시 만들지 않습니다.
- `regions` / `region` 은 4절의 지역 id(`MAP_01`~`MAP_17`)만 씁니다.
- 숫자(값·무게·능력치)는 같은 등급의 기존 것과 비슷하게. 조리법의 재료 id 는 기존 것이나 이번에 같이 만든 것만 씁니다.
- 게임 파일을 직접 고치지 않습니다. 돌려준 파일을 Claude 가 검사해서 넣습니다.

## 항목별 예시 (지금 데이터 그대로)

- 특산품: `{with_keys("특산품", "desc")}`
- 식재료: `{with_keys("식량·음식 재료", "regions", "desc")}`
- 재료: `{with_keys("재료", "regions", "desc")}`
- 약초: `{with_keys("약초", "regions", "desc")}`
- 장비: `{with_keys("장비", "stats", "acquire")}`
- 요리: `{sample("요리(소모품)", rows["요리(소모품)"][0])}`
- 탕약: `{sample("탕약(소모품)", rows["탕약(소모품)"][0])}`

---

## 1. 지역별 개수

{region_table}

## 2. 등급별 개수

{tier_table}

### 장비 칸 × 등급

{slot_table}

### 생활 행장 칸 × 등급

{lslot_table}

## 3. 빠진 정보

{missing_table}

(장비 설명은 {len(eq_nodesc)}개가 비어 있습니다. 장비 설명은 4등급 이상부터 써 주면 됩니다.)

## 4. 얇은 지역 (평균의 절반이 안 되는 항목)

{chr(10).join(thin) if thin else "없음"}

## 5. 설명이 없는 항목

{chr(10).join(desc_lists)}

### 4등급 이상 장비 중 설명 없는 것
{names([r for r in eq_nodesc if (r.get("tier") or 0) >= 4])}

## 6. 산지를 모르는 재료·약초

산지 기록이 없고 적이 떨어뜨리지도 않는 것 {len(no_origin)}개 (상점에서만 구함): {names(no_origin)}

## 7. 이미 있는 이름 (중복 금지)

{existing}
"""

OUT.write_text(doc, encoding="utf-8")
print("저장:", OUT.relative_to(ROOT), f"{len(doc) // 1000}천 자")
print(tier_table)
print(slot_table)
print(missing_table)
print("얇은 지역:\n" + "\n".join(thin))
print("산지없음", len(no_origin))
print(region_table)
