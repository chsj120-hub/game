#!/usr/bin/env python3
"""적 데이터 정리 문서(다른 AI 에게 추가 추천을 받을 때 붙여 넣는 용) → docs/적_데이터_AI용.md"""
import collections
import json
import statistics
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import ROOT, load  # noqa: E402

E = load("12_enemies.json")["enemies"]
SK = {s["id"]: s for s in load("14_skills.json")["skills"]}
OV = load("00_overview.json")
R = load("regions.json")
regions = {r["id"]: r.get("name", r["id"]) for r in R.get("regions", [])}
names = {}
for fn in ("02_equipment.json", "03_specialties.json", "04_food_staples.json", "05_materials.json", "15_recipe_books.json"):
    for v in load(fn).values():
        if isinstance(v, list):
            names.update({r["id"]: r.get("name", r["id"]) for r in v if isinstance(r, dict) and "id" in r})
normal = [e for e in E if not e.get("boss_tier")]
base = [e for e in E if not e.get("variant_of")]
KINDS = ["human", "beast", "yokai", "ghost", "dragon"]
TERR = ["road", "mountain", "water", "trail", "village_outskirt"]


def regs(e):
    r = e["spawn_conditions"].get("regions", ["*"])
    return list(regions) if "*" in r else r


def table(head, rows):
    return ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)] + ["| " + " | ".join(str(c) for c in row) + " |" for row in rows]


out = ["# 조선 팔도 RPG — 적 데이터 정리 (AI 입력용)", "",
       "자동 생성: `python tools/enemy_report.py`. 1861년 조선 배경, 설화·역사 바탕의 턴제 전투 게임이다.", "",
       "## 1. 부탁하는 일", "",
       "1. 아래 **부족한 곳(§3)** 을 채울 새 적을 추천한다. 조선·한국 설화, 민담, 실록의 도적·외적, 한반도 동물에서 찾고 근거(출처)를 함께 적는다.",
       "2. 기존 적의 변형(색·옷·무기만 다른 강화종/정예)도 추천할 수 있다. 아직 변형이 없는 적을 우선한다.",
       "3. 답은 **§6 의 JSON 형식 그대로**만 준다. id 는 겹치지 않는 `en_영문_소문자`.",
       "4. 받은 `variants` 와 `base_desc` 는 `data_src/phase_w_enemies.json` 에 바로 넣을 수 있고, `new_enemies` 는 게임 형식으로 옮기는 작업을 한 번 거친다.", "",
       "## 2. 필드 뜻", ""]
out += table(["필드", "뜻 / 가능한 값"], [
    ["kind", "human(사람) · beast(짐승) · yokai(요괴) · ghost(귀신) · dragon(용·이무기)"],
    ["tier", "1~5 (플레이어 신분 등급 ±1 인 적만 출현)"],
    ["enemy_tier", "NORMAL · ELITE"],
    ["element", " · ".join(sorted({e["element"] for e in E}))],
    ["yu_bul_seon_type", "유불선 상성: yu > bul > seon > yu, 없으면 none"],
    ["res", "원소 저항. 음수 = 약점. 예 {\"fire\": -0.2}"],
    ["hp / atk / def / speed", "아래 등급별 기준 참고"],
    ["skills", "§5 의 id 에서 1~3개 (새 기술이 필요하면 new_skill_idea 에 글로 설명)"],
    ["gimmicks", "싸우지 않고 물리치는 방법, 하나 이상: persuade(min_rank) · bribe(money) · lure/ward(item·qty·clue) · purify/riddle/debate(minigame). 모두 note(전승 한 줄)를 쓴다. docs/적_등장_규칙.md 10번"],
    ["terrains", " · ".join(TERR)],
    ["allowed_time", "ANY · NIGHT_ONLY"],
    ["regions", "§3 의 MAP_ id 목록, 전국이면 [\"*\"]"],
    ["flee_rate", "도망 성공률 %s~%s" % tuple(OV["battle"]["flee_normal"])],
])
out += ["", "### 등급별 수치 기준 (보스 제외, 중앙값)", ""]
rows = []
for t in range(1, 6):
    for g in ("NORMAL", "ELITE"):
        xs = [e for e in normal if e["tier"] == t and e["enemy_tier"] == g]
        if xs:
            rows.append([t, g, len(xs)] + [int(statistics.median(e[k] for e in xs)) for k in ("hp", "atk", "def", "speed")])
out += table(["tier", "enemy_tier", "수", "hp", "atk", "def", "speed"], rows)

out += ["", "## 3. 부족한 곳", "", "### 권역별 출현 적 수 (전국 출현 포함, 괄호 = 그 권역에만 사는 고유 원종)", ""]
rows = []
for rid, nm in regions.items():
    xs = [e for e in normal if rid in regs(e)]
    own = [e for e in xs if not e.get("variant_of") and "*" not in e["spawn_conditions"].get("regions", ["*"])]
    c = collections.Counter(e["kind"] for e in xs)
    w = sum(1 for e in xs if "water" in e["spawn_conditions"].get("terrains", []))
    rows.append([rid, nm, f"{len(xs)} ({len(own)})"] + [c[k] for k in KINDS] + [w])
out += table(["권역", "이름", "적(고유)"] + KINDS + ["물가"], rows)
out += ["", "### 등급 × 종류 (원종만)", ""]
out += table(["tier"] + KINDS, [[t] + [sum(1 for e in base if e["tier"] == t and e["kind"] == k and not e.get("boss_tier")) for k in KINDS] for t in range(1, 6)])
night = [e["name"] for e in normal if e["spawn_conditions"].get("allowed_time") == "NIGHT_ONLY"]
season = [e["name"] for e in normal if e["spawn_conditions"].get("seasonal_trigger")]
terr = collections.Counter(t for e in normal for t in e["spawn_conditions"].get("terrains", []))
elem = collections.Counter(e["element"] for e in normal)
out += ["", f"- 지형별: " + ", ".join(f"{t} {terr[t]}" for t in TERR),
        f"- 원소별: " + ", ".join(f"{k} {v}" for k, v in elem.most_common()),
        f"- 밤에만 나오는 적 {len(night)}종: " + ", ".join(night),
        f"- 특정 절기에만 나오는 적 {len(season)}종" + (": " + ", ".join(season) if season else ""),
        "- 표에서 숫자가 0~1인 칸, 고유 원종이 적은 권역, 4~5등급의 짐승·사람, 절기 한정 적이 우선 보강 대상이다.", ""]

out += ["## 4. 현재 적 전체", ""]
varn = collections.defaultdict(list)
for e in E:
    if e.get("variant_of"):
        varn[e["variant_of"]].append(f"{e['name']}({e['enemy_tier'][0]})")
out += table(["id", "이름", "kind", "tier", "등급", "element", "지역", "지형", "변형"],
             [[e["id"], e["name"], e["kind"], e["tier"], "BOSS" if e.get("boss_tier") else e["enemy_tier"], e["element"],
               ",".join(r.replace("MAP_", "") for r in e["spawn_conditions"].get("regions", ["*"])),
               ",".join(e["spawn_conditions"].get("terrains", [])), ", ".join(varn.get(e["id"], []))] for e in base])
nodesc = [f"`{e['id']}` {e['name']}" for e in base if not e.get("desc")]
if nodesc:
    out += ["", f"### 설명(desc)이 아직 없는 원종 {len(nodesc)}종 — 같은 말투(꾸미는 말 + 한두 문장)로 써 주면 좋다", "", ", ".join(nodesc),
            "", "답에는 `\"base_desc\": {\"en_id\": \"설명\"}` 으로 함께 넣는다."]
used = sorted({s for e in E for s in e["skills"]})
out += ["", "## 5. 쓸 수 있는 id", "", "### 적 기술", ""]
out += table(["id", "이름", "원소", "설명"], [[s, SK[s]["name"], SK[s].get("element", ""), str(SK[s].get("desc", "")).replace("\n", " ")] for s in used])
drops = sorted({d["id"] for e in E for d in e.get("drops", [])})
out += ["", "### 전리품 (drops)", "", ", ".join(f"`{d}` {names.get(d, '')}" for d in drops)]
example = {"new_enemies": [{
    "id": "en_example", "name": "수식어가 붙은 이름", "desc": "한두 문장 설명(생김새·성격을 꾸미는 말과 함께)",
    "look": "English visual description for sprite generation (body shape, colors, weapon; say 'on four legs' for animals)",
    "source": "설화·문헌 근거", "kind": "beast", "tier": 2, "enemy_tier": "NORMAL", "element": "none", "yu_bul_seon_type": "none",
    "hp": 160, "atk": 25, "def": 14, "speed": 90, "res": {}, "skills": ["sk_en_bite"],
    "gimmicks": [{"type": "lure", "item": "item_bait", "qty": 4, "clue": "먹이 냄새", "note": "이 물건이 통하는 까닭을 전승에 맞춰 한 줄로"}],
    "drops": [{"id": drops[0], "rate": 0.3}], "regions": ["MAP_03"], "terrains": ["mountain"], "allowed_time": "ANY", "new_skill_idea": ""}],
    "variants": [{"id": "en_tiger_example", "base": "en_tiger", "name": "수식어가 붙은 이름", "grade": "sim 또는 elite",
                  "regions": ["MAP_14"], "look": "what changes: fur/clothes color, weapon", "desc": "한두 문장 설명", "extra_skill": "elite 만, §5 의 id"}]}
out += ["", "## 6. 답 형식", "", "```json", json.dumps(example, ensure_ascii=False, indent=1), "```", ""]
(ROOT / "docs/적_데이터_AI용.md").write_text("\n".join(out), encoding="utf-8")
print("적", len(E), "원종", len(base), "→ docs/적_데이터_AI용.md")
