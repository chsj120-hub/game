"""장비 부가효과·귀한 재료 특성·보스 결전 인스턴스를 만드는 생성기.

  python tools/gen_affixes.py          # data_src/overrides/61_affixes.json 을 만든다
  python tools/gen_affixes.py --now    # 만든 파일만 지금 data/ 에 반영(overrides.py apply 는 중간 단계라 단독으로 돌리면 안 됨)

규칙(사용자 확정, 2026-12-12)
- 유산 장신구: 패시브 스킬(계열·속성·등급에 따라 종류가 갈림). 무형 유산 장신구: 액티브 스킬. 서책: 지식 +1 그대로.
- 퀘스트 4·5등급 24종: 장비마다 고유 패시브(+4·5등급 일부는 고유 액티브).
- 같은 종류(group)는 겹치지 않고 등급(grade)이 높은 것 하나만 켜진다(GameState.gear_skill_ids).
- 제작: 귀한 재료의 craft_trait.fx 가 만드는 장비 종류(무기·방어구·신발·장신구·음식·약제)마다 다른 고정 효과를 준다.
- 상점 장비는 건드리지 않는다(최소 부가효과).
수치는 TIER_M 한 곳에서 바꾼다. 공격력·밸런스가 확정되면 거기서 조정.
"""
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data_src" / "overrides" / "61_affixes.json"


def load(fn):
    return json.loads((ROOT / "data" / fn).read_text(encoding="utf-8"))


TIER_M = {1: 0.015, 2: 0.022, 3: 0.03, 4: 0.04, 5: 0.055}
Q_SCALE = {4: 0.15, 5: 0.5}  # 퀘스트 고유 패시브 수치 배율(등급별, 밸런스 조정용: 4등급 세트가 5등급 보스를 이기지 못하게)
ELEM_KO = {"fire": "화", "water": "수", "wood": "목", "metal": "금", "earth": "토", "holy": "성", "yin": "음", "wind": "풍"}
LABEL = {"atk_pct": "공격", "def_pct": "방어", "res_all": "저항", "crit": "치명", "def_ignore": "방어 관통", "hp_pct": "체력",
         "spd_bonus": "속도", "heal_bonus": "치유량", "skill_power_mult": "공격 기술 위력", "knowledge_xp": "지식 경험", "reputation_gain": "명성"}


def r3(x):
    return round(float(x), 3)


def h(s):
    return int(hashlib.md5(s.encode("utf-8")).hexdigest(), 16)


def pc(x):
    """퍼센트 표기: 정수면 정수, 아니면 소수 첫째 자리."""
    x = round(float(x), 1)
    return str(int(x)) if x == int(x) else str(x)


def desc_passive(p):
    out = []
    for k, v in p.items():
        if k == "skill_power_mult":
            out.append("공격 기술 위력 +%s%%" % pc((v - 1) * 100))
        elif k.startswith("elem_"):
            out.append("%s속성 피해 +%s%%" % (ELEM_KO.get(k[5:], k[5:]), pc(v * 100)))
        elif k in LABEL:
            out.append("%s +%s%%" % (LABEL[k], pc(v * 100)))
    return "패시브: " + " · ".join(out) + "."


SK = {}  # 새 스킬 행


def add_passive(sid, name, eff, group, grade):
    if sid not in SK:
        SK[sid] = {"id": sid, "name": name, "owner": "gear", "target": "self", "ap_cost": 0, "power": 0.0, "element": "none",
                   "affinity": "none", "cooldown": 0, "effects": {"passive": eff}, "desc": desc_passive(eff),
                   "group": group, "grade": grade, "gear_only": True}
    return sid


def flavor_eff(fl, m):
    if fl == "atk": return "기세", {"atk_pct": r3(m)}
    if fl == "def": return "호신", {"def_pct": r3(m)}
    if fl == "res": return "정화", {"res_all": r3(0.8 * m)}
    if fl == "crit": return "예리", {"crit": r3(0.9 * m)}
    if fl == "pierce": return "관통", {"def_ignore": r3(0.9 * m)}
    if fl == "hp": return "원기", {"hp_pct": r3(1.2 * m)}
    if fl == "spd": return "민첩", {"spd_bonus": r3(0.8 * m)}
    if fl == "heal": return "자애", {"heal_bonus": r3(2.0 * m)}
    if fl == "skill": return "숙련", {"skill_power_mult": r3(1 + 1.2 * m)}
    if fl.startswith("elem_"):
        e = fl[5:]
        return ELEM_KO[e] + "기", {fl: r3(1.5 * m)}
    raise KeyError(fl)


def pas(fl, t):
    """계열 패시브(공유 행). 같은 계열은 group 이 같아 높은 등급 하나만 켜진다."""
    nm, eff = flavor_eff(fl, TIER_M[t])
    return add_passive("sk_pas_gx_%s_%d" % (fl, t), "%s %d등" % (nm, t), eff, "gx_" + fl, t * 10)


def pas_q(item_id, name, eff, group_fl, tier):
    """퀘스트 장비 고유 패시브. group 은 계열과 같아 같은 효과끼리 겹치지 않되, 고유라 같은 등급 계열보다 우선."""
    qs = Q_SCALE.get(tier, 0.5)
    eff = {k: (r3(1 + (v - 1) * qs) if k == "skill_power_mult" else r3(v * qs)) for k, v in eff.items()}
    return add_passive("sk_pq_" + item_id, name, eff, "gx_" + group_fl, tier * 10 + 1)


def add_active(sid, name, power, ap, cd, elem, aff, effects, group, grade, target="enemy", desc=None):
    if sid in SK:
        return sid
    d = desc
    if d is None:
        bits = []
        if power > 0:
            bits.append("위력 %.2f" % power)
        bits += ["%dAP" % ap, "대기 %d턴" % cd]
        d = "%s (%s)" % (name, " · ".join(bits))
    SK[sid] = {"id": sid, "name": name, "owner": "gear", "target": target, "ap_cost": ap, "power": power, "element": elem,
               "affinity": aff, "cooldown": cd, "effects": effects, "desc": d, "group": group, "grade": grade, "gear_only": True}
    return sid


# ------------------------------------------------------------------ 귀한 재료 고정 특성 (장비 종류마다 다르게)
def build_materials():
    # 귀한 재료가 쓰는 액티브(무기용)
    add_active("sk_gx_meteor_fall", "운철 낙성", 1.9, 3, 2, "metal", "weapon", {"def_ignore": 0.2}, "act_burst", 50)
    add_active("sk_gx_cheongi_thunder", "천기 뇌정", 2.0, 3, 2, "wind", "weapon", {"status": {"id": "stun", "turns": 1, "chance": 0.4}}, "act_burst", 50)
    add_active("sk_gx_dragon_roar", "천룡 포효", 2.1, 3, 3, "fire", "weapon", {"def_ignore": 0.15, "status": {"id": "burn", "turns": 2, "chance": 0.6}}, "act_burst", 50)
    add_active("sk_gx_cheongdong_toll", "고동 타종", 1.45, 2, 1, "metal", "weapon", {"status": {"id": "stun", "turns": 1, "chance": 0.3}}, "act_burst", 40)
    add_active("sk_gx_imugi_tide", "용린 해일", 1.5, 2, 1, "water", "weapon", {"status": {"id": "frost", "turns": 2, "chance": 0.4}}, "act_burst", 40)
    rows = {}

    def trait(prefix, stats, fx):
        return {"craft_trait": {"prefix": prefix, "stats": stats, "fx": fx}}

    def fxset(w=None, a=None, s=None, c=None):
        fx = {}
        for key, v in (("weapon", w), ("armor", a), ("shoes", s), ("accessory", c)):
            if v:
                fx[key] = v
        return fx

    P = lambda fl, t: pas(fl, t)
    rows["mat_meteor_iron"] = trait("운철의", {"atk": 4, "def_ignore": 0.06}, fxset(
        {"active": "sk_gx_meteor_fall", "passive": P("skill", 5)}, {"passive": P("def", 5)}, {"passive": P("spd", 5)}, {"passive": P("pierce", 5)}))
    rows["mat_sarira_crystal"] = trait("사리의", {"res": 0.05, "hp": 12}, fxset(
        {"element": "holy", "passive": P("heal", 4)}, {"passive": P("res", 4)}, {"passive": P("hp", 4)}, {"passive": P("heal", 4)}))
    rows["mat_cinnabar"] = trait("주사의", {"atk": 3, "res": 0.03}, fxset(
        {"element": "fire", "passive": P("elem_fire", 4)}, {"passive": P("res", 4)}, {"passive": P("spd", 4)}, {"passive": P("crit", 4)}))
    rows["mat_samhan_cheongdong_ingot"] = trait("고동의", {"def": 3, "hp": 10}, fxset(
        {"element": "metal", "active": "sk_gx_cheongdong_toll"}, {"passive": P("def", 4)}, {"passive": P("hp", 4)}, {"passive": P("pierce", 4)}))
    rows["mat_baekdu_cheongi_iron"] = trait("천기의", {"atk": 4, "crit": 0.04}, fxset(
        {"element": "wind", "active": "sk_gx_cheongi_thunder", "passive": P("skill", 5)}, {"passive": P("res", 5)}, {"passive": P("spd", 5)}, {"passive": P("crit", 5)}))
    rows["mat_ox_horn"] = trait("강직한", {"atk": 2}, fxset({"passive": P("atk", 3)}, {"passive": P("def", 3)}))
    rows["mat_celadon_clay"] = trait("비색의", {"res": 0.04}, fxset(None, {"passive": P("res", 3)}, None, {"passive": P("res", 3)}))
    rows["mat_mother_of_pearl"] = trait("영롱한", {"crit": 0.03}, fxset(None, None, None, {"passive": P("elem_water", 3)}))
    rows["mat_rock_salt"] = trait("정화의", {"res": 0.03}, fxset(None, {"passive": P("res", 3)}, None, {"passive": P("heal", 3)}))
    # 이미 특성이 있는 귀한 재료에는 fx 만 덧붙인다
    fxonly = {
        "mat_gold": fxset({"passive": P("skill", 4)}, {"passive": P("def", 4)}, {"passive": P("spd", 4)}, {"passive": P("atk", 4)}),
        "mat_black_iron": fxset({"passive": P("pierce", 4)}, {"passive": P("def", 4)}, {"passive": P("hp", 4)}),
        "mat_imugi_scale": fxset({"element": "water", "active": "sk_gx_imugi_tide"}, {"passive": P("hp", 4)}, {"passive": P("spd", 4)}, {"passive": P("res", 4)}),
        "mat_dragon_scale": fxset({"element": "fire", "active": "sk_gx_dragon_roar", "passive": P("skill", 5)}, {"passive": P("def", 5)}, {"passive": P("hp", 5)}, {"passive": P("skill", 5)}),
        "mat_rosewood": fxset({"passive": P("crit", 4)}, None, None, {"passive": P("res", 4)}),
        "mat_tiger_hide": fxset({"passive": P("atk", 3)}, {"passive": P("def", 3)}),
    }
    for k, fx in fxonly.items():
        rows[k] = {"craft_trait": {"fx": fx}}
    # 음식·약제: 먹을 때 전투 버프가 더 붙는다
    herb_fx = {
        "herb_nokyong": {"atk_pct": 0.08}, "herb_uhwang": {"res_all": 0.08}, "herb_sahyang": {"crit": 0.05},
        "herb_sansam": {"atk_pct": 0.08, "def_pct": 0.08, "hp_pct": 0.08}, "herb_ungdam": {"def_pct": 0.1},
        "herb_yongnoehyang": {"res_all": 0.1}, "herb_dongchunghacho": {"atk_pct": 0.1}, "herb_seorak_hwanggi": {"hp_pct": 0.08},
        "herb_cheongi_seoncho": {"res_all": 0.08, "spd_bonus": 0.05},
    }
    foods = load("04_food_staples.json")["foods"]
    cyc = [{"def_pct": 0.1}, {"atk_pct": 0.08}, {"res_all": 0.08}, {"hp_pct": 0.08}]
    for f in foods:
        if int(f.get("tier", 1)) >= 4:
            herb_fx.setdefault(f["id"], cyc[h(f["id"]) % 4])
    for hid, buff in herb_fx.items():
        rows[hid] = {"craft_trait": {"fx": {
            "food": {"buff": {**buff, "duration_battles": 3}, "note": "귀한 기운이 전투 버프로 더해진다"},
            "medicine": {"buff": {**buff, "duration_battles": 3}, "note": "귀한 약기운이 전투 버프로 더해진다"}}}}
    return rows


# ------------------------------------------------------------------ 퀘스트 4·5등급 고유 효과
def build_quest(eq):
    rows = {}
    A = add_active
    spec = {}
    # (passive 이름, 효과, 그룹, [액티브 인자]) — 액티브는 있을 때만
    spec["eq_yu_weapon_4"] = ("참사의 기세", {"atk_pct": 0.06}, "atk", ("참사 일섬", 1.7, 2, 1, "metal", "yu", {"def_ignore": 0.25}, "act_burst", "enemy"))
    spec["eq_yu_weapon_5"] = ("용천의 숙련", {"skill_power_mult": 1.09, "crit": 0.04}, "skill", ("용천 승천검", 2.2, 3, 2, "metal", "yu", {"def_ignore": 0.3}, "act_burst", "enemy"))
    spec["eq_yu_armor_4"] = ("두석 호신", {"def_pct": 0.08}, "def", None)
    spec["eq_yu_armor_5"] = ("용린 호신", {"def_pct": 0.11, "hp_pct": 0.05}, "def", ("용린 방진", 0.0, 3, 4, "none", "none", {"buff": {"def_pct": 0.25, "res_all": 0.15}, "buff_turns": 3}, "act_guard", "self"))
    spec["eq_yu_shoes_4"] = ("흑피 질주", {"spd_bonus": 0.07}, "spd", None)
    spec["eq_yu_shoes_5"] = ("청룡 질주", {"spd_bonus": 0.1, "crit": 0.03}, "spd", ("청룡 질풍", 0.0, 2, 3, "none", "none", {"buff": {"speed_pct": 0.2}, "buff_turns": 3, "gauge_boost": 200}, "act_speed", "self"))
    spec["eq_yu_accessory_4"] = ("수군 지휘", {"def_ignore": 0.06}, "pierce", None)
    spec["eq_yu_accessory_5"] = ("어보의 위엄", {"def_ignore": 0.09, "atk_pct": 0.04}, "pierce", ("어명 호령", 0.0, 3, 4, "none", "none", {"buff": {"atk_pct": 0.2, "def_pct": 0.15}, "buff_turns": 3}, "act_rally", "self"))
    spec["eq_bul_weapon_4"] = ("금강의 기세", {"atk_pct": 0.06}, "atk", ("금강 항마", 1.5, 2, 1, "holy", "bul", {"stun_turns": 1, "stun_kinds": ["ghost", "yokai"]}, "act_burst", "enemy"))
    spec["eq_bul_weapon_5"] = ("항마의 숙련", {"skill_power_mult": 1.09, "res_all": 0.04}, "skill", ("항마 대원력", 2.0, 3, 2, "holy", "bul", {"def_ignore": 0.25, "stun_turns": 1, "stun_kinds": ["ghost", "yokai"]}, "act_burst", "enemy"))
    spec["eq_bul_armor_4"] = ("승군 호법", {"res_all": 0.09}, "res", None)
    spec["eq_bul_armor_5"] = ("금란의 자비", {"res_all": 0.12, "def_pct": 0.05}, "res", ("금란 대자비", 0.0, 3, 4, "holy", "bul", {"party_heal_pct": 0.15, "cleanse": True}, "act_heal", "allies"))
    spec["eq_bul_shoes_4"] = ("행각의 원기", {"hp_pct": 0.08}, "hp", None)
    spec["eq_bul_shoes_5"] = ("달마의 원기", {"hp_pct": 0.11, "def_pct": 0.04}, "hp", ("면벽 정진", 0.0, 2, 4, "none", "none", {"buff": {"def_pct": 0.3}, "buff_turns": 3, "taunt_turns": 2}, "act_guard", "self"))
    spec["eq_bul_accessory_4"] = ("사리의 자애", {"heal_bonus": 0.15}, "heal", None)
    spec["eq_bul_accessory_5"] = ("진신의 자애", {"heal_bonus": 0.22, "res_all": 0.05}, "heal", ("사리 광명", 0.0, 3, 5, "holy", "bul", {"party_heal_pct": 0.2, "cleanse": True}, "act_heal", "allies"))
    spec["eq_seon_weapon_4"] = ("칠성의 예기", {"crit": 0.07}, "crit", ("칠성 북두", 1.55, 2, 1, "wind", "seon", {"crit_bonus": 0.15}, "act_burst", "enemy"))
    spec["eq_seon_weapon_5"] = ("태을의 숙련", {"skill_power_mult": 1.09, "crit": 0.05}, "skill", ("태을 뇌정", 2.1, 3, 2, "holy", "seon", {"def_ignore": 0.15, "status": {"id": "stun", "turns": 1, "chance": 0.35}}, "act_burst", "enemy"))
    spec["eq_seon_armor_4"] = ("학창의 풍류", {"elem_wind": 0.1}, "elem_wind", None)
    spec["eq_seon_armor_5"] = ("우의의 풍류", {"elem_wind": 0.14, "res_all": 0.06}, "elem_wind", ("우화등선", 0.0, 2, 4, "wind", "seon", {"buff": {"res_all": 0.2, "speed_pct": 0.15}, "buff_turns": 3}, "act_guard", "self"))
    spec["eq_seon_shoes_4"] = ("운혜의 걸음", {"spd_bonus": 0.08}, "spd", None)
    spec["eq_seon_shoes_5"] = ("축지의 걸음", {"spd_bonus": 0.12, "crit": 0.03}, "spd", ("축지법", 0.0, 2, 3, "wind", "seon", {"buff": {"speed_pct": 0.25}, "buff_turns": 3, "gauge_boost": 300}, "act_speed", "self"))
    spec["eq_seon_accessory_4"] = ("호로의 원기", {"hp_pct": 0.07}, "hp", None)
    spec["eq_seon_accessory_5"] = ("선도의 원기", {"hp_pct": 0.1, "heal_bonus": 0.1}, "hp", ("반도 선과", 0.0, 2, 3, "holy", "seon", {"heal_pct": 0.3}, "act_heal", "ally"))
    by = {e["id"]: e for e in eq}
    for iid, (pname, eff, grp, act) in spec.items():
        if iid not in by:
            print("없는 장비", iid)
            continue
        t = by[iid]["tier"]
        gs = {"passive": pas_q(iid, pname, eff, grp, t)}
        if act:
            nm, pw, ap, cd, el, af, ef, gr, tg = act
            gs["active"] = A("sk_gq_" + iid, nm, pw, ap, cd, el, af, ef, gr, t * 10 + 1, tg)
        rows[iid] = {"granted_skills": gs}
    return rows


# ------------------------------------------------------------------ 유산 장비
def build_heritage(eq, heritage):
    rows = {}
    her = {x["id"]: x for x in heritage}
    pools = {"yu": ["def", "res", "pierce", "atk"], "bul": ["res", "hp", "heal", "def"], "seon": ["crit", "spd", "atk", "pierce"]}
    default_pool = ["atk", "hp", "crit", "def", "spd", "res"]
    w_acts = {3: [("sk_gx_w3_slash", "호국 일섬", 1.35, "metal", {"status": {"id": "bleed", "turns": 2, "chance": 0.45}}),
                  ("sk_gx_w3_flame", "화룡 화염참", 1.3, "fire", {"status": {"id": "burn", "turns": 2, "chance": 0.5}}),
                  ("sk_gx_w3_frost", "한파 도강", 1.3, "water", {"status": {"id": "frost", "turns": 2, "chance": 0.4}})],
              4: [("sk_gx_w4_pierce", "관갑 철추", 1.6, "metal", {"def_ignore": 0.25}),
                  ("sk_gx_w4_holy", "벽사 일섬", 1.55, "holy", {"stun_turns": 1, "stun_kinds": ["ghost", "yokai"]})]}
    art = [("heal", "위로의 가락", {"party_heal_pct": 0.1}, "act_heal", "allies", 0.0, 2, 3, "none"),
           ("dance", "원무의 흥", {"buff": {"atk_pct": 0.12, "speed_pct": 0.1}, "buff_turns": 3}, "act_rally", "self", 0.0, 2, 3, "none"),
           ("speed", "줄타기 가락", {"buff": {"speed_pct": 0.15}, "buff_turns": 3, "gauge_boost": 150}, "act_speed", "self", 0.0, 2, 3, "none"),
           ("satire", "풍자 한마당", {"debuff": {"atk_pct": -0.15}, "buff_turns": 2}, "act_debuff", "enemy", 0.7, 2, 2, "none"),
           ("charm", "구성진 한 대목", {"status": {"id": "charm", "turns": 1, "chance": 0.4}}, "act_control", "enemy", 0.9, 2, 2, "none"),
           ("blade", "검무 연참", {"def_ignore": 0.15}, "act_art_blade", "enemy", 1.4, 2, 2, "weapon")]
    for e in eq:
        a = e.get("acquire", {})
        if a.get("type") != "heritage" or e["slot"] == "book":
            continue
        hr = her.get(a.get("heritage"), {})
        t = int(e["tier"])
        sd = h(e["id"])
        intangible = "무형" in str(hr.get("designation", ""))
        if intangible and e["slot"] == "accessory":
            k = art[sd % len(art)]
            sc = 1 + 0.1 * (t - 2)
            ef = json.loads(json.dumps(k[2]))
            if "party_heal_pct" in ef:
                ef["party_heal_pct"] = r3(ef["party_heal_pct"] * sc)
            if "buff" in ef:
                ef["buff"] = {kk: r3(vv * sc) for kk, vv in ef["buff"].items()}
            sid = add_active("sk_gx_art_%s_%d" % (k[0], t), "%s %d등" % (k[1], t), r3(k[5] * sc), k[6], k[7], "none", k[8], ef, k[3], t * 10, k[4])
            rows[e["id"]] = {"granted_skills": {"active": sid}}
            continue
        if e["slot"] == "weapon":
            pool = w_acts.get(t, w_acts[3] if t < 4 else w_acts[4])
            sid_, nm, pw, el, ef = pool[sd % len(pool)]
            sid = add_active(sid_, nm, pw, 2, 1 if pw < 1.5 else 2, el, "weapon", ef, "act_burst", t * 10)
            rows[e["id"]] = {"granted_skills": {"active": sid}}
            continue
        if e["slot"] == "armor":
            fl = ["def", "res", "hp"][sd % 3]
            nm, eff = flavor_eff(fl, TIER_M[t] * 1.3)
            sid = add_passive("sk_pas_gx_armor_%s_%d" % (fl, t), "철갑 %s %d등" % (nm, t), eff, "gx_" + fl, t * 10 + 2)
            rows[e["id"]] = {"passive_skill": sid}
            continue
        if e["slot"] == "accessory":
            pool = pools.get(e.get("family"), default_pool)
            el = e.get("element", "none")
            if el in ELEM_KO and sd % 3 == 0:
                fl = "elem_" + el
            elif t >= 4 and sd % 4 == 0:
                fl = "skill"
            elif t < 2 and sd % 5 == 0:
                fl = "atk"
            else:
                fl = pool[(sd // 7) % len(pool)]
            if fl == "heal" and t < 2:
                fl = "res"
            rows[e["id"]] = {"passive_skill": pas(fl, t)}
    return rows


def build_story(eq):
    rows = {}
    for e in eq:
        if e["acquire"].get("type") == "story":
            if "scroll" in e["id"]:
                sid = add_passive("sk_ps_" + e["id"], "진본의 안목", {"knowledge_xp": 0.1, "spd_bonus": 0.06}, "story_scroll", 55)
            else:
                sid = add_passive("sk_ps_" + e["id"], "옥새의 위엄", {"atk_pct": 0.06, "def_pct": 0.06, "skill_power_mult": 1.08}, "story_seal", 55)
            rows[e["id"]] = {"passive_skill": sid}
    return rows


# ------------------------------------------------------------------ 보스 결전(퀘스트) 4건 + 재전
def build_instances():
    base = {"minigame_applies_to": "final_wave", "reward_type": "instance"}
    new = [
        {"id": "WAVE_009", "name": "강화 해협 해린 대장 수군 소탕", "tier": 3, "region": "MAP_01",
         "route": ["ND_02_CITY_HANYANGGYEONGJO", "ND_01_CITY_GAESEONGBU", "ND_01_SHRINE_GANGHWACHAMSEONGDAN"],
         "minigame": "archery", "minigame_variant": "해협 포격 조준", "boss": "en_boss_ganghwa_haerin",
         "waves": [["en_waegu_raider", "en_waegu_raider"], ["en_waegu_raider", "en_waegu_raider", "en_waegu_raider"], ["en_boss_ganghwa_haerin"]],
         "rewards": {"items": [{"id": "mat_silver", "rate": 1.0}]}},
        {"id": "WAVE_010", "name": "동해 울릉 이무기 해일 잠재우기", "tier": 4, "region": "MAP_04",
         "route": ["ND_02_CITY_HANYANGGYEONGJO", "ND_04_CITY_GANGREUNGDAEDOHOBU", "ND_04_ISLAND_ULLEUNGDOKDO"],
         "minigame": "rhythm", "minigame_variant": "해일 진혼 리듬", "boss": "en_imugi",
         "waves": [["en_mudflat_crab", "en_mudflat_crab"], ["en_waegu_raider", "en_waegu_raider", "en_waegu_raider"], ["en_imugi"]],
         "rewards": {"items": [{"id": "bk_mar_flail", "rate": 1.0}]}},
        {"id": "WAVE_011", "name": "개마고원 백두 청풍룡 청원", "tier": 4, "region": "MAP_15",
         "route": ["ND_02_CITY_HANYANGGYEONGJO", "ND_03_CITY_CHEOLWONDOHOBU", "ND_15_SCENIC_GAEMAGOWONSAMSUGAPSAN"],
         "minigame": "bagua", "minigame_variant": "청풍 팔괘 진법", "boss": "en_boss_baekdu_cheongryong",
         "waves": [["en_gaema_leopard", "en_gaema_leopard"], ["en_bear", "en_gaema_leopard", "en_gaema_leopard"], ["en_boss_baekdu_cheongryong"]],
         "rewards": {"items": [{"id": "mat_jade", "rate": 1.0}]}},
        {"id": "WAVE_012", "name": "한라산 백록담 설문대 거신 큰굿", "tier": 5, "region": "MAP_17",
         "route": ["ND_02_CITY_HANYANGGYEONGJO", "ND_08_TOWN_JINDO", "ND_17_CITY_JEJUMOKJEJUEUPSEONG", "ND_17_STUPA_HANRASANBAEKROKDAMMAAEMYEONGMUN"],
         "minigame": "ssireum", "minigame_variant": "거신 맞잡이 QTE", "boss": "en_boss_jeju_seolmundae",
         "waves": [["en_oreum_boar", "en_oreum_boar"], ["en_halla_serpent", "en_halla_serpent"], ["en_oreum_boar_tusk", "en_halla_serpent"], ["en_boss_jeju_seolmundae"]],
         "rewards": {"items": [{"id": "mat_basalt", "rate": 1.0}, {"id": "mat_dragon_scale", "rate": 1.0}]}},
    ]
    rows = [{**base, **n} for n in new]
    dl = load_showdown_dialogue()
    for r in rows:
        if r["id"] in dl:
            r["battle_dialogue"] = dl[r["id"]]["battle_dialogue"]
            r["rematch_line"] = dl[r["id"]]["rematch_line"]
    return rows


BOSS_WHO = {"해린 대장": "en_boss_ganghwa_haerin", "이무기": "en_imugi", "백두 청풍룡": "en_boss_baekdu_cheongryong", "설문대 거신": "en_boss_jeju_seolmundae"}
ANIM = {"nod": "nod", "sigh": "sigh", "gasp": "gasp", "shake_head": "shake_head", "strike_pose": "strike_pose"}


def _clean(t):
    t = t.replace(" [창작]", "").replace("[창작]", "").replace("찾아오오", "찾아온다오")
    for a in ("다시 청하는 굿/시험을 올릴 수 있소", "다시 청하는 굿/시험을 치를 수 있소"):
        t = t.replace(a, "다시 시험을 청할 수 있소")
    t = t.replace("다시 청하는 굿/시험", "다시 청하는 시험")
    return t.replace("전설·신령의 시험이오", "시험이오. 그러나 봐주지는 않을 것이니 각오하시오")


def _rematch(t):
    """재전 안내문: '— 설명을 다시 청하는 시험.' 꼬리를 떼어 군더더기를 없앤다."""
    return _clean(t).split(" — ")[0].rstrip(".") + "."


def _line(ln, n):
    who = _clean(ln["speaker"])
    role = "npc"
    if who.startswith("hero"):
        role = "hero"
    else:
        for nm, eid in BOSS_WHO.items():
            if who.endswith(":" + nm):
                who, role = "enemy:" + eid, "boss"
    emo = who.split("@")[1] if "@" in who else ("serious" if role == "boss" else "neutral")
    rx = ln.get("reaction", {})
    out = {"line_id": "ln_%02d" % n, "who": who, "role_type": role, "text": _clean(ln["text"]), "emotion": emo,
           "reaction": {"sfx": rx.get("sfx", "se_chime"), "anim": ANIM.get(rx.get("anim"), "nod"), "follow_up": _clean(rx.get("follow_up", ""))}}
    if ln.get("hero_variants"):
        out["hero_variants"] = {k.replace("cls_", ""): _clean(v) for k, v in ln["hero_variants"].items()}
    return out


def load_showdown_dialogue():
    f = ROOT / "data_src" / "story" / "wave_showdown_dialogues.json"
    if not f.exists():
        return {}
    d = json.loads(f.read_text(encoding="utf-8"))["waves"]
    out = {}
    for wid, w in d.items():
        out[wid] = {"battle_dialogue": {"intro_banter": [_line(l, i + 1) for i, l in enumerate(w["intro_dialogues"])],
                                         "victory": [_line(l, i + 1) for i, l in enumerate(w["outro_dialogues"])]},
                    "rematch_line": _rematch(w["rematch_facility_line"])}
    return out


def main():
    eq = load("02_equipment.json")["items"]
    heritage = load("01_heritage.json")["heritage"]
    rows = {}
    rows.update(build_materials())
    rows.update(build_quest(eq))
    rows.update(build_heritage(eq, heritage))
    rows.update(build_story(eq))
    # 기존 무기 부여 기술도 장비를 벗으면 쓸 수 없게
    for sid in ("sk_act_tiger_banish", "sk_act_gun_shot", "sk_act_crossbow_volley", "sk_act_crescent_slash"):
        rows[sid] = {"gear_only": True}
    # overrides.py 는 rows 패치를 add 보다 먼저 적용하므로, 60(Gemini)이 새로 만든 행을 가리키는 패치는 그 add 행에 직접 합친다
    g60 = ROOT / "data_src" / "overrides" / "60_gemini_items.json"
    if g60.exists():
        d60 = json.loads(g60.read_text(encoding="utf-8"))
        by60 = {r["id"]: r for lst in d60.get("add", {}).values() for r in lst}

        def merge(dst, src):
            for k, v in src.items():
                if isinstance(v, dict) and isinstance(dst.get(k), dict):
                    merge(dst[k], v)
                else:
                    dst[k] = v
        for rid in [k for k in rows if k in by60]:
            merge(by60[rid], rows.pop(rid))
        g60.write_text(json.dumps(d60, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    add = {"14_skills.json:skills": list(SK.values()), "17_instances.json:instances": build_instances()}
    OUT.write_text(json.dumps({"_about": "tools/gen_affixes.py 가 만든 파일. 장비 부가효과·귀한 재료 특성·보스 결전.", "rows": rows, "add": add},
                              ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    cnt = {}
    for r in rows.values():
        for k in r:
            cnt[k] = cnt.get(k, 0) + 1
    print("스킬", len(SK), "· 행 수정", len(rows), cnt, "· 인스턴스", len(add["17_instances.json:instances"]))


def apply_now():
    sys.path.insert(0, str(ROOT / "tools"))
    from common import load as cload, save
    from overrides import get_path, leaves, row_index, set_path
    ov = json.loads(OUT.read_text(encoding="utf-8"))
    names = sorted(p.name for p in (ROOT / "data").glob("*.json"))
    docs = {fn: cload(fn) for fn in names}
    dirty = set()
    for sk, rws in ov["add"].items():
        fn, _, key = sk.partition(":")
        ids = {x["id"] for x in rws}
        docs[fn][key] = [r for r in docs[fn][key] if not (r.get("generated") == "override" and r.get("id") in ids)]
        for r in rws:
            docs[fn][key].append({**r, "generated": "override"})
        dirty.add(fn)
    idx = row_index(docs)
    n = 0
    for rid, patch in ov["rows"].items():
        if rid not in idx:
            print("행 없음", rid)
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
    if len(sys.argv) > 1 and sys.argv[1] == "--now":
        apply_now()
    else:
        main()
