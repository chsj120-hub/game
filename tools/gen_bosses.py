#!/usr/bin/env python3
"""새 결전 보스(삼한 황룡·백두 청풍룡)에 전용 기술을 준다 — 지금까지는 천지 흑룡·이무기·산신 기술을 그대로 빌려 썼다.

  python tools/gen_bosses.py        # data_src/overrides/63_boss_skills.json 만들기
  python tools/gen_bosses.py --now  # 지금 data/ 에 바로 반영(overrides.py apply 단독 실행 금지)
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data_src" / "overrides" / "63_boss_skills.json"


def sk(id_, name, target, ap, power, element, aff, cd, eff, desc):
    return {"id": id_, "name": name, "owner": "enemy", "target": target, "ap_cost": ap, "power": power, "element": element,
            "affinity": aff, "cooldown": cd, "effects": eff, "desc": desc}


SKILLS = [
    sk("sk_en_hwangryong_radiance", "창세의 광휘", "enemies", 3, 0.78, "holy", "seon", 1, {"debuff": {"def_pct": -0.1}, "buff_turns": 2},
       "적 전체에게 위력 0.78 타격, 2턴간 방어력 10% 감소. (3AP · 대기 1턴)"),
    sk("sk_en_hwangryong_dive", "황룡 하강", "enemy", 2, 1.5, "holy", "seon", 2, {"def_ignore": 0.2},
       "적 1명에게 위력 1.50 타격, 방어를 20% 꿰뚫는다. (2AP · 대기 2턴)"),
    sk("sk_en_cheongryong_gale", "청풍 돌풍", "enemies", 3, 0.7, "wind", "seon", 1, {"gauge_push": 150},
       "적 전체에게 위력 0.70 타격, 행동 게이지를 150 밀어낸다. (3AP · 대기 1턴)"),
    sk("sk_en_cheongryong_coil", "청룡 휘감기", "enemy", 2, 1.3, "wood", "bul", 1, {"debuff": {"speed_pct": -0.2}, "buff_turns": 2},
       "적 1명에게 위력 1.30 타격, 2턴간 속도 20% 감소. (2AP · 대기 1턴)"),
]


def ward(id_, name, ap, cd, w, desc):
    """보스가 자기에게 거는 방어막 기술(반사·무효·흡수). turns 는 플레이어 차례 한 바퀴 단위."""
    return sk(id_, name, "self", ap, 0.0, "none", "none", cd, {"ward": w}, desc)


def charge(id_, name, ap, cd, to, brk, desc):
    """기 모으기: 다음 차례에 큰 기술(to). 그 사이 최대 체력의 brk 이상 깎으면 끊긴다."""
    return sk(id_, name, "self", ap, 0.0, "none", "none", cd, {"charge": {"skill": to, "break_pct": brk}}, desc)


SKILLS += [
    # 방어막: 반사 / 무효 / 속성 흡수(+상극 속성 약점)
    ward("sk_en_bulgasari_ironeat", "쇠 삼키기", 2, 3, {"type": "absorb", "elem": "metal", "heal": 0.6, "weak": "fire", "weak_mult": 1.5, "turns": 2, "label": "금기 흡수"},
         "2턴간 쇠붙이(금) 속성 공격을 먹어 치워 회복하고, 불 속성에는 약해진다. (2AP · 대기 3턴)"),
    ward("sk_en_imugi_coil", "물비늘 휘감기", 2, 3, {"type": "absorb", "elem": "water", "heal": 0.6, "weak": "earth", "weak_mult": 1.5, "turns": 2, "label": "수기 흡수"},
         "2턴간 물 속성 공격을 빨아들여 회복하고, 흙 속성에는 약해진다. (2AP · 대기 3턴)"),
    ward("sk_en_arang_fade", "원혼 투명화", 2, 3, {"type": "immune", "kinds": ["physical"], "turns": 1, "label": "물리 무효"},
         "1턴간 몸이 흐려져 물리 공격이 통하지 않는다. 도술은 먹힌다. (2AP · 대기 3턴)"),
    ward("sk_en_yeokcheon_reverse", "역천 반격", 2, 4, {"type": "reflect", "pct": 0.4, "turns": 1, "label": "반사"},
         "1턴간 맞은 피해의 40%를 공격자에게 되돌린다(최대 체력의 25%까지). 이때는 공격을 아끼고 방어하자. (2AP · 대기 4턴)"),
    ward("sk_en_hwangryong_mirror", "금빛 거울 비늘", 2, 4, {"type": "reflect", "pct": 0.3, "turns": 1, "label": "반사"},
         "1턴간 맞은 피해의 30%를 공격자에게 되돌린다. (2AP · 대기 4턴)"),
    ward("sk_en_cheongryong_veil", "구름 장막", 2, 3, {"type": "immune", "kinds": ["magic"], "turns": 2, "label": "도술 무효"},
         "2턴간 구름에 감겨 도술(속성 기술)이 통하지 않는다. 무기 공격은 먹힌다. (2AP · 대기 3턴)"),
    ward("sk_en_seolmundae_rock", "돌 몸 굳히기", 2, 4, {"type": "reflect", "pct": 0.3, "turns": 1, "label": "반사"},
         "1턴간 화강암처럼 굳어 맞은 피해의 30%를 되돌린다. (2AP · 대기 4턴)"),
    # 기 모으기 → 큰 일격(끊을 수 있다)
    charge("sk_en_sanshin_gather", "산군의 숨 고르기", 2, 3, "sk_en_sanshin_pounce", 0.10, "몸을 낮추고 숨을 고른다. 다음 차례 큰 일격 — 최대 체력 10% 이상 깎으면 끊긴다. (2AP · 대기 3턴)"),
    sk("sk_en_sanshin_pounce", "산군 내리치기", "enemy", 2, 2.4, "yin", "bul", 0, {"status": {"id": "fear", "turns": 2, "chance": 0.5}}, "적 1명에게 위력 2.40 타격, 50% 공포(2턴). 기 모으기 뒤에만 쓴다."),
    charge("sk_en_heukryong_breath", "천지 숨 들이쉬기", 2, 3, "sk_en_heukryong_blast", 0.12, "천지의 불기운을 들이켠다. 다음 차례 전체 폭발 — 최대 체력 12% 이상 깎으면 끊긴다. (2AP · 대기 3턴)"),
    sk("sk_en_heukryong_blast", "천지 폭룡", "enemies", 2, 1.7, "fire", "seon", 0, {"status": {"id": "burn", "turns": 3, "chance": 0.6}}, "적 전체에게 위력 1.70 타격, 60% 화상(3턴). 기 모으기 뒤에만 쓴다."),
    charge("sk_en_hwangryong_genesis", "창세의 기운 모으기", 2, 3, "sk_en_hwangryong_creation", 0.12, "하늘·땅·사람의 기운을 모은다. 다음 차례 전체 개벽 — 최대 체력 12% 이상 깎으면 끊긴다. (2AP · 대기 3턴)"),
    sk("sk_en_hwangryong_creation", "천지 개벽", "enemies", 2, 1.5, "holy", "seon", 0, {"debuff": {"def_pct": -0.15}, "buff_turns": 2}, "적 전체에게 위력 1.50 타격, 2턴간 방어력 15% 감소. 기 모으기 뒤에만 쓴다."),
    charge("sk_en_haerin_load", "포격 장전", 2, 3, "sk_en_haerin_broadside", 0.12, "대포를 장전한다. 다음 차례 일제 포격 — 최대 체력 12% 이상 깎으면 끊긴다. (2AP · 대기 3턴)"),
    sk("sk_en_haerin_broadside", "일제 포격", "enemies", 2, 1.6, "metal", "none", 0, {"def_ignore": 0.15}, "적 전체에게 위력 1.60 타격, 방어를 15% 꿰뚫는다. 장전 뒤에만 쓴다."),
    charge("sk_en_seolmundae_ready", "오름 들어올리기", 2, 3, "sk_en_seolmundae_hurl", 0.10, "오름 하나를 통째로 들어올린다. 다음 차례 투척 — 최대 체력 10% 이상 깎으면 끊긴다. (2AP · 대기 3턴)"),
    sk("sk_en_seolmundae_hurl", "오름 투척", "enemy", 2, 2.5, "earth", "none", 0, {"def_ignore": 0.2}, "적 1명에게 위력 2.50 타격, 방어를 20% 꿰뚫는다. 들어올린 뒤에만 쓴다."),
]
ROWS = {
    "en_bulgasari": {"pattern": ["sk_en_bulgasari_stomp", "sk_en_bulgasari_ironeat", "sk_en_bulgasari_devour", "basic"],
                     "skills": ["sk_en_bulgasari_stomp", "sk_en_bulgasari_devour", "sk_en_bulgasari_ironeat"]},
    "en_imugi": {"pattern": ["sk_en_imugi_tidal", "sk_en_bite", "sk_en_imugi_coil", "sk_en_bite"],
                 "skills": ["sk_en_imugi_tidal", "sk_en_bite", "sk_en_imugi_coil"]},
    "en_jirisan_sanshin": {"pattern": ["sk_en_sanshin_wrath", "sk_en_bite", "sk_en_sanshin_gather", "sk_en_bite"],
                           "skills": ["sk_en_sanshin_wrath", "sk_en_bite", "sk_en_sanshin_gather"]},
    "en_arang": {"pattern": ["sk_en_arang_wail", "sk_en_arang_fade", "sk_en_wail", "basic"],
                 "skills": ["sk_en_arang_wail", "sk_en_wail", "sk_en_arang_fade"]},
    "en_heukryong": {"pattern": ["sk_en_heukryong_eruption", "sk_en_bite", "sk_en_heukryong_breath", "sk_en_bite"],
                     "skills": ["sk_en_heukryong_eruption", "sk_en_bite", "sk_en_heukryong_breath"]},
    "en_yeokcheon": {"pattern": ["sk_en_yeokcheon_chaos", "sk_en_yeokcheon_reverse", "sk_en_cult_curse", "basic"],
                     "skills": ["sk_en_yeokcheon_chaos", "sk_en_cult_curse", "sk_en_yeokcheon_reverse"]},
    "en_samhan_imperial_dragon": {"pattern": ["sk_en_hwangryong_radiance", "sk_en_hwangryong_dive", "sk_en_hwangryong_mirror", "sk_en_hwangryong_radiance", "sk_en_hwangryong_genesis", "sk_en_hwangryong_dive"],
                                  "skills": ["sk_en_hwangryong_radiance", "sk_en_hwangryong_dive", "sk_en_hwangryong_mirror", "sk_en_hwangryong_genesis", "sk_en_bite"]},
    "en_boss_ganghwa_haerin": {"pattern": ["sk_en_pirate_net", "sk_en_bleed_slash", "sk_en_haerin_load", "sk_en_cavalry_raid"],
                               "skills": ["sk_en_pirate_net", "sk_en_bleed_slash", "sk_en_cavalry_raid", "sk_en_haerin_load"]},
    "en_boss_baekdu_cheongryong": {"pattern": ["sk_en_cheongryong_gale", "sk_en_cheongryong_coil", "sk_en_cheongryong_veil", "sk_en_sanshin_wrath"],
                                   "skills": ["sk_en_cheongryong_gale", "sk_en_cheongryong_coil", "sk_en_sanshin_wrath", "sk_en_cheongryong_veil"]},
    "en_boss_jeju_seolmundae": {"pattern": ["sk_en_stone_slam", "sk_en_imugi_tidal", "sk_en_seolmundae_rock", "sk_en_seolmundae_ready", "sk_en_sanshin_wrath"],
                                "skills": ["sk_en_imugi_tidal", "sk_en_stone_slam", "sk_en_sanshin_wrath", "sk_en_seolmundae_rock", "sk_en_seolmundae_ready"]},
}


# 방어막·기 모으기로 공격 안 하는 차례가 생겨 쉬워진 만큼 공격력 보정(절대값 — 몇 번 --now 해도 누적되지 않게)
ATK = {"en_bulgasari": 125, "en_imugi": 70, "en_jirisan_sanshin": 62, "en_arang": 194, "en_yeokcheon": 175}
HP = {"en_bulgasari": 2700, "en_imugi": 1750, "en_jirisan_sanshin": 2270}  # 싸움이 너무 빨리 끝나지 않게(목표 15~16턴)
for _id, _a in ATK.items():
    ROWS[_id]["atk"] = _a
for _id, _h in HP.items():
    ROWS[_id]["hp"] = _h


# 탐라 설문대 거신: 5등급 결전인데 4등급 수준이라 끝까지 버티지 못했다 → 흑룡·아랑과 같은 급으로 (2026-12-12)
ROWS["en_boss_jeju_seolmundae"].update({"hp": 2900, "atk": 132, "def": 82})


def build():
    return {"_about": "tools/gen_bosses.py 가 만든 파일(새 결전 보스 전용 기술).", "rows": ROWS, "add": {"14_skills.json:skills": SKILLS}}


def apply_now(ov):
    sys.path.insert(0, str(ROOT / "tools"))
    from common import load, save
    from overrides import get_path, leaves, row_index, set_path
    docs = {p.name: load(p.name) for p in sorted((ROOT / "data").glob("*.json"))}
    dirty = set()
    for sk_, rows in ov["add"].items():
        fn, _, key = sk_.partition(":")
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
    if "--now" in sys.argv:
        apply_now(ov)
