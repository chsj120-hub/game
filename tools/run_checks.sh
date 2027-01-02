#!/usr/bin/env bash
# 점검 스크립트 — 결과는 몇 줄만 출력. 테스트마다 빈 임시 저장 폴더를 따로 쓴다(실제 세이브·설정은 읽지도 쓰지도 않고, 동시에 도는 테스트끼리도 섞이지 않는다).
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

export TMP_ROOT="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP_ROOT"' EXIT
run_godot() { # Godot 를 새 임시 저장 폴더로 실행
  local d; d=$(mktemp -d -p "$TMP_ROOT") || return 1
  APPDATA="$(cygpath -w "$d")" timeout "${LIMIT:-300}" "$G" --headless --path . "$@" 2>&1
}

py() { "$P" -c "import sys,runpy; sys.path.insert(0,'tools'); sys.argv=sys.argv[1:]; runpy.run_path(sys.argv[0], run_name='__main__')" "$@" 2>&1 | tail -1; }
ALL_TESTS=$(ls tests/*_test.gd tests/crossing_check.gd tests/tutorial_bot.gd tests/grid_reach.gd 2>/dev/null)

run_one() { # 하나 실행 → 통과 0 / 실패 1 (tutorial_bot 은 전투 난수라 한 번 더). 종료 코드가 0 이어도 ✗ 가 찍혔으면 실패로 본다
  local t="$1" out rc k
  for k in 1 2; do
    out=$(run_godot -s "$t"); rc=$?
    [ $rc -eq 0 ] && ! grep -qE "SCRIPT ERROR|✗" <<<"$out" && return 0
    [ "$t" = tests/tutorial_bot.gd ] || break
  done
  { echo "── $t (종료 코드 $rc)"; grep -E "SCRIPT ERROR|✗|FAIL" <<<"$out" | head -5; } >>"$TMP_ROOT/why.txt"
  echo "$t"; return 1
}
export -f run_one run_godot; export G

run_tests() { # 인자: 테스트 목록 → "테스트: 통과 N · 실패: ..." 한 줄
  local list="$1" n failed
  n=$(wc -w <<<"$list")
  failed=$(tr ' ' '\n' <<<"$list" | grep . | xargs -P "$JOBS" -I{} bash -c 'run_one {}' 2>/dev/null | tr '\n' ' ')
  echo "테스트: $((n - $(wc -w <<<"$failed"))) / $n 통과 · 실패: ${failed:-없음}"
  [ -z "${failed// /}" ] && return 0
  cat "$TMP_ROOT/why.txt" 2>/dev/null
  return 1
}

lint() { run_godot -s tests/lint_all.gd | grep "LINT" | tail -1; }
import_all() { LIMIT=900 run_godot --import >/dev/null; }
have() { # 이름들 → 실제로 있는 테스트 파일 목록
  local n; for n in "$@"; do [ -f "tests/$n.gd" ] && echo -n "tests/$n.gd "; done
}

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
    run_godot -s tests/leak_check.gd | grep "LEAK" | tail -16
    ;;
  area)
    case "$1" in
      economy)   echo "밸런스: $(py tools/balance_sim.py --trials 80)"; echo "검증: $(py tools/validate_data.py)"; import_all; run_tests "$(have phase_a_test phase_q_test phase_v_systems_test outpost_test phase_t_test shop_cart_test repeat_jobs_test early_ease_test review_batch1_test)" ;;
      battle)    import_all; run_tests "$(have phase1_test phase2_test phase_b_test phase_c_test guard_test joint_skill_test special_action_test encounter_test balance_fix_test review_batch1_test tutorial_bot)" ;;
      companion) import_all; run_tests "$(have outpost_test phase_q_test phase_v_systems_test homestead_life_test people_test joint_skill_test)" ;;
      world)     import_all; run_tests "$(have free_move_test baedari_test crossing_check grid_reach phase_d_test fix_stage1_test sea_test mountain_test pass_route_test map_record_test island_story_test road_strip_test)" ;;
      ui)        import_all; echo "스크립트: $(lint)"; run_tests "$(have phase_v_visual_test phase5a_test phase5b2_test shop_cart_test read_access_test story_flow_test demo_test quick_start_test credits_test review_batch1_test)" ;;
      dialogue)  import_all; run_tests "$(have dialogue_schema_test townsfolk_test choice_scene_test npc_portrait_test saga_quests_test explore_quest_test story_flow_test main_choice_test)" ;;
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
