@echo off
chcp 65001 >nul
echo 데이터 검증 + 밸런스 + 스크립트 읽기 + 테스트 전체를 돌립니다 (약 1분)...
"C:\Program Files\Git\bin\bash.exe" -lc "cd /c/Users/USER/Desktop/koreanmap/game && bash tools/run_checks.sh full 2>&1 | tail -12"
pause