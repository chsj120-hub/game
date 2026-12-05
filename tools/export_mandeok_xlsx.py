#!/usr/bin/env python3
"""김만덕 전용 시나리오(1~5장·튜토리얼 13단계·전용/제주 공통 이벤트·전설/은닉지/동료)를
사람이 읽기 쉬운 다중 시트 엑셀 문서(docs/김만덕_시나리오_퀘스트_정리.xlsx)로 내보낸다.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE / "db15"))

import xlsx_io  # noqa: E402
from common import DATA, ROOT, SRC  # noqa: E402

OUT = ROOT / "docs" / "김만덕_시나리오_퀘스트_정리.xlsx"

KNOW_KO = {"yu": "유(儒)", "bul": "불(佛)", "seon": "선(仙)", "sa": "사(史)", "nong": "농(農)", "gong": "공(工)", "sang": "상(商)"}
COUNTER_KO = {
    "open_facilities": "거점 시설 열기",
    "open_map": "지도 열기",
    "buy": "물품 구매",
    "sell": "물품 판매",
    "craft": "제작/요리",
    "heritage": "유산 답사",
    "battle_win": "전투 승리",
    "trade_accept": "무역 의뢰 수락",
    "save": "여정 기록(저장)",
}
ACTION_KO = {
    "talk": "대화(talk)",
    "choice": "선택지(choice)",
    "deliver": "물품 납품(deliver)",
    "battle": "전투(battle)",
    "minigame": "미니게임(minigame)",
    "instance": "연속전투(instance)",
}


def load_json(name: str):
    return json.loads((DATA / name).read_text(encoding="utf-8"))


def build_name_map():
    names = {}
    regions = load_json("regions.json")
    for r in regions["regions"]:
        names[r["id"]] = r["name"]
    for n in regions["nodes"]:
        names[n["id"]] = n["name"]
    for fn, key in [
        ("01_heritage.json", "heritage"),
        ("02_equipment.json", "items"),
        ("03_specialties.json", "specialties"),
        ("04_food_staples.json", "foods"),
        ("05_materials.json", "materials"),
        ("06_life_gear.json", "life_gear"),
        ("07_mounts.json", "mounts"),
        ("08_capture_tools.json", "tools"),
        ("09_herbal_recipes.json", "recipes"),
        ("10_herbs.json", "herbs"),
        ("11_food_recipes.json", "recipes"),
        ("12_enemies.json", "enemies"),
        ("13_companions.json", "companions"),
        ("14_skills.json", "skills"),
        ("15_recipe_books.json", "books"),
        ("19_classes_knowledge.json", "classes"),
        ("20_events.json", "events"),
        ("21_minigames.json", "minigames"),
    ]:
        for row in load_json(fn).get(key, []):
            if "id" in row and "name" in row:
                names[row["id"]] = row["name"]
    return names


def dname(x: str, names: dict) -> str:
    if not x:
        return ""
    if x.startswith("@"):
        return x[1:]
    return names.get(x, x)


def fmt_speaker(who: str, names: dict, hero_name: str = "김만덕") -> str:
    if not who:
        return ""
    expr = ""
    base = who
    if "@" in who:
        base, expr = who.rsplit("@", 1)
    if base == "hero":
        label = hero_name
    elif base == "narration":
        label = "해설"
    elif base.startswith("npc:"):
        parts = base.split(":", 2)
        label = parts[2] if len(parts) >= 3 else base
    else:
        label = names.get(base, base)
    return f"{label} (@{expr})" if expr else label


def fmt_effects(fx: dict, names: dict) -> str:
    if not fx:
        return ""
    parts = []
    if fx.get("knowledge_xp"):
        kx = ", ".join(f"{KNOW_KO.get(k, k)} +{v}" for k, v in fx["knowledge_xp"].items())
        parts.append(f"지식 경험치({kx})")
    if "money" in fx:
        m = int(fx["money"])
        parts.append(f"엽전 {'+' if m > 0 else ''}{m}냥")
    if "money_mult" in fx:
        parts.append(f"장 완료 엽전 배율 ×{fx['money_mult']}")
    if "reputation" in fx:
        parts.append(f"명성 +{fx['reputation']}")
    if fx.get("give"):
        gs = ", ".join(f"{dname(k, names)} ×{v}" for k, v in fx["give"].items())
        parts.append(f"지급: {gs}")
    if fx.get("take"):
        ts = ", ".join(f"{dname(k, names)} ×{v}" for k, v in fx["take"].items())
        parts.append(f"차감: {ts}")
    if fx.get("recruit"):
        recs = fx["recruit"] if isinstance(fx["recruit"], list) else [fx["recruit"]]
        parts.append("동료 합류: " + ", ".join(dname(c, names) for c in recs))
    if fx.get("rumor"):
        rums = fx["rumor"] if isinstance(fx["rumor"], list) else [fx["rumor"]]
        parts.append("은닉지 소문: " + ", ".join(dname(n, names) for n in rums))
    if fx.get("flag"):
        fls = fx["flag"] if isinstance(fx["flag"], list) else [fx["flag"]]
        parts.append("플래그: " + ", ".join(fls))
    return " / ".join(parts)


def fmt_stage_detail(st: dict, names: dict) -> str:
    a = st.get("action", "talk")
    if a == "deliver":
        return f"납품: {dname(st.get('item', ''), names)} ×{st.get('qty', 1)}"
    if a == "battle":
        waves = []
        for idx, wv in enumerate(st.get("waves", []), 1):
            waves.append(f"{idx}파: " + ", ".join(dname(e, names) for e in wv))
        return "전투 (" + " | ".join(waves) + ")"
    if a == "minigame":
        return f"미니게임: {dname(st.get('minigame', ''), names)}"
    if a == "instance":
        return f"연속전투: {dname(st.get('instance', ''), names)}"
    return "-"


def fmt_choices(st: dict, names: dict) -> str:
    chs = st.get("choices", [])
    if not chs:
        return "-"
    out = []
    for i, c in enumerate(chs, 1):
        fx = fmt_effects(c.get("effects", {}), names)
        out.append(f"{i}. [{c.get('id')}] {c.get('text')} → {fx or '효과 없음'}")
    return "\n".join(out)


def fmt_trigger(tr: dict, names: dict) -> str:
    if not tr:
        return "상시"
    parts = []
    if tr.get("region"):
        parts.append(f"권역={dname(tr['region'], names)}")
    if tr.get("scenario"):
        parts.append(f"시나리오={tr['scenario']}")
    if tr.get("class"):
        parts.append(f"직업={dname(tr['class'], names)}")
    if tr.get("rank_min"):
        parts.append(f"Rank≥{tr['rank_min']}")
    if tr.get("solar_terms"):
        parts.append("절기=" + ",".join(tr["solar_terms"]))
    if tr.get("req_flag"):
        parts.append(f"선행플래그={tr['req_flag']}")
    return " · ".join(parts) if parts else "상시"


def fmt_cond(c: dict, names: dict) -> str:
    t = c.get("type", "ack")
    if t == "ack":
        return "[다음] 확인"
    if t == "counter":
        return f"{COUNTER_KO.get(c.get('key'), c.get('key'))} {c.get('n', 1)}회 이상"
    if t == "at_node":
        return f"거점 도착: {dname(c.get('node', ''), names)}"
    if t == "has_item":
        return f"물품 보유: {dname(c.get('item', ''), names)} ×{c.get('n', 1)}"
    if t == "event_progress":
        return f"이벤트 진행: {dname(c.get('event', ''), names)} ({c.get('n', 1)}단계 완료)"
    if t == "visited":
        return f"방문 거점 수 {c.get('n', 1)}곳"
    return json.dumps(c, ensure_ascii=False)


def main() -> None:
    names = build_name_map()
    sc_src = json.loads((SRC / "scenarios" / "sc_jeju_mandeok.json").read_text(encoding="utf-8"))
    ev_doc = load_json("20_events.json")
    tut_doc = load_json("23_tutorial.json")
    story_doc = load_json("24_story.json")
    regions_doc = load_json("regions.json")
    comp_doc = load_json("13_companions.json")
    food_doc = load_json("11_food_recipes.json")

    sc = sc_src["scenario"]
    main_ev = next(m for m in ev_doc["main_scenarios"] if m["id"] == sc["main"])
    tut_steps = [s for s in tut_doc["steps"] if s["tutorial"] == sc["tutorial"]]

    # Events classified for Kim Mandeok scenario (exclusive vs shared Jeju vs other-class Jeju visits)
    jeju_shared_ids = [
        "ev_jeju_folklore_side",
        "ev_jeju_gwana_commission",
        "ev_jeju_boatman_recruit",
        "ev_jeju_500_pot",
        "ev_jeju_seolmundae",
        "ev_jeju_yeongdeung",
        "ev_jeju_hwangdang",
    ]
    mandeok_excl_ids = [e["id"] for e in ev_doc["events"] if e.get("trigger", {}).get("scenario") == "sc_jeju_mandeok"]
    other_class_jeju_ids = [
        e["id"] for e in ev_doc["events"]
        if e.get("trigger", {}).get("region") == "MAP_17" and e.get("trigger", {}).get("class")
    ]
    ev_by_id = {e["id"]: e for e in ev_doc["events"]}

    # Sheet 1: 01_개요_시나리오
    items_txt = ", ".join(f"{dname(k, names)} ×{v}" for k, v in sc.get("items", {}).items())
    s1 = [
        ["항목", "내용", "비고"],
        ["시나리오 ID", sc["id"], "제주 객주 김만덕 편 시작 설정"],
        ["시나리오명", sc["name"], ""],
        ["주인공 / 직업", f"{sc['hero_name']} / {dname(sc['class'], names)}({sc['class']})", ""],
        ["시작 거점", f"{dname(sc['start_node'], names)} ({sc['start_node']})", "권역: 제주도(MAP_17)"],
        ["초기 자금", f"{sc.get('money', 0)}냥", ""],
        ["초기 소지품", items_txt, ""],
        ["시나리오 설명", sc.get("desc", ""), ""],
        ["시대 배경 안내", main_ev.get("era_note", ""), ""],
        ["초상화 경로", sc.get("portrait", ""), ""],
        ["메인 시나리오 구성", f"총 {len(main_ev['chapters'])}장 / {sum(len(c['stages']) for c in main_ev['chapters'])}단계", "1~5장 (Rank 1~5 연동)"],
        ["튜토리얼 구성", f"{sc['tutorial']} 총 {len(tut_steps)}단계", "12단계: 설화 사이드 퀘스트 필수 연동"],
        ["김만덕 전용 이벤트", f"{len(mandeok_excl_ids)}종", ", ".join(dname(eid, names) for eid in mandeok_excl_ids)],
        ["제주 전 직업 공통 이벤트", f"{len(jeju_shared_ids)}종", "상인·어사·도사·본편 모두 제주에서 진행 가능"],
        ["제주 유산 전설·은닉지", "전설 3종 + 비전 3종 + 은닉지 5곳", "중·후반 재방문 시 해금(Rank 2~4)"],
    ]

    # Sheet 2 & 3: 메인 시나리오 1~5장 & 상세 대사
    s2 = [["장", "등급(Rank)", "장 제목", "단계", "장소(노드)", "노드 ID", "액션", "화자", "줄거리 요약", "납품/전투/미니게임", "선택지 및 효과", "단계 효과/플래그"]]
    s3 = [["장", "장 제목", "단계", "장소", "배경", "순번", "화자(표정)", "대사"]]
    for ch in main_ev["chapters"]:
        for idx, st in enumerate(ch["stages"], 1):
            node_id = st["node"]
            s2.append([
                ch["chapter"],
                ch["tier"],
                ch["title"],
                idx,
                dname(node_id, names),
                node_id,
                ACTION_KO.get(st.get("action", "talk"), st.get("action", "")),
                fmt_speaker(st.get("who", ""), names),
                st.get("text", ""),
                fmt_stage_detail(st, names),
                fmt_choices(st, names),
                fmt_effects(st.get("effects", {}), names) or "-",
            ])
            dlg = st.get("dialogue", {})
            for li, ln in enumerate(dlg.get("lines", []), 1):
                s3.append([
                    ch["chapter"],
                    ch["title"],
                    idx,
                    dname(node_id, names),
                    dlg.get("bg", ""),
                    li,
                    fmt_speaker(ln.get("who", ""), names),
                    ln.get("text", ""),
                ])

    # Sheet 4: 튜토리얼 13단계
    s4 = [["단계", "ID", "제목", "복순 안내 대사", "진행 힌트", "완료 조건"]]
    for idx, step in enumerate(tut_steps, 1):
        s4.append([
            idx,
            step["id"],
            step["title"],
            step["text"],
            step["hint"],
            fmt_cond(step["cond"], names),
        ])

    # Sheet 5 & 6: 전용 & 제주 이벤트 (발동 조건/단계 + 상세 대사)
    s5 = [["구분", "이벤트 ID", "이벤트명", "장르", "등급", "발동 조건", "단계", "장소", "액션", "화자", "줄거리 요약", "선택지 및 효과", "단계 효과 / 전투·미니게임", "기한(일)", "도감 해설"]]
    s6 = [["구분", "이벤트 ID", "이벤트명", "단계", "장소", "배경", "순번", "화자(표정)", "대사"]]

    grouped = (
        [("김만덕 전용", eid) for eid in mandeok_excl_ids]
        + [("제주 공통(김만덕 포함)", eid) for eid in jeju_shared_ids]
        + [("타 직업 제주 방문 전용(참고)", eid) for eid in other_class_jeju_ids]
    )
    for cat, eid in grouped:
        ev = ev_by_id.get(eid)
        if not ev:
            continue
        for idx, st in enumerate(ev.get("stages", []), 1):
            node_id = st.get("node", "")
            detail_parts = []
            sd = fmt_stage_detail(st, names)
            if sd != "-":
                detail_parts.append(sd)
            fx_s = fmt_effects(st.get("effects", {}), names)
            if fx_s:
                detail_parts.append(fx_s)
            s5.append([
                cat,
                eid,
                ev["name"],
                ev.get("lore", ""),
                ev.get("tier", 1),
                fmt_trigger(ev.get("trigger", {}), names),
                idx,
                dname(node_id, names),
                ACTION_KO.get(st.get("action", "talk"), st.get("action", "")),
                fmt_speaker(st.get("who", ""), names),
                st.get("text", ""),
                fmt_choices(st, names),
                " / ".join(detail_parts) if detail_parts else "-",
                ev.get("deadline_days", 0),
                ev.get("codex", ""),
            ])
            dlg = st.get("dialogue", {})
            for li, ln in enumerate(dlg.get("lines", []), 1):
                s6.append([
                    cat,
                    eid,
                    ev["name"],
                    idx,
                    dname(node_id, names),
                    dlg.get("bg", ""),
                    li,
                    fmt_speaker(ln.get("who", ""), names, "주인공" if "전용" not in cat or "참고" in cat else "김만덕"),
                    ln.get("text", ""),
                ])

    # Sheet 7: 제주 전설/비전 퀘스트 · 은닉지 5곳 · 핵심 동료/요리 요약
    s7 = [["분류", "ID", "이름", "요건 / 등급", "동선 / 위치", "주요 보상 및 효과", "해설 / 비고"]]
    jeju_quests = [
        q for q in story_doc.get("quests", [])
        if q.get("avail", {}).get("region") == "MAP_17" or any(str(x).startswith("ND_17_") for x in q.get("route", []))
    ]
    for q in jeju_quests:
        rt = " → ".join(dname(x, names) for x in q.get("route", []))
        rw = q.get("reward", {})
        rw_parts = []
        if rw.get("heritage_unlock"):
            rw_parts.append("전설 유산 잠금 해제: " + dname(rw["heritage_unlock"], names))
        if rw.get("item"):
            rw_parts.append("보상 아이템: " + dname(rw["item"], names))
        nar = story_doc.get("narratives", {}).get("quest:" + q["id"], {})
        ch_txt = []
        for stp in nar.get("steps", []):
            if stp.get("choices"):
                ch_txt.append(fmt_choices(stp, names))
        s7.append([
            f"유산 퀘스트({q.get('type')})",
            q["id"],
            q["name"],
            f"T{q.get('tier', 1)} · Rank≥{q.get('min_rank', 1)}",
            rt,
            " / ".join(rw_parts) if rw_parts else "-",
            nar.get("legend", "") + ("\n" + "\n".join(ch_txt) if ch_txt else ""),
        ])

    for n in regions_doc["nodes"]:
        if n.get("region") == "MAP_17" and n.get("hidden"):
            un = n.get("unlock", {})
            dc = n.get("discover", {})
            sa = un.get("sa", dc.get("sa", 0))
            rum = un.get("rumors", 1)
            sk = un.get("skill", dc.get("skill", "search"))
            s7.append([
                "제주 은닉지",
                n["id"],
                n["name"],
                f"사(士)≥{sa} · 소문≥{rum} · 방법={sk}",
                f"제주도 ({n['pos'][0]}, {n['pos'][1]})",
                f"연결 유산: {dname(n.get('heritage', ''), names)}",
                dc.get("clue", ""),
            ])

    for cid, note_extra in [
        ("cp_c28", "화북진 합류 · 뱃삯 30~50% 할인 · 폭우 할증 면제 · 항해 일수 1일 단축 · 물길 속도 +25~+50% · 길잡이 적합"),
        ("cp_c58", "어사 제주 방문 전용(탐라순력도 퀘스트) 합류 · 대정현~제주목 배경"),
        ("cp_jeju_simbang", "도사 제주 방문 전용(세경본풀이 자청비 퀘스트) 합류 · 스킬: 세경 오곡축원"),
    ]:
        crow = next(c for c in comp_doc["companions"] if c["id"] == cid)
        s7.append([
            "제주 관련 동료",
            cid,
            crow["name"],
            f"T{crow['tier']} · {crow.get('family', '')} · 지식 {crow.get('knowledge_add', {})}",
            " → ".join(dname(x, names) for x in crow.get("recruit", {}).get("route", [])),
            note_extra,
            crow.get("desc", ""),
        ])

    juk = next(f for f in food_doc["recipes"] if f["id"] == "fr_jeju_seolmundae_juk")
    s7.append([
        "제주 향토 구황식",
        juk["id"],
        juk["name"],
        f"T{juk['tier']} · {dname(juk['book'], names)}",
        "관음사 → 존자암(설문대할망 솥단지 퀘스트)",
        f"포만 +{juk['effect'].get('satiety', 0)} · 체력 회복 {int(juk['effect'].get('heal_pct', 0) * 100)}%",
        "재료: 곡물 ×1, 제주 미역 ×1",
    ])

    sheets = [
        ("01_개요_시나리오", s1),
        ("02_메인시나리오_1~5장", s2),
        ("03_메인_상세대사", s3),
        ("04_튜토리얼_13단계", s4),
        ("05_전용_및_제주이벤트", s5),
        ("06_이벤트_상세대사", s6),
        ("07_제주전설_은닉지_동료", s7),
    ]
    widths = {
        "01_개요_시나리오": [22, 48, 52],
        "02_메인시나리오_1~5장": [6, 10, 20, 6, 18, 28, 16, 18, 48, 28, 44, 28],
        "03_메인_상세대사": [6, 18, 6, 18, 36, 6, 20, 64],
        "04_튜토리얼_13단계": [6, 16, 20, 56, 42, 34],
        "05_전용_및_제주이벤트": [22, 24, 30, 8, 6, 30, 6, 18, 16, 18, 46, 44, 32, 8, 44],
        "06_이벤트_상세대사": [20, 24, 28, 6, 18, 36, 6, 20, 64],
        "07_제주전설_은닉지_동료": [18, 28, 30, 26, 36, 44, 54],
    }

    OUT.parent.mkdir(parents=True, exist_ok=True)
    xlsx_io.write(OUT, sheets, widths=widths)

    # Round-trip check
    rb = xlsx_io.read(OUT)
    for name, rows in sheets:
        got = len(rb.get(name, []))
        assert got == len(rows), f"Sheet {name} row mismatch: {got} != {len(rows)}"
        print(f"✓ {name}: {got}행 (검증 완료)", flush=True)
    print(f"SAVED: {OUT}", flush=True)


if __name__ == "__main__":
    main()
