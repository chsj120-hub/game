#!/usr/bin/env python3
"""데이터 파이프라인 한 번에 실행 — Option A(data/*.json 단일 원본) 기준 검증·시뮬·산출물 내보내기.

  python3 tools/run_pipeline.py            전체(검증 → 밸런스·이동·교역 시뮬 → 매니페스트·엑셀·대본 내보내기)
  python3 tools/run_pipeline.py --fast     전투 밸런스 시뮬(balance_sim) 생략 — 문구·경로만 고쳤을 때
  python3 tools/run_pipeline.py --terrain  노드 좌표가 바뀌었을 때 지형 마스크·밑그림도 재생성(약 3분)
  python3 tools/run_pipeline.py --from validate_data   특정 단계부터
실패하면 그 단계에서 멈추고 마지막 출력 20줄을 보여 준다. 병렬 시뮬 코어 수: 환경 변수 SIM_JOBS (기본 = CPU 수).
"""
import argparse
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# (이름, 인자, 종류)  종류: check 검증 · sim 시뮬 · out 내보내기 (Option A: data/*.json 단일 원본 보존)
STEPS = [
    ("validate_data", [], "check"),
    ("balance_sim", ["--trials", "150"], "sim"),
    ("travel_sim", [], "check"),
    ("trade_sim", [], "check"),
    ("gen_asset_manifest", [], "out"),
    ("export_xlsx", [], "out"),
    ("story_tool", ["export"], "out"),         # docs/대화_서사.xlsx 내보내기
    ("report_heritage450", [], "out"),
]
TERRAIN = ("gen_terrain", ["--jobs", "8"], "out")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--fast", action="store_true", help="전투·DB-15 밸런스 시뮬 생략")
    ap.add_argument("--terrain", action="store_true", help="지형 마스크·밑그림 재생성 포함")
    ap.add_argument("--from", dest="start", help="이 단계부터 실행")
    ap.add_argument("--force", action="store_true", help="하위 호환용(Option A에서는 무시됨)")
    a = ap.parse_args()
    steps = STEPS + ([TERRAIN] if a.terrain else [])
    if a.start:
        names = [s[0] for s in steps]
        if a.start not in names:
            sys.exit(f"단계 이름: {', '.join(names)}")
        steps = steps[names.index(a.start):]
    total, rows = time.time(), []
    for name, args, kind in steps:
        if a.fast and kind == "sim":
            rows.append((name, "생략", 0.0))
            continue
        t0 = time.time()
        script = str(ROOT / "tools" / f"{name}.py")
        cmd = [sys.executable, "-c",
               f"import sys, runpy; sys.path.insert(0, {str(ROOT / 'tools')!r}); sys.argv = {[script, *args]!r}; runpy.run_path({script!r}, run_name='__main__')"]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
        dt = time.time() - t0
        out = (r.stdout + r.stderr).strip().splitlines()
        tail = next((x for x in reversed(out) if x.strip()), "")
        rows.append((name, "OK" if r.returncode == 0 else f"실패({r.returncode})", dt))
        print(f"  {'✓' if r.returncode == 0 else '✗'} {name:<22} {dt:6.1f}s  {tail[:90]}", flush=True)
        if r.returncode != 0:
            print("\n".join(out[-20:]))
            sys.exit(f"\n✗ {name} 에서 멈춤 — 위 메시지를 확인하세요.")
    print(f"\n전체 {time.time() - total:.1f}s · {sum(1 for r in rows if r[1] == 'OK')}단계 OK" + (" · 시뮬 생략(--fast)" if a.fast else ""))


if __name__ == "__main__":
    main()
