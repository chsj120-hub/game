#!/usr/bin/env python3
"""시나리오 작성·반영 도우미 — 노드 찾기 · 새 시나리오 틀 만들기 · 검사 · data/ 직접 추가.

  python3 tools/scenario_tool.py nodes 제주            이름·권역에 '제주'가 들어간 노드 (id · 유형 · 시설)
  python3 tools/scenario_tool.py nodes 평안 남부 --type city
  python3 tools/scenario_tool.py ids minigame          미니게임 id 목록 (enemy · item · instance · class 도 가능)
  python3 tools/scenario_tool.py new sc_my_story 김아무개 cls_merchant @한양 경조   새 파일 틀
  python3 tools/scenario_tool.py check [파일...]       시나리오 파일 검사(+장별 이동 거리·게임 시간)
  python3 tools/scenario_tool.py add data_src/scenarios/sc_my_story.json [--check] [--replace]
      시나리오 1편을 data/20_events.json · data/23_tutorial.json 에 추가만 한다.
      같은 id 가 이미 있으면 덮어쓰지 않고 중단하며, --replace 를 줄 때만 교체한다.
      --check 는 파일을 쓰지 않고 바뀔 내용만 보고한다.
"""
import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import scenario_lib as SL  # noqa: E402
from common import DATA, ROOT, load_fmt, save_fmt  # noqa: E402


def nodes(args):
    w = SL.World()
    t = args[args.index("--type") + 1] if "--type" in args else None
    words = [a for i, a in enumerate(args) if not a.startswith("--") and not (i > 0 and args[i - 1] == "--type")]
    q = " ".join(words)
    rows = [n for n in w.nodes.values() if (q in n["name"] or q in w.rname[n["region"]]) and (not t or n["type"] == t)]
    for n in sorted(rows, key=lambda n: (n["region"], n["hidden"], n["type"], n["name"])):
        ref = f"@{w.rname[n['region']]}:{n['name']}" if n["name"] in w.dup else f"@{n['name']}"
        her = len(n.get("heritage_ids", [])) or (1 if n.get("heritage") else 0)
        print(f"  {ref:<32} {n['id']:<44} {w.rname[n['region']]:<6} {n.get('type_label', n['type']):<10}"
              f"{' 은닉' if n['hidden'] else '     '}  유산 {her}  시설 {','.join(n['facilities'])}")
    print(f"{len(rows)}곳 — 시나리오 파일에는 왼쪽 '@…' 표기나 id 를 그대로 쓰면 됩니다.")


KINDS = {"minigame": ("21_minigames.json", "minigames"), "enemy": ("12_enemies.json", "enemies"), "instance": ("17_instances.json", "instances"),
         "class": ("19_classes_knowledge.json", "classes")}


def ids(args):
    kind = args[0] if args else ""
    if kind == "item":
        for fn, key in (("03_specialties.json", "specialties"), ("04_food_staples.json", "foods"), ("05_materials.json", "materials"),
                        ("10_herbs.json", "herbs"), ("15_recipe_books.json", "books")):
            for r in json.loads((DATA / fn).read_text(encoding="utf-8"))[key]:
                print(f"  {r['id']:<30} {r['name']}  ({fn[:2]} · {r.get('tier', '')}등급)")
        return
    if kind not in KINDS:
        sys.exit("종류: minigame · enemy · instance · class · item")
    fn, key = KINDS[kind]
    for r in json.loads((DATA / fn).read_text(encoding="utf-8"))[key]:
        extra = r.get("impl", "") or (f"{r.get('tier')}등급 {r.get('kind', '')}" if kind == "enemy" else r.get("desc", "")[:30])
        print(f"  {r['id']:<30} {r['name']}  {extra}")


TEMPLATE = {
    "_안내": "시나리오 1편 = 이 파일 하나. 노드는 '@이름'(동명 노드는 '@권역:이름'). 저장 후 python3 tools/scenario_tool.py check → add",
    "scenario": {"id": "", "name": "", "hero_name": "", "class": "", "start_node": "", "money": 400, "items": {},
                 "desc": "시작 화면에 나오는 한두 줄 소개"},
    "main": {"name": "", "lore": "창작", "era_note": "",
             "chapters": [
                 {"chapter": 1, "tier": 1, "title": "1장 제목", "stages": [
                     {"node": "", "action": "talk", "text": "1장 첫 장면 대사"},
                     {"node": "", "action": "choice", "text": "선택 장면",
                      "choices": [{"id": "a", "text": "선택지 A", "effects": {"knowledge_xp": {"sang": 30}}},
                                  {"id": "b", "text": "선택지 B", "effects": {"money_mult": 1.3}}]}]},
                 {"chapter": 2, "tier": 2, "title": "", "stages": [{"node": "", "action": "talk", "text": ""}, {"node": "", "action": "talk", "text": ""}]},
                 {"chapter": 3, "tier": 3, "title": "", "stages": [{"node": "", "action": "talk", "text": ""}, {"node": "", "action": "talk", "text": ""}, {"node": "", "action": "talk", "text": ""}]},
                 {"chapter": 4, "tier": 4, "title": "", "stages": [{"node": "", "action": "talk", "text": ""}, {"node": "", "action": "talk", "text": ""}, {"node": "", "action": "talk", "text": ""}]},
                 {"chapter": 5, "tier": 5, "title": "", "stages": [{"node": "", "action": "talk", "text": ""}, {"node": "", "action": "talk", "text": ""}, {"node": "", "action": "talk", "text": ""}, {"node": "", "action": "talk", "text": ""}]}]},
    "tutorial": [],
    "events": [],
}


def new(args):
    if len(args) < 4:
        sys.exit("사용: new sc_아이디 주인공이름 cls_직업 @시작노드")
    sid, hero, cls, start = args[0], args[1], args[2], " ".join(args[3:])
    p = SL.SC_DIR / f"{sid}.json"
    if p.exists():
        sys.exit(f"이미 있음: {p}")
    d = json.loads(json.dumps(TEMPLATE, ensure_ascii=False))
    d["scenario"].update(id=sid, name=f"[시나리오] {hero} 편", hero_name=hero, **{"class": cls}, start_node=start)
    d["main"]["name"] = f"{hero} — (제목)"
    for ch in d["main"]["chapters"]:
        for st in ch["stages"]:
            st["node"] = start
    SL.SC_DIR.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    rel = p.relative_to(ROOT)
    print(f"✓ {rel} — 노드·대사를 채운 뒤 check 로 검사하고, python3 tools/scenario_tool.py add {rel} 로 data/ 에 추가하세요.")


def travel_hours(w, a, b):
    """두 노드 사이 최단 게임 시간(h, 도보·배율 1) — 장 설계 참고용"""
    import heapq
    ov = json.loads((DATA / "00_overview.json").read_text(encoding="utf-8"))["movement"]
    reg = json.loads((DATA / "regions.json").read_text(encoding="utf-8"))
    g = {}
    for e in reg["edges"] + reg["border_links"]:
        h = e["li"] * reg["px_per_li"] / (ov["v_base"] + 10) / ov["terrain"].get(e["terrain"], 1.0) * ov["game_minutes_per_walk_second"] / 60
        g.setdefault(e["a"], []).append((e["b"], h, e["li"]))
        g.setdefault(e["b"], []).append((e["a"], h, e["li"]))
    for e in reg["sea_routes"]:
        g.setdefault(e["a"], []).append((e["b"], 24.0 * e["days"], 0))
        g.setdefault(e["b"], []).append((e["a"], 24.0 * e["days"], 0))
    dist, pq = {a: (0.0, 0.0)}, [(0.0, 0.0, a)]
    while pq:
        d, li, u = heapq.heappop(pq)
        if u == b:
            return d, li
        if d > dist[u][0]:
            continue
        for v, h, l in g.get(u, []):
            if d + h < dist.get(v, (1e18, 0))[0]:
                dist[v] = (d + h, li + l)
                heapq.heappush(pq, (d + h, li + l, v))
    return None, None


def check(args):
    w = SL.World()
    files = [_resolve_scenario_path(a) for a in args] if args else sorted(SL.SC_DIR.glob("*.json"))
    bad = 0
    for f in files:
        sc, main, steps, events, errs = SL.load_file(f, w)
        if sc is None:
            print(f"■ {f.name} — 이벤트 묶음 {len(events)}건")
            for e in errs:
                print(f"   ✗ {e}")
            bad += len(errs)
            continue
        print(f"■ {f.name} — {sc.get('name')} ({sc.get('hero_name')}, {sc.get('class')})")
        if errs:
            bad += len(errs)
            for e in errs:
                print(f"   ✗ {e}")
            continue
        prev = sc["start_node"]
        for ch in main["chapters"]:
            legs = []
            for st in ch["stages"]:
                h, li = travel_hours(w, prev, st["node"])
                legs.append(f"{w.nodes[st['node']]['name']}({'?' if h is None else f'{li:.0f}리·{h:.0f}h'})")
                prev = st["node"]
            print(f"   ✓ {ch['chapter']}장 [{ch['tier']}등급·Rank {ch['tier']}] {ch.get('title', '')}: " + " → ".join(legs))
        print(f"   ✓ 튜토리얼 {len(steps)}단계 · 추가 이벤트 {len(events)}")
    print("\n검사 통과 — python3 tools/scenario_tool.py add <파일> 로 data/ 에 추가" if not bad else f"\n오류 {bad}건")
    return 1 if bad else 0


def _resolve_scenario_path(arg):
    p = Path(arg)
    if p.exists():
        return p
    p2 = ROOT / arg
    if p2.exists():
        return p2
    name = arg if arg.endswith(".json") else f"{arg}.json"
    p3 = SL.SC_DIR / name
    if p3.exists():
        return p3
    sys.exit(f"시나리오 파일을 찾을 수 없습니다: {arg}")


def _other_table_ids():
    """20_events(events/main_scenarios)·23_tutorial(scenarios/steps) 외의 모든 data/*.json 레코드 id 집합."""
    skip = {
        ("20_events.json", "events"),
        ("20_events.json", "main_scenarios"),
        ("23_tutorial.json", "scenarios"),
        ("23_tutorial.json", "steps"),
    }
    ids_ = set()
    for f in sorted(DATA.glob("*.json")):
        d = json.loads(f.read_bytes().decode("utf-8"))
        if not isinstance(d, dict):
            continue
        for k, v in d.items():
            if (f.name, k) in skip or not isinstance(v, list):
                continue
            for r in v:
                if isinstance(r, dict) and "id" in r:
                    ids_.add(r["id"])
    return ids_


def add(args):
    ap = argparse.ArgumentParser(prog="scenario_tool.py add")
    ap.add_argument("target", help="시나리오 JSON 파일 경로 또는 id (예: data_src/scenarios/sc_my_story.json)")
    ap.add_argument("--check", action="store_true", help="파일을 쓰지 않고 바뀔 내용만 보고")
    ap.add_argument("--replace", action="store_true", help="같은 id 가 이미 있을 때 교체 허용")
    a = ap.parse_args(args)

    path = _resolve_scenario_path(a.target)
    w = SL.World()
    sc, main, steps, events, errs = SL.load_file(path, w)
    if errs:
        print(f"✗ {path.name} 검사 오류 {len(errs)}건 — data/ 를 수정하지 않았습니다:")
        for e in errs:
            print(f"  - {e}")
        return 1
    if sc is None and not events:
        print(f"추가할 항목이 없습니다: {path.name}")
        return 0

    # 1) 파일 내부 id 중복 검사
    internal = {}
    dup_errs = []
    for label, rid in (
        ([("scenario", sc["id"])] if sc else [])
        + ([("main", main["id"])] if main else [])
        + [(f"tutorial[{i}]", st["id"]) for i, st in enumerate(steps)]
        + [(f"events[{i}]", ev["id"]) for i, ev in enumerate(events)]
    ):
        if rid in internal:
            dup_errs.append(f"파일 내 id 중복: '{rid}' ({internal[rid]} / {label})")
        else:
            internal[rid] = label
    if dup_errs:
        print("✗ " + "\n✗ ".join(dup_errs))
        return 1

    ev_doc, fmt_20 = load_fmt("20_events.json")
    tut_doc, fmt_23 = load_fmt("23_tutorial.json")

    cur_sc = tut_doc.setdefault("scenarios", [])
    cur_steps = tut_doc.setdefault("steps", [])
    cur_mains = ev_doc.setdefault("main_scenarios", [])
    cur_events = ev_doc.setdefault("events", [])

    # 2) 다른 테이블과의 교차 id 충돌 검사 (--replace 여부와 무관하게 차단)
    other_ids = _other_table_ids()
    sc_ids_cur = {r["id"] for r in cur_sc if "id" in r}
    step_ids_cur = {r["id"] for r in cur_steps if "id" in r}
    main_ids_cur = {r["id"] for r in cur_mains if "id" in r}
    ev_ids_cur = {r["id"] for r in cur_events if "id" in r}

    cross = []
    if sc and sc["id"] in (other_ids | step_ids_cur | main_ids_cur | ev_ids_cur):
        cross.append(f"scenario id '{sc['id']}' 가 다른 테이블의 기존 id 와 충돌합니다.")
    if main and main["id"] in (other_ids | sc_ids_cur | step_ids_cur | ev_ids_cur):
        cross.append(f"main id '{main['id']}' 가 다른 테이블의 기존 id 와 충돌합니다.")
    for st in steps:
        if st["id"] in (other_ids | sc_ids_cur | main_ids_cur | ev_ids_cur):
            cross.append(f"tutorial step id '{st['id']}' 가 다른 테이블의 기존 id 와 충돌합니다.")
    for ev in events:
        if ev["id"] in (other_ids | sc_ids_cur | step_ids_cur | main_ids_cur):
            cross.append(f"event id '{ev['id']}' 가 다른 테이블의 기존 id 와 충돌합니다.")
    if cross:
        print("✗ 교차 id 충돌 — data/ 를 수정하지 않았습니다:\n  - " + "\n  - ".join(cross))
        return 1

    # 3) 같은 테이블 내 기존 항목 탐색
    sc_idx = next((i for i, r in enumerate(cur_sc) if sc and r.get("id") == sc["id"]), None)
    old_sc = cur_sc[sc_idx] if sc_idx is not None else None
    main_idxs = [i for i, r in enumerate(cur_mains)
                 if main and (r.get("id") == main["id"] or (sc and r.get("scenario") == sc["id"]))]
    incoming_step_ids = {st["id"] for st in steps}
    tut_names = set()
    if sc and sc.get("tutorial"):
        tut_names.add(sc["tutorial"])
    if old_sc and old_sc.get("tutorial"):
        old_tut = old_sc["tutorial"]
        if not any(r.get("tutorial") == old_tut for j, r in enumerate(cur_sc) if j != sc_idx):
            tut_names.add(old_tut)
    step_idxs = [i for i, r in enumerate(cur_steps)
                 if r.get("id") in incoming_step_ids or (tut_names and r.get("tutorial") in tut_names)]
    ev_matches = [(ev, next((i for i, r in enumerate(cur_events) if r.get("id") == ev["id"]), None)) for ev in events]

    conflicts = []
    if sc_idx is not None:
        conflicts.append(f"data/23_tutorial.json scenarios: {sc['id']}")
    for mi in main_idxs:
        conflicts.append(f"data/20_events.json main_scenarios: {cur_mains[mi].get('id')}")
    if step_idxs:
        matched_tuts = sorted({cur_steps[i].get("tutorial", cur_steps[i].get("id", "")) for i in step_idxs})
        conflicts.append(f"data/23_tutorial.json steps: {', '.join(matched_tuts)} ({len(step_idxs)}단계)")
    for ev, ei in ev_matches:
        if ei is not None:
            conflicts.append(f"data/20_events.json events: {ev['id']}")

    if conflicts and not a.replace:
        print("✗ 이미 존재하는 id 가 있어 중단했습니다(덮어쓰지 않음):")
        for c in conflicts:
            print(f"  - {c}")
        print("기존 항목을 교체하려면 --replace 를 붙여 다시 실행하세요.")
        return 1

    # 4) 메모리 상에서 변경 반영 및 실제 diff 기록
    changes_20 = []
    changes_23 = []

    if sc is not None:
        if sc_idx is not None:
            if cur_sc[sc_idx] != sc:
                cur_sc[sc_idx] = sc
                changes_23.append(f"교체 scenarios: {sc['id']} ({sc.get('name', '')})")
        else:
            cur_sc.append(sc)
            changes_23.append(f"추가 scenarios: {sc['id']} ({sc.get('name', '')})")

    if step_idxs:
        old_steps = [cur_steps[i] for i in step_idxs]
        if old_steps != steps:
            first = step_idxs[0]
            drop = set(step_idxs)
            new_steps = []
            inserted = False
            for i, row in enumerate(cur_steps):
                if i == first and not inserted:
                    new_steps.extend(steps)
                    inserted = True
                if i not in drop:
                    new_steps.append(row)
            tut_doc["steps"] = new_steps
            label = (sc.get("tutorial") if sc else "") or (old_sc.get("tutorial") if old_sc else "") or "steps"
            action = "삭제" if not steps else "교체"
            changes_23.append(f"{action} steps: {label} ({len(old_steps)}→{len(steps)}단계)")
    elif steps:
        cur_steps.extend(steps)
        changes_23.append(f"추가 steps: {sc['tutorial']} ({len(steps)}단계)")

    if main is not None:
        if main_idxs:
            old_mains = [cur_mains[i] for i in main_idxs]
            if old_mains != [main]:
                first = main_idxs[0]
                drop = set(main_idxs)
                new_mains = []
                for i, row in enumerate(cur_mains):
                    if i == first:
                        new_mains.append(main)
                    elif i not in drop:
                        new_mains.append(row)
                ev_doc["main_scenarios"] = new_mains
                changes_20.append(f"교체 main_scenarios: {main['id']} ({len(main.get('chapters', []))}장)")
        else:
            cur_mains.append(main)
            changes_20.append(f"추가 main_scenarios: {main['id']} ({len(main.get('chapters', []))}장)")

    for ev, ei in ev_matches:
        if ei is not None:
            if cur_events[ei] != ev:
                cur_events[ei] = ev
                changes_20.append(f"교체 events: {ev['id']} ({ev.get('name', '')})")
        else:
            cur_events.append(ev)
            changes_20.append(f"추가 events: {ev['id']} ({ev.get('name', '')})")

    if w.notes:
        print(f"[동선 자동 보정 {len(w.notes)}건]")
        for note in w.notes[:20]:
            print(f"  · {note}")
        if len(w.notes) > 20:
            print(f"  … 외 {len(w.notes) - 20}건")

    if not changes_20 and not changes_23:
        print("바뀐 항목이 없습니다. data/ 파일을 수정하지 않았습니다.")
        return 0

    if changes_20:
        print("■ data/20_events.json")
        for c in changes_20:
            print(f"  - {c}")
    if changes_23:
        print("■ data/23_tutorial.json")
        for c in changes_23:
            print(f"  - {c}")

    if a.check:
        print(f"[--check] 변경 예정: 20_events {len(changes_20)}건 · 23_tutorial {len(changes_23)}건 (파일은 쓰지 않음)")
        return 0

    if changes_20:
        save_fmt("20_events.json", ev_doc, fmt_20)
    if changes_23:
        save_fmt("23_tutorial.json", tut_doc, fmt_23)
    print(f"✓ 반영 완료: 20_events {len(changes_20)}건 · 23_tutorial {len(changes_23)}건 (다음: python3 tools/validate_data.py)")
    return 0


def main():
    cmds = {"nodes": nodes, "ids": ids, "new": new, "check": check, "add": add}
    if len(sys.argv) < 2 or sys.argv[1] not in cmds:
        print(__doc__)
        return 0
    return cmds[sys.argv[1]](sys.argv[2:]) or 0


if __name__ == "__main__":
    sys.exit(main())
