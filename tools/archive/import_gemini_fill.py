#!/usr/bin/env python3
"""제미나이 빈칸 채우기 결과 반영 (docs/제미나이_빈칸채우기_요청.md 의 1~6번).

  python tools/import_gemini_fill.py <받은 파일 폴더>           # 검사만 (아무것도 안 바꿈)
  python tools/import_gemini_fill.py <받은 파일 폴더> --apply   # 통과한 항목을 반영

반영 위치
  desc_fill · trade_quest_talk → data_src/overrides/64_gemini_fill.json + 지금 data/ (overrides.py apply 단독 실행 금지라 여기서 좁게 적용)
  road_events_new · banter_new → data/27_road_events.json (수동 시트, 덧붙임)
  outpost_jobs_text            → data/29_outpost_jobs.json (수동 시트, 글만 교체)
  events_outline               → 반영 안 함(개요) — 게임 형식 변환은 따로
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
OUT = ROOT / "data_src" / "overrides" / "64_gemini_fill.json"
WHO = re.compile(r"^(hero|narration|npc:[a-z_]+(:[^@]+)?|cp_\w+|enemy:\w+)(@\w+)?$")
errors = []


def E(msg):
    errors.append(msg)


def read(path):
    text = path.read_text(encoding="utf-8-sig").strip()
    if text.startswith("```"):  # 대화창에서 복사하면 붙는 코드 울타리
        text = re.sub(r"^```\w*\n|\n```$", "", text)
    return json.loads(text)


def load(name):
    return read(DATA / name)


def save_keep_format(name, obj):
    raw = (DATA / name).read_bytes().decode("utf-8")
    m = re.search(r"\n( +)\S", raw.replace("\r\n", "\n"))
    out = json.dumps(obj, ensure_ascii=False, indent=len(m.group(1)) if m else 1) + ("\n" if raw.endswith("\n") else "")
    if "\r\n" in raw:
        out = out.replace("\n", "\r\n")
    (DATA / name).write_bytes(out.encode("utf-8"))


def lines_ok(where, lines):
    if not isinstance(lines, list) or not lines:
        E(f"{where}: 대사 줄이 없음")
        return False
    for i, ln in enumerate(lines):
        if not isinstance(ln, dict) or not str(ln.get("text", "")).strip() or not WHO.match(str(ln.get("who", ""))):
            E(f"{where}[{i}]: who/text 형식 오류 {str(ln)[:60]}")
            return False
    return True


def text_ok(where, v, limit):
    if not isinstance(v, str) or not v.strip() or len(v) > limit:
        E(f"{where}: 비었거나 {limit}자 초과")
        return False
    return True


def main():
    args = [a for a in sys.argv[1:] if a != "--apply"]
    apply = "--apply" in sys.argv
    if not args or not pathlib.Path(args[0]).is_dir():
        print(__doc__)
        return 2
    src = pathlib.Path(args[0])
    got = {p.stem: p for p in src.glob("*.json")}
    known = {"desc_fill", "trade_quest_talk", "road_events_new", "banter_new", "events_outline", "outpost_jobs_text"}
    for name in sorted(set(got) - known):
        print(f"  (모르는 파일 건너뜀: {name}.json)")
    docs = {}
    for name, p in got.items():
        if name in known:
            try:
                docs[name] = read(p)
            except Exception as ex:
                E(f"{name}.json: JSON 오류 {ex}")

    region_ids = {r["id"] for r in load("regions.json")["regions"]}
    node_ids = {n["id"] for n in load("regions.json")["nodes"]}
    comp_ids = {c["id"] for c in load("13_companions.json")["companions"]}
    rows, count = {}, {}

    desc_ids = {r["id"] for f, k in (("04_food_staples.json", "foods"), ("07_mounts.json", "mounts"), ("08_capture_tools.json", "tools")) for r in load(f)[k]}
    for it in docs.get("desc_fill", []):
        i = it.get("id")
        if i not in desc_ids:
            E(f"desc_fill {i}: 없는 id")
        elif text_ok(f"desc_fill {i}", it.get("desc"), 90):
            rows.setdefault(i, {})["desc"] = it["desc"].strip()
            count["설명"] = count.get("설명", 0) + 1

    tq_ids = {r["id"] for r in load("03_specialties.json")["trade_quests"]}
    for it in docs.get("trade_quest_talk", []):
        i = it.get("id")
        if i not in tq_ids:
            E(f"trade_quest_talk {i}: 없는 id")
            continue
        patch = {}
        if it.get("desc") and text_ok(f"{i} desc", it["desc"], 90):
            patch["desc"] = it["desc"].strip()
        for key in ("accept", "deliver_dialogue"):
            if it.get(key) and lines_ok(f"{i} {key}", it[key]):
                patch[key] = it[key]
        if patch:
            rows.setdefault(i, {}).update(patch)
            count["무역 대사"] = count.get("무역 대사", 0) + 1

    road = load("27_road_events.json")
    ev_keys = {k for e in road["road_events"] for k in e}
    have = {e["id"] for e in road["road_events"]}
    new_events = []
    for it in docs.get("road_events_new", []):
        i = str(it.get("id", ""))
        if not i.startswith("re_") or i in have:
            E(f"road_events_new {i}: re_ 로 시작하는 새 id 여야 함")
        elif set(it) - ev_keys:
            E(f"road_events_new {i}: 모르는 키 {sorted(set(it) - ev_keys)}")
        elif not set(it.get("regions", [])) <= region_ids | {"*"}:
            E(f"road_events_new {i}: 없는 권역")
        elif lines_ok(i, it.get("dialogue", {}).get("lines")):
            have.add(i)
            new_events.append(it)
    count["길 이벤트"] = len(new_events)

    banter_ids = {b["id"] for b in road["banter"]}
    triggers = {b.get("trigger") for b in road["banter"]}
    new_banter = []
    for n, it in enumerate(docs.get("banter_new", [])):
        cid = it.get("companion")
        if cid not in comp_ids:
            E(f"banter_new[{n}]: 없는 동료 {cid}")
            continue
        bid, k = str(it.get("id") or ""), 1
        while not bid or bid in banter_ids:  # id 가 없거나 겹치면 새로 매김
            bid, k = f"bn_gm_{cid}_{k}", k + 1
        if it.get("trigger") not in triggers:
            E(f"banter_new {cid}: trigger 는 {sorted(triggers)} 중 하나")
        elif not set(it.get("regions", ["*"])) <= region_ids | {"*"} or not set(it.get("nodes", [])) <= node_ids:
            E(f"banter_new {cid}: 없는 권역·지점")
        elif text_ok(f"banter_new {cid}", it.get("text"), 120):
            banter_ids.add(bid)
            new_banter.append({**it, "id": bid})
    count["동료 한마디"] = len(new_banter)

    jobs = load("29_outpost_jobs.json")
    by_job = {j["id"]: j for j in jobs["jobs"]}
    job_edits = 0
    for it in docs.get("outpost_jobs_text", []):
        j = by_job.get(it.get("id"))
        if j is None:
            E(f"outpost_jobs_text {it.get('id')}: 없는 id")
            continue
        for key, limit in (("name", 16), ("desc", 90), ("done", 90)):
            if it.get(key) and text_ok(f"{j['id']} {key}", it[key], limit):
                j[key] = it[key].strip()
        job_edits += 1
    count["파견 의뢰 글"] = job_edits

    if "events_outline" in docs:
        print(f"  events_outline: {len(docs['events_outline'])}건 — 개요라 자동 반영하지 않음(변환 작업 필요)")
    print("통과:", " · ".join(f"{k} {v}" for k, v in count.items() if v) or "없음")
    for msg in errors[:40]:
        print("  ✗", msg)
    if errors:
        print(f"오류 {len(errors)}건 — 오류 항목은 빼고 반영됩니다.")
    if not apply:
        print("검사만 했습니다. 반영하려면 --apply")
        return 1 if errors else 0

    if rows:
        sys.path.insert(0, str(ROOT / "tools"))
        from overrides import get_path, leaves, row_index, set_path
        prev = read(OUT)["rows"] if OUT.exists() else {}
        for i, patch in rows.items():
            prev.setdefault(i, {}).update(patch)
        OUT.write_text(json.dumps({"_about": "tools/import_gemini_fill.py 가 만든 파일(제미나이 설명·대사).", "rows": prev},
                                  ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        all_docs = {p.name: load(p.name) for p in sorted(DATA.glob("*.json"))}
        idx = row_index(all_docs)
        dirty = set()
        for rid, patch in rows.items():
            fn, _, row = idx[rid]
            for path, val in leaves(patch):
                if get_path(row, path) != val:
                    set_path(row, path, val)
                    dirty.add(fn)
        for fn in sorted(dirty):
            save_keep_format(fn, all_docs[fn])
    if new_events or new_banter:
        road["road_events"] += new_events
        road["banter"] += new_banter
        save_keep_format("27_road_events.json", road)
    if job_edits:
        save_keep_format("29_outpost_jobs.json", jobs)
    print("반영 완료 — bash tools/run_checks.sh full 로 확인하세요.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
