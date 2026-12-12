#!/usr/bin/env bash
# 작업이 다 끝난 뒤 한 번만: 데이터 검증 · 밸런스 · Godot 테스트 26개. 결과는 몇 줄만 출력.
cd "$(dirname "$0")/.." || exit 1
export PYTHONUTF8=1
P="${PYTHON:-/c/AI/ComfyUI_windows_portable/python_embeded/python.exe}"
G="${GODOT:-/c/Users/USER/AppData/Local/Programs/Godot/Godot_v4.7.2-stable_win64_console.exe}"
py() { "$P" -c "import sys,runpy; sys.path.insert(0,'tools'); sys.argv=sys.argv[1:]; runpy.run_path(sys.argv[0], run_name='__main__')" "$@" 2>&1 | tail -1; }
echo "검증: $(py tools/validate_data.py)"
echo "밸런스: $(py tools/balance_sim.py --trials 80)"
"$G" --headless --path . --import >/dev/null 2>&1
run() { local out rc; out=$(timeout 300 "$G" --headless --path . -s "$1" 2>&1); rc=$?; [ $rc -eq 0 ] && ! grep -q "SCRIPT ERROR" <<<"$out"; }
pass=0; fail=""
for t in tests/*_test.gd tests/crossing_check.gd tests/tutorial_bot.gd tests/grid_reach.gd; do
  if run "$t"; then pass=$((pass+1))
  elif [ "$t" = tests/tutorial_bot.gd ] && run "$t"; then pass=$((pass+1))  # 전투 난수로 간헐 실패 → 한 번 더
  else fail="$fail $t"; fi
done
echo "테스트: 통과 $pass · 실패:${fail:- 없음}"
