#!/usr/bin/env python3
"""Phase V: 시스템·동선·경제 싱크·다회차(NG+)·야영 동적 대사 데이터 통합.

1) 27_road_events.json: camp_banter_any 2트랙 동적 풀(18종, {region}/{place}/{name}) 추가
2) 24_story.json: 순차 연계 prereq_quest 체인(테스트 진입 퀘스트 보존), board_group, hero_bias 부여
3) 00_overview.json: max_rumor_active=3, hero_bias_bonus=0.15, +5 강화, town_dev tier_costs,
   caravan 0..4, city branches, deep_lesson_cost_mult, ngplus 7특전 설정 추가
"""
import json
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"

CAMP_BANTER_ANY = [
    {"id": "cb_any_01", "role": "any", "text": "{region} {place} 언저리에서 맞는 밤바람이 제법 서늘합니다. 불씨를 살핀 뒤 쉬시지요."},
    {"id": "cb_any_02", "role": "any", "text": "{region} 길도 만만치 않았지만, 모닥불을 쬐고 나니 피로가 한결 가십니다."},
    {"id": "cb_any_03", "role": "any", "text": "내일은 {place} 근방을 살펴보며 새로운 소문이나 의뢰가 없는지 들어 보는 게 좋겠습니다."},
    {"id": "cb_any_04", "role": "any", "text": "{name} 말씀대로 일찍 여장을 챙겨 두면 새벽길 출발이 훨씬 수월해질 것입니다."},
    {"id": "cb_any_05", "role": "scholar", "text": "{region} 풍토와 옛 기록을 떠올리며 등잔 아래서 오늘 답사한 바를 정리해 두었습니다."},
    {"id": "cb_any_06", "role": "scholar", "text": "학식 있는 선비들이 {place} 근방 서원이나 향교에 남긴 이야기가 궁금해지는 밤입니다."},
    {"id": "cb_any_07", "role": "scholar", "text": "책 속에서만 보던 {region} 지명을 직접 밟아 보니 글귀의 뜻이 새롭게 다가옵니다."},
    {"id": "cb_any_08", "role": "spiritual", "text": "{region} 산천의 기운이 {place} 너머로 맑게 흐릅니다. 잠시 호흡을 고르시지요."},
    {"id": "cb_any_09", "role": "spiritual", "text": "밤하늘 별자리와 산세를 헤아려 보니 내일 여정에도 큰 막힘은 없을 듯합니다."},
    {"id": "cb_any_10", "role": "spiritual", "text": "인적이 드문 {place} 밤길에는 삿된 기운을 경계하며 조용히 마음을 다잡는 편이 좋습니다."},
    {"id": "cb_any_11", "role": "merchant", "text": "{region} 장터 물가와 특산물 시세를 장부에 적어 두었습니다. 다음 고을에서 비교해 보지요."},
    {"id": "cb_any_12", "role": "merchant", "text": "이 {place}에서 묵어 가며 짐 꾸러미와 식량 잔량을 다시 한 번 헤아려 두었습니다."},
    {"id": "cb_any_13", "role": "merchant", "text": "행단의 수레 바퀴와 마필 기력을 살폈으니, 원거리 교역길도 거뜬하겠습니다."},
    {"id": "cb_any_14", "role": "warrior", "text": "{region} 일대 산적과 맹수 출몰에 대비해 야영지 둘레를 한 바퀴 돌아보았습니다."},
    {"id": "cb_any_15", "role": "warrior", "text": "{place} 바깥 길이 험하더라도 병법과 무예를 익혀 두었으니 염려하지 마십시오."},
    {"id": "cb_any_16", "role": "warrior", "text": "모닥불 불빛 아래 병기를 닦아 두었습니다. 내일 전투가 벌어져도 바로 나설 수 있습니다."},
    {"id": "cb_any_17", "role": "artisan", "text": "{region} 장인들의 솜씨가 각별하다고 들었습니다. {place} 공방에 들를 기회가 있으면 좋겠군요."},
    {"id": "cb_any_18", "role": "artisan", "text": "행장과 연장을 손질해 두었습니다. 내일 채집이나 조리도 한결 매끄러울 것입니다."},
]

PROTECTED_ENTRY_IDS = {
    "q_daily_01_yagwang_shoes",
    "q_lore_jeju_dragon",
    "q_lore_sanbang_vein",
}

CHAIN_TYPES = {"lore", "exploration", "yasa", "folktale", "folktale_warm", "folktale_comedy", "idiom_quest"}
BOARD_TYPES_MAP = {
    "daily_custom": "jumak",
    "folktale_comedy": "jumak",
    "lore_comedy": "jumak",
    "idiom_quest": "jumak",
    "exploration": "gwana",
    "yasa": "gwana",
    "recipe": "market",
    "recipe_comedy": "market",
    "trade_story": "market",
    "trade_comedy": "market",
}


def load_json(name: str):
    return json.loads((DATA / name).read_text(encoding="utf-8"))


def save_json(name: str, obj) -> None:
    (DATA / name).write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def update_road_events() -> int:
    doc = load_json("27_road_events.json")
    doc["camp_banter_any"] = CAMP_BANTER_ANY
    save_json("27_road_events.json", doc)
    return len(CAMP_BANTER_ANY)


def _infer_hero_bias(q: dict) -> str:
    qtype = str(q.get("type", ""))
    if qtype in ("trade_story", "trade_comedy", "recipe", "recipe_comedy"):
        return "cls_merchant"
    if qtype in ("lore", "lore_comedy", "exploration", "yasa", "intangible_art", "gwana_doc"):
        return "cls_eosa"
    if qtype in ("folktale", "folktale_comedy", "folktale_warm", "daily_custom", "idiom_quest"):
        return "cls_dosa"
    return "cls_eosa"


def update_story() -> tuple[int, int, int]:
    ov = load_json("00_overview.json")
    exempt_types = set(ov.get("quest_limits", {}).get("exempt_types", []))
    doc = load_json("24_story.json")
    quests = doc.get("quests", [])

    # 기존 자동 체인 플래그 정리 (멱등성)
    protected_first4 = set()
    reg_non_exempt_counts = defaultdict(int)
    for q in quests:
        av = q.setdefault("avail", {})
        if q.pop("_v_chain", False) or av.pop("_v_chain", False):
            av.pop("prereq_quest", None)
        qtype = str(q.get("type", ""))
        reg = str(av.get("region", ""))
        if (
            reg
            and qtype not in exempt_types
            and not av.get("heritage_resolved")
            and not av.get("scenario")
            and not av.get("ending_done")
            and not q.get("unlock_requirements")
        ):
            reg_non_exempt_counts[reg] += 1
            if reg_non_exempt_counts[reg] <= 4:
                protected_first4.add(str(q["id"]))

    # hero_bias · board_group 태깅 및 순차 체인 대상 버킷화
    buckets = defaultdict(list)
    n_bias = 0
    n_board = 0
    for q in quests:
        qtype = str(q.get("type", ""))
        q["hero_bias"] = _infer_hero_bias(q)
        n_bias += 1
        if qtype in BOARD_TYPES_MAP:
            q["board_group"] = BOARD_TYPES_MAP[qtype]
            n_board += 1

        qid = str(q["id"])
        av = q.get("avail", {})
        if qid in PROTECTED_ENTRY_IDS or qid in protected_first4:
            continue
        if qtype not in CHAIN_TYPES:
            continue
        if (
            av.get("rumor_required")
            or av.get("heritage_resolved")
            or av.get("scenario")
            or av.get("ending_done")
            or q.get("unlock_requirements")
            or av.get("prereq_quest")
        ):
            continue
        reg = str(av.get("region", ""))
        if not reg:
            continue
        arc = "lore" if qtype == "lore" else "story"
        buckets[(reg, arc)].append(q)

    n_chained = 0
    for _key, items in buckets.items():
        if len(items) < 2:
            continue
        items.sort(key=lambda x: (int(x.get("tier", 1)), int(x.get("min_rank", 1)), str(x["id"])))
        # 첫 번째 퀘스트는 진입점 유지, 두 번째부터 선행 퀘스트 연결
        for idx in range(1, len(items)):
            prev_q = items[idx - 1]
            cur_q = items[idx]
            cur_av = cur_q.setdefault("avail", {})
            cur_av["prereq_quest"] = str(prev_q["id"])
            cur_q["_v_chain"] = True
            n_chained += 1

    save_json("24_story.json", doc)
    return n_chained, n_board, n_bias


def update_overview() -> None:
    ov = load_json("00_overview.json")

    ql = ov.setdefault("quest_limits", {})
    ql["max_rumor_active"] = 3
    ql["hero_bias_bonus"] = 0.15

    cr = ov.setdefault("crafting", {})
    cr["upgrade_max_level"] = 5
    cr["upgrade_cost_quad"] = True

    td = ov.setdefault("town_dev", {})
    td["max"] = 5
    td["tier_costs"] = [300, 800, 2000, 5000, 12000]

    fac = ov.setdefault("facilities", {})
    fac["deep_lesson_cost_mult"] = 1.6

    ov["caravan"] = {
        "tiers": [
            {"lv": 0, "name": "도보 행단", "cost": 0, "carry": 0, "speed": 0.00, "upkeep": 0},
            {"lv": 1, "name": "짐꾼 행렬", "cost": 600, "carry": 20, "speed": 0.03, "upkeep": 8},
            {"lv": 2, "name": "우마차 상단", "cost": 1800, "carry": 45, "speed": 0.06, "upkeep": 18},
            {"lv": 3, "name": "쌍마 역마 행렬", "cost": 4500, "carry": 80, "speed": 0.10, "upkeep": 32},
            {"lv": 4, "name": "어명 대행단", "cost": 9500, "carry": 130, "speed": 0.15, "upkeep": 55},
        ]
    }
    ov["branches"] = {
        "setup_cost": 3500,
        "daily_dividend_base": 65,
        "dev_bonus_per_lv": 25,
        "max_branches": 8,
    }
    ov["ngplus"] = {
        "perks": [
            {"id": "ng_carry_money", "name": "노잣돈 계승", "cost": 20, "desc": "이전 회차 보유 엽전의 30%(최대 5,000냥)를 지니고 출발합니다."},
            {"id": "ng_cross_relics", "name": "전용 유물 해방", "cost": 25, "desc": "다른 주인공 전용 장비·유물 제한을 풀어 자유롭게 장착합니다."},
            {"id": "ng_knowledge_boost", "name": "선현의 학식", "cost": 20, "desc": "모든 8대 지식 랭크를 +1 올린 채로 여정을 시작합니다."},
            {"id": "ng_start_caravan", "name": "선대 행단 인수", "cost": 25, "desc": "시작부터 짐꾼 행렬(행단 1단계 · 적재 +20)을 갖추고 출발합니다."},
            {"id": "ng_bond_charm", "name": "인연의 향낭", "cost": 15, "desc": "동료 친밀도 획득량이 +25% 증가합니다."},
            {"id": "ng_trade_license", "name": "어용 상권 허가", "cost": 20, "desc": "상점 매입 −5%, 매도 +5% 교역 우대를 받습니다."},
            {"id": "ng_heirloom_slot", "name": "추억의 가보 계승", "cost": 15, "desc": "이전 회차에서 남긴 '추억의 가보'를 지니고 시작합니다."},
        ]
    }
    save_json("00_overview.json", ov)


def apply_inspector_edits() -> int:
    ep = ROOT / "data_src" / "story" / "inspector_edits.json"
    if not ep.exists():
        return 0
    edits = json.loads(ep.read_text(encoding="utf-8"))
    n_applied = 0
    st = load_json("24_story.json")
    qmap = {str(q["id"]): q for q in st.get("quests", [])}
    nmap = st.get("narratives", {})
    for qid, patch in edits.get("quests", {}).items():
        if qid in qmap:
            for k in ("name", "summary"):
                if k in patch:
                    qmap[qid][k] = patch[k]
                    n_applied += 1
    for nid, secs in edits.get("narratives", {}).items():
        if nid not in nmap:
            continue
        nar = nmap[nid]
        for skey, lpatches in secs.items():
            target_lines = None
            if skey in ("intro", "outro") and isinstance(nar.get(skey), dict):
                target_lines = nar[skey].get("lines")
            elif skey.startswith("step:") and isinstance(nar.get("steps"), list):
                idx = int(skey.split(":")[1])
                if 0 <= idx < len(nar["steps"]) and isinstance(nar["steps"][idx], dict):
                    target_lines = nar["steps"][idx].get("lines")
            elif ":" in skey:
                cat, sub = skey.split(":", 1)
                if isinstance(nar.get(cat), dict) and isinstance(nar[cat].get(sub), dict):
                    target_lines = nar[cat][sub].get("lines")
            if not isinstance(target_lines, list):
                continue
            for lidx_s, lp in lpatches.items():
                lidx = int(lidx_s)
                if 0 <= lidx < len(target_lines) and isinstance(target_lines[lidx], dict):
                    ln = target_lines[lidx]
                    for f in ("text", "emotion", "hero_variants"):
                        if f in lp:
                            ln[f] = lp[f]
                    if "sfx" in lp or "illust_sfx" in lp:
                        rc = ln.setdefault("reaction", {})
                        if "sfx" in lp:
                            if lp["sfx"]:
                                rc["sfx"] = lp["sfx"]
                            else:
                                rc.pop("sfx", None)
                        if "illust_sfx" in lp:
                            if lp["illust_sfx"]:
                                rc["illust_sfx"] = lp["illust_sfx"]
                            else:
                                rc.pop("illust_sfx", None)
                    n_applied += 1
    if n_applied:
        save_json("24_story.json", st)
    return n_applied


def main() -> None:
    n_cb = update_road_events()
    n_chained, n_board, n_bias = update_story()
    n_insp = apply_inspector_edits()
    update_overview()
    print(f"phase_v_systems OK: camp_banter_any={n_cb}, chained={n_chained}, board={n_board}, hero_bias={n_bias}, inspector_edits={n_insp}, sinks+ngplus updated")


if __name__ == "__main__":
    main()
