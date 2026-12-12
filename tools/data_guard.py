#!/usr/bin/env python3
"""data/ 직접 수정 감지 — 파이프라인이 덮어쓰기 전에 사람이 data/*.json 을 고쳤는지 확인한다.

  python3 tools/data_guard.py check      마지막 파이프라인 결과(스냅숏)와 비교. 바뀐 게 있으면
                                        data_src/overrides/_captured_<날짜>.json 초안을 쓰고 exit 1
  python3 tools/data_guard.py snapshot   지금 data/*.json 을 스냅숏으로 저장(파이프라인 성공 뒤 자동)

초안 파일은 이름이 '_' 로 시작해 적용되지 않는다. 내용을 확인해 data_src/overrides/<번호>_<주제>.json 으로
이름을 바꾸면(또는 필요한 칸만 local.json 에 옮기면) 다음 파이프라인부터 반영된다.
수동 시트(25~28)는 생성기가 덮어쓰지 않으므로 검사하지 않는다. 무시하고 덮어쓰려면 run_pipeline.py --force.
"""
import datetime
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import DATA, SRC  # noqa: E402

SNAP = SRC / "_snapshot"            # .gitignore
MANUAL = ("25_", "26_", "27_", "28_", "29_")


def watched():
    return sorted(p for p in DATA.glob("*.json") if not p.name.startswith(MANUAL))


def diff(old, new):
    """dict 깊은 비교 → 새 값만 담은 dict (목록·값은 통째로)"""
    if isinstance(old, dict) and isinstance(new, dict):
        out = {}
        for k, v in new.items():
            if k not in old:
                out[k] = v
            elif old[k] != v:
                out[k] = diff(old[k], v)
        return out
    return new


def capture(name, old, new, acc):
    if name == "00_overview.json":
        acc["overview"] = diff(old, new)
        return
    for key, rows in new.items():
        orows = old.get(key)
        if isinstance(rows, list) and rows and all(isinstance(r, dict) and "id" in r for r in rows) and isinstance(orows, list):
            oidx = {r.get("id"): r for r in orows if isinstance(r, dict)}
            for r in rows:
                o = oidx.get(r["id"])
                if o is None:
                    acc["add"].setdefault(f"{name}:{key}", []).append(r)
                elif o != r:
                    acc["rows"][r["id"]] = diff(o, r)
            gone = set(oidx) - {r["id"] for r in rows}
            if gone:
                acc["_removed"].append(f"{name}:{key} 에서 지운 행 {sorted(gone)[:10]} — overrides 로는 지울 수 없음, 생성 원천에서 지우세요")
        elif orows != rows:
            acc["docs"].setdefault(name, {})[key] = diff(orows, rows) if isinstance(rows, dict) and isinstance(orows, dict) else rows


def check():
    if not SNAP.exists():
        print("[data_guard] 스냅숏 없음(첫 실행) — 검사 생략")
        return 0
    changed = []
    acc = {"rows": {}, "overview": {}, "docs": {}, "add": {}, "_removed": []}
    for p in watched():
        s = SNAP / p.name
        if not s.exists() or s.read_bytes() == p.read_bytes():
            continue
        changed.append(p.name)
        try:
            capture(p.name, json.loads(s.read_text(encoding="utf-8")), json.loads(p.read_text(encoding="utf-8")), acc)
        except Exception as e:
            acc["_removed"].append(f"{p.name}: 비교 실패 {e}")
    if not changed:
        print(f"[data_guard] data/ 직접 수정 없음 ({len(watched())}개 파일)")
        return 0
    out = SRC / "overrides" / f"_captured_{datetime.date.today().isoformat()}.json"
    doc = {"_about": f"tools/data_guard.py 가 data/ 직접 수정({', '.join(changed)})을 옮긴 초안. 확인 후 '_' 없는 이름으로 바꾸면 적용됨"}
    if acc["_removed"]:
        doc["_notes"] = acc["_removed"]
    for k in ("rows", "overview", "docs", "add"):
        if acc[k]:
            doc[k] = acc[k]
    out.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"[data_guard] ✗ data/ 를 직접 고친 파일 {len(changed)}개: {', '.join(changed)}")
    print(f"  파이프라인이 덮어쓰면 사라집니다. 초안 → {out.relative_to(SRC.parent)}")
    print("  확인 후 이름에서 '_' 를 빼 data_src/overrides 에 두고 다시 실행하세요(무시하려면 run_pipeline.py --force).")
    return 1


def snapshot():
    if SNAP.exists():
        shutil.rmtree(SNAP)
    SNAP.mkdir(parents=True)
    for p in watched():
        shutil.copy2(p, SNAP / p.name)
    print(f"[data_guard] 스냅숏 저장 {len(watched())}개")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    if cmd == "snapshot":
        snapshot()
    else:
        sys.exit(check())
