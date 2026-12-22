#!/usr/bin/env bash
# 제주 버티컬 슬라이스 에셋 일괄 생성 (ComfyUI 로컬). 이미 있는 파일은 건너뜀.
# 사용: bash tools/jeju_slice.sh   (프로젝트 루트에서)
set -u
cd "$(dirname "$0")/.."
PY="${PY:-/c/AI/ComfyUI_windows_portable/python_embeded/python.exe}"
B="$PY tools/art/comfy_batch.py"

IDS="MAP_17_far MAP_17_mid MAP_17_near MAP_17 en_jeju_dochaebi en_jeju_yeonggam sc_jeju_mandeok hero_cls_merchant \
fr_gukbap fr_kongnamul food_rice food_rice_mal food_kongnamul mt_jeju_pony mt_jeju_heonma \
sp_jeju_malchong sp_jeju_jeonbok sp_jeju_miyeok sp_jeju_gamgyul sp_jeju_gamgyul_g1"
HER=$(cat "tools/jeju_ids.txt" 2>/dev/null)

SEED_PORTRAIT=11351892   # 김만덕 시험에서 채택
SEED_LAND=1021468838     # 대화 배경 시험에서 채택 (풍경류 공통)
SEED_ICON=1861

$B portraits_hero portraits_enemy portraits_npc --ids sc_jeju_mandeok hero_cls_merchant en_jeju_dochaebi en_jeju_yeonggam --seed $SEED_PORTRAIT
$B portraits_npc --seed $SEED_PORTRAIT
$B scenes --seed $SEED_LAND
$B parallax battle_bg --ids MAP_17_far MAP_17_mid MAP_17_near MAP_17 --seed $SEED_LAND
$B markers --seed $SEED_ICON
$B icons minigames_heritage --ids $IDS $HER --seed $SEED_ICON
echo "=== 제주 슬라이스 완료 ==="
