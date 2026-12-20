@echo off
chcp 65001 >nul
setlocal
echo ============================================
echo  새 퀘스트 바로 시험  (시작 화면 없이 그 퀘스트를 수락한 채 시작)
echo ============================================
echo  1  q_new_hyangyak_clinic        산골 의원과 약초 (박문수)
echo  2  q_new_taste_of_relief        구휼죽과 놋쇠 솥 (김만덕)
echo  3  q_new_water_and_scale        압록강 저울 (김만덕)
echo  4  q_new_royal_blueprint        배다리 도면 (박문수)
echo  5  q_new_spring_of_loyalty      봉수와 충절 (전우치)
echo  6  q_new_mirror_of_justice      정의의 거울 (박문수)
echo  7  q_new_ferryman_of_yeouinaru  여의나루 뱃사공 (김만덕)
echo  8  q_new_sound_of_jade          옥피리 소리 (박문수)
echo  9  q_new_loom_of_dawn           새벽 베틀 (김만덕)
echo 10  q_new_lantern_of_janggok     장곡 등불 (전우치)
echo 11  q_new_echo_of_the_bell       종소리 메아리 (박문수)
echo 12  q_new_letter_from_seohae     서해 봉서 (김만덕)
echo.
set /p N=번호를 입력하세요 (1-12): 
set Q=
if "%N%"=="1" set Q=q_new_hyangyak_clinic
if "%N%"=="2" set Q=q_new_taste_of_relief
if "%N%"=="3" set Q=q_new_water_and_scale
if "%N%"=="4" set Q=q_new_royal_blueprint
if "%N%"=="5" set Q=q_new_spring_of_loyalty
if "%N%"=="6" set Q=q_new_mirror_of_justice
if "%N%"=="7" set Q=q_new_ferryman_of_yeouinaru
if "%N%"=="8" set Q=q_new_sound_of_jade
if "%N%"=="9" set Q=q_new_loom_of_dawn
if "%N%"=="10" set Q=q_new_lantern_of_janggok
if "%N%"=="11" set Q=q_new_echo_of_the_bell
if "%N%"=="12" set Q=q_new_letter_from_seohae
if "%Q%"=="" (
  echo 잘못된 번호입니다.
  pause
  exit /b
)
start "" "C:\Users\USER\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64.exe" --path "%~dp0." -- --dev-quest=%Q%