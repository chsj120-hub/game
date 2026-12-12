#!/usr/bin/env bash
# 점검 스크립트 — 결과는 몇 줄만 출력. 세이브·설정은 시작할 때 백업하고 끝나면 되돌림(직접 복사할 필요 없음).
#
#   bash tools/run_checks.sh quick [파일...]   바뀐 파일만: 데이터 검증 + 스크립트 읽기 점검 + 그 파일을 쓰는 테스트만 (보통 10~30초)
#   bash tools/run_checks.sh area 이름         영역별: economy(경제·밸런스) battle(전투) companion(동료·파견) world(이동·지도) ui(화면) dialogue(대사)
#   bash tools/run_checks.sh full              전부: 데이터 검증 + 밸런스(80회) + 모든 테스트(4개씩 동시 실행)
#   bash tools/run_checks.sh leak              메모리 누수 점검(화면 열고 닫기·전투 반복)
#   (인자 없이 실행 = full, 예전과 같음)
#
# quick 은 "git 에서 바뀐 파일"(또는 직접 준 파일)의 이름이 들어 있는 테스트만 고른다.
# 공용 뿌리(GameState·DataDB·Balance·Assets·Settings)나 data/ 가 바뀌면 영향이 넓어서 full 과 같게 돈다.
cd "$(dirname "$0")/.." || exit 1
export PYTHONUTF8=1
P="${PYTHON:-/c/AI/ComfyUI_windows_portable/python_embeded/python.exe}"
G="${GODOT:-/c/Users/USER/AppData/Local/Programs/Godot/Godot_v4.7.2-stable_win64_console.exe}"
MODE="${1:-full}"; shift || true
JOBS="${JOBS:-4}"

U="$APPDATA/Godot/app_userdata/대동여지도 어드벤처- 삼한팔도 유람기"
BAK="$(mktemp -d)"
cp "$U/settings.json" "$U/save.json" "$BAK/" 2>/dev/null
restore() { cp "$BAK/settings.json" "$BAK/save.json" "$U/" 2>/dev/null; rm -rf "$BAK"; }
trap restore EXIT

py() { "$P" -c "import sys,runpy; sys.path.insert(0,'tools'); sys.argv=sys.argv[1:]; runpy.run_path(sys.argv[0], run_name='__main__')" "$@" 2>&1 | tail -1; }
ALL_TESTS=$(ls tests/*_test.gd tests/crossing_check.gd tests/tutorial_bot.gd tests/grid_reach.gd 2>/dev/null)

run_one() { # 하나 실행 → 통과 0 / 실패 1 (tutorial_bot 은 전투 난수라 한 번 더)
  local t="$1" out rc
  out=$(timeout 300 "$G" --headless --path . -s "$t" 2>&1); rc=$?
  if [ $rc -ne 0 ] || grep -q "SCRIPT ERROR" <<<"$out"; then
    if [ "$t" = tests/tutorial_bot.gd ]; then
      out=$(timeout 300 "$G" --headless --path . -s "$t" 2>&1); rc=$?
      [ $rc -eq 0 ] && ! grep -q "SCRIPT ERROR" <<<"$out" && return 0
    fi
    echo "$t"; return 1
  fi
  return 0
}
export -f run_one; export G

run_tests() { # 인자: 테스트 목록 → "테스트: 통과 N · 실패: ..." 한 줄
  local list="$1" n failed
  n=$(wc -w <<<"$list")
  failed=$(tr ' ' '\n' <<<"$list" | grep . | xargs -P "$JOBS" -I{} bash -c 'run_one {}' 2>/dev/null | tr '\n' ' ')
  echo "테스트: $((n - $(wc -w <<<"$failed"))) / $n 통과 · 실패: ${failed:-없음}"
}

lint() { "$G" --headless --path . -s tests/lint_all.gd 2>&1 | grep "LINT" | tail -1; }
import_all() { "$G" --headless --path . --import >/dev/null 2>&1; }

case "$MODE" in
  full)
    echo "검증: $(py tools/validate_data.py)"
    echo "밸런스: $(py tools/balance_sim.py --trials 80)"
    import_all
    echo "스크립트: $(lint)"
    run_tests "$ALL_TESTS"
    ;;
  leak)
    import_all
    timeout 300 "$G" --headless --path . -s tests/leak_check.gd 2>&1 | grep "LEAK" | tail -16
    ;;
  area)
    case "$1" in
      economy)   echo "밸런스: $(py tools/balance_sim.py --trials 80)"; echo "검증: $(py tools/validate_data.py)"; import_all; run_tests "tests/phase_a_test.gd tests/phase_q_test.gd tests/phase_v_systems_test.gd tests/outpost_test.gd tests/phase_t_test.gd" ;;
      battle)    import_all; run_tests "$(ls tests/phase1_test.gd tests/phase2_test.gd tests/phase_b_test.gd tests/phase_c_test.gd tests/tutorial_bot.gd 2>/dev/null | tr '\n' ' ')" ;;
      companion) import_all; run_tests "tests/outpost_test.gd tests/phase_q_test.gd tests/phase_v_systems_test.gd" ;;
      world)     import_all; run_tests "tests/free_move_test.gd tests/baedari_test.gd tests/crossing_check.gd tests/grid_reach.gd tests/phase_d_test.gd tests/fix_stage1_test.gd" ;;
      ui)        import_all; echo "스크립트: $(lint)"; run_tests "tests/phase_v_visual_test.gd tests/phase5a_test.gd tests/phase5b2_test.gd" ;;
      dialogue)  import_all; run_tests "tests/dialogue_schema_test.gd tests/townsfolk_test.gd" ;;
      *) echo "영역: economy battle companion world ui dialogue"; exit 2 ;;
    esac
    ;;
  quick)
    if [ $# -gt 0 ]; then FILES="$*"; else FILES=$( (git diff --name-only HEAD; git ls-files --others --exclude-standard) 2>/dev/null | sort -u); fi
    FILES=$(grep -v "^project.godot\|^addons/\|_captured_\|\.import$\|\.uid$\|^assets/\|^docs/" <<<"$FILES")
    if grep -q "^data/\|^data_src/\|^tools/.*\.py$\|autoload/\(GameState\|DataDB\|Balance\|Assets\|Settings\)\.gd" <<<"$FILES"; then
      echo "(공용 뿌리·데이터가 바뀜 → 영향이 넓어 full 로 실행)"; exec bash "$0" full
    fi
    echo "검증: $(py tools/validate_data.py)"
    import_all
    echo "스크립트: $(lint)"
    PICK=""
    for f in $(grep "\.gd$" <<<"$FILES"); do
      name=$(basename "$f" .gd)
      case "$f" in tests/*) PICK="$PICK $f"; continue ;; esac
      PICK="$PICK $(grep -l "\b$name\b" $ALL_TESTS 2>/dev/null | tr '\n' ' ')"
    done
    PICK=$(tr ' ' '\n' <<<"$PICK" | grep . | sort -u | tr '\n' ' ')
    if [ -z "$PICK" ]; then echo "테스트: 바뀐 스크립트를 쓰는 테스트 없음(스크립트 읽기 점검만)"; else echo "선택된 테스트: $PICK"; run_tests "$PICK"; fi
    ;;
  *) echo "사용: run_checks.sh [quick|area 이름|full|leak]"; exit 2 ;;
esac
