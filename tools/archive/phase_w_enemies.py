#!/usr/bin/env python3
"""Phase W: 새 원종 + 변형 적(색·옷·무기가 다른 강화종/정예) + 적 설명.
원천 data_src/phase_w_enemies.json (여러 번 실행해도 같음).
"""
import copy
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import SRC, load, save  # noqa: E402

FLEE = {1: 0.95, 2: 0.85, 3: 0.8, 4: 0.77, 5: 0.76}


def gimmick(kind: str, tier: int, creature: str) -> dict:
    """원천은 이름만 적는다 → 전투가 읽는 형식으로."""
    extra = {"lure": {"item": "food_boar" if creature == "beast" else "food_buckwheat", "qty": 1},
             "bribe": {"money": 80 * tier},
             "persuade": {"min_rank": tier},
             "purify": {"minigame": "rhythm"},
             "riddle": {"minigame": "mg_dokkaebi_riddle"},
             "debate": {"minigame": "mg_three_teachings"}}[kind]
    return {"type": kind, **extra, "result": "surrender"}


def new_base(n: dict, rows: list) -> dict:
    """같은 종류·가까운 등급의 기존 적을 틀로 삼아 빠진 칸(전투 배율·동료화 등)을 채운다."""
    pool = [e for e in rows if e["kind"] == n["kind"] and not e.get("boss_tier") and not e.get("quest_only")]
    tmpl = min(pool or [e for e in rows if not e.get("boss_tier")], key=lambda e: abs(e["tier"] - n["tier"]))
    e = copy.deepcopy(tmpl)
    for k in ("quest_only", "generated", "enrage", "boss_tier", "gimmicks", "desc"):
        e.pop(k, None)
    for k in ("id", "name", "desc", "kind", "tier", "element", "yu_bul_seon_type", "hp", "atk", "def", "speed", "res", "skills", "drops"):
        e[k] = n[k]
    boss = n["enemy_tier"] == "BOSS"
    e["enemy_tier"] = "NORMAL" if boss else n["enemy_tier"]
    e["flee_rate"] = 0.0 if boss else FLEE[n["tier"]]
    e["capturable"] = not boss
    if boss:
        e["boss_tier"] = n["tier"]
    if n.get("gimmicks"):
        e["gimmicks"] = [gimmick(g, n["tier"], n["kind"]) for g in n["gimmicks"]]
    e["lore_tag"] = "창작"
    e["spawn_conditions"] = {"regions": n["regions"], "terrains": n["terrains"], "allowed_time": n["allowed_time"]}
    e["phase_w"] = True
    return e


W = json.loads((SRC / "phase_w_enemies.json").read_text(encoding="utf-8"))
doc = load("12_enemies.json")
rows = [e for e in doc["enemies"] if not e.get("variant_of") and not e.get("phase_w")]
original = list(rows)
rows += [new_base(n, original) for n in W.get("new_enemies", [])]
by_id = {e["id"]: e for e in rows}
for eid, text in W["base_desc"].items():
    by_id[eid]["desc"] = text
for v in W["variants"]:
    base, g = by_id[v["base"]], W["grades"][v["grade"]]
    e = copy.deepcopy(base)
    for k in ("quest_only", "generated", "phase_w"):
        e.pop(k, None)
    e.update({"id": v["id"], "name": v["name"], "desc": v["desc"], "variant_of": v["base"], "enemy_tier": g["tier_tag"], "lore_tag": "창작"})
    for k in ("hp", "atk", "def", "speed"):
        e[k] = int(round(base[k] * g[k]))
    e["drops"] = [dict(d, rate=round(min(0.9, d["rate"] * g["drop"]), 3)) for d in base.get("drops", [])]
    if v.get("extra_skill") and v["extra_skill"] not in e["skills"]:
        e["skills"] = e["skills"] + [v["extra_skill"]]
    if v.get("element"):
        e["element"] = v["element"]
    e["spawn_conditions"] = dict(e["spawn_conditions"], regions=v["regions"])
    rows.append(e)
doc["enemies"] = rows
save("12_enemies.json", doc)
print(f"Phase W: 새 원종 {len(W.get('new_enemies', []))}종 · 변형 {len(W['variants'])}종 · 전체 {len(rows)}종")
