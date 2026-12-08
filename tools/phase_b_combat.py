#!/usr/bin/env python3
"""Phase B: 주인공 스킬 리밸런싱 · 적 전용 스킬 12종 · 전 스킬 1줄 desc 완비 · 일반/정예 적 19종 확장.

모든 data/*.json 변경을 멱등하게 적용한다.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import SRC, load, save  # noqa: E402

TARGET_LABEL = {
    "enemy": "적 1명",
    "enemies": "적 전체",
    "ally": "아군 1명",
    "allies": "아군 전체",
    "self": "자신",
    "field": "필드",
}
STAT_LABEL = {
    "atk_pct": "공격",
    "def_pct": "방어",
    "speed_pct": "속도",
    "res_all": "모든 내성",
    "crit": "치명",
    "hp_pct": "최대 체력",
    "combat_speed": "전투 속도",
    "move_speed": "이동 속도",
}
KNOW_LABEL = {"yu": "유(儒)", "bul": "불(佛)", "seon": "선(仙)", "nong": "농(農)", "gong": "공(工)", "sang": "상(商)", "sa": "사(史)"}
CAP_LABEL = {"yu": "유교·인간", "bul": "불교·원령", "seon": "선도·요괴", "beast": "산짐승·짐승"}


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


def _fmt_stat_dict(d):
    parts = []
    for k, v in d.items():
        lb = STAT_LABEL.get(k, k)
        if isinstance(v, (int, float)):
            if "pct" in k or k in ("res_all", "crit"):
                parts.append(f"{lb} {int(round(v * 100)):+d}%")
            else:
                parts.append(f"{lb} {v:+g}")
    return ", ".join(parts)


def build_skill_desc(sk, status_names):
    owner = sk.get("owner", "")
    eff = sk.get("effects") or {}
    ap = int(sk.get("ap_cost", 0))
    cd = int(sk.get("cooldown", 0))
    pw = float(sk.get("power", 0.0))
    tgt = TARGET_LABEL.get(sk.get("target", "enemy"), "대상")

    if owner == "passive" or "passive" in eff:
        pas = eff.get("passive", {})
        chunks = []
        s = _fmt_stat_dict({k: v for k, v in pas.items() if k in STAT_LABEL})
        if s:
            chunks.append(s)
        if pas.get("knowledge"):
            chunks.append("지식 " + ", ".join(f"{KNOW_LABEL.get(k, k)} +{v}" for k, v in pas["knowledge"].items()))
        if pas.get("damage_vs"):
            chunks.append("특효 " + ", ".join(f"{k} +{int(round(v * 100))}%" for k, v in pas["damage_vs"].items()))
        if not chunks:
            chunks.append("상시 보조 효과")
        return "패시브: " + " · ".join(chunks) + "."

    if owner == "mount" or sk.get("target") == "field":
        chunks = []
        if eff.get("field_carry"):
            chunks.append(f"최대 적재량 +{eff['field_carry']}")
        if eff.get("field_speed_pct"):
            chunks.append(f"이동 속도 +{int(round(eff['field_speed_pct'] * 100))}%")
        if eff.get("field_fatigue_reduce"):
            chunks.append(f"피로 누적 -{int(round(eff['field_fatigue_reduce'] * 100))}%")
        if eff.get("field_search_radius_li"):
            chunks.append(f"은닉 탐색 반경 +{eff['field_search_radius_li']}리")
        if eff.get("field_encounter_reduce"):
            chunks.append(f"위험 조우율 -{int(round(eff['field_encounter_reduce'] * 100))}%")
        for k, v in eff.items():
            if k.startswith("field_") and k not in ("field_carry", "field_speed_pct", "field_fatigue_reduce", "field_search_radius_li", "field_encounter_reduce"):
                chunks.append(f"{k.replace('field_', '')} {v}")
        if not chunks:
            chunks.append("여정 상시 보조 효과")
        return "필드 특기: " + " · ".join(chunks) + "."

    if owner == "capture" or "capture_family" in eff:
        fam = CAP_LABEL.get(eff.get("capture_family", ""), eff.get("capture_family", "적"))
        return f"{fam} 계열 적 포획 시도. ({ap}AP)"

    parts = []
    if pw > 0.0:
        parts.append(f"{tgt}에게 위력 {pw:.2f} 타격")
    if eff.get("heal_pct"):
        parts.append(f"{tgt} 체력 {int(round(float(eff['heal_pct']) * 100))}% 회복")
    if eff.get("party_heal_pct"):
        parts.append(f"아군 전체 체력 {int(round(float(eff['party_heal_pct']) * 100))}% 회복")
    if eff.get("cleanse"):
        parts.append("상태이상 정화")
    if eff.get("def_ignore"):
        parts.append(f"방어 무시 {int(round(float(eff['def_ignore']) * 100))}%")
    if eff.get("stun_turns"):
        kinds = eff.get("stun_kinds")
        ktxt = ("(" + ",".join(kinds) + ") ") if kinds else ""
        parts.append(f"{ktxt}기절 {eff['stun_turns']}턴")
    if eff.get("status"):
        st = eff["status"]
        sname = status_names.get(st["id"], st["id"])
        ch = int(round(float(st.get("chance", 1.0)) * 100))
        parts.append(f"{ch}% {sname}({st.get('turns', 1)}턴)")
    if eff.get("buff"):
        bt = int(eff.get("buff_turns", 2))
        parts.append(f"{bt}턴 {_fmt_stat_dict(eff['buff'])}")
    if eff.get("debuff"):
        bt = int(eff.get("buff_turns", 2))
        parts.append(f"{bt}턴 적 {_fmt_stat_dict(eff['debuff'])}")
    if eff.get("gauge_push"):
        parts.append(f"행동 게이지 -{int(eff['gauge_push'])}")
    if eff.get("gauge_boost"):
        parts.append(f"행동 게이지 +{int(eff['gauge_boost'])}")
    if eff.get("taunt_turns"):
        parts.append(f"도발 {eff['taunt_turns']}턴")
    if eff.get("money_cost"):
        parts.append(f"엽전 {int(eff['money_cost'])}냥 소모")

    body = ", ".join(p for p in parts if p) or f"{tgt} 대상 전술 기술"
    tail = f"{ap}AP" + (f" · 대기 {cd}턴" if cd > 0 else "")
    return f"{body}. ({tail})"


def main():
    src = load(SRC / "phase_b_combat.json")
    sk_doc = load("14_skills.json")
    en_doc = load("12_enemies.json")
    st_doc = load("18_status_effects.json")
    status_names = {s["id"]: s["name"] for s in st_doc.get("battle", [])}

    # 1. 주인공 스킬 리밸런싱 + 적 전용 스킬 12종 추가
    hero_upd = src.get("hero_skill_updates", {})
    for sk in sk_doc["skills"]:
        if sk["id"] in hero_upd:
            sk.update(hero_upd[sk["id"]])

    n_new_sk = upsert_rows(sk_doc["skills"], src.get("new_skills", []))[0]

    # 2. 전 스킬 desc 완비 (100%)
    ov_desc = src.get("skill_desc_overrides", {})
    filled_desc = 0
    for sk in sk_doc["skills"]:
        if sk["id"] in ov_desc:
            sk["desc"] = ov_desc[sk["id"]]
        elif not sk.get("desc"):
            sk["desc"] = build_skill_desc(sk, status_names)
            filled_desc += 1

    # 3. 기존 적 스킬 보강 + 신규 적 19종 추가
    en_sk_upd = src.get("enemy_skill_updates", {})
    for en in en_doc["enemies"]:
        if en["id"] in en_sk_upd:
            en["skills"] = list(en_sk_upd[en["id"]])

    n_new_en = upsert_rows(en_doc["enemies"], src.get("new_enemies", []))[0]

    save("14_skills.json", sk_doc)
    save("12_enemies.json", en_doc)
    print(f"[phase_b_combat] 스킬 총 {len(sk_doc['skills'])}종(신규+{n_new_sk}, desc 보완 {filled_desc}) · 적 총 {len(en_doc['enemies'])}종(신규+{n_new_en})")


if __name__ == "__main__":
    main()
