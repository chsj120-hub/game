# 조선 팔도 RPG — 적 데이터 정리 (AI 입력용)

자동 생성: `python tools/enemy_report.py`. 1861년 조선 배경, 설화·역사 바탕의 턴제 전투 게임이다.

## 1. 부탁하는 일

1. 아래 **부족한 곳(§3)** 을 채울 새 적을 추천한다. 조선·한국 설화, 민담, 실록의 도적·외적, 한반도 동물에서 찾고 근거(출처)를 함께 적는다.
2. 기존 적의 변형(색·옷·무기만 다른 강화종/정예)도 추천할 수 있다. 아직 변형이 없는 적을 우선한다.
3. 답은 **§6 의 JSON 형식 그대로**만 준다. id 는 겹치지 않는 `en_영문_소문자`.
4. 받은 `variants` 와 `base_desc` 는 `data_src/phase_w_enemies.json` 에 바로 넣을 수 있고, `new_enemies` 는 게임 형식으로 옮기는 작업을 한 번 거친다.

## 2. 필드 뜻

| 필드 | 뜻 / 가능한 값 |
|---|---|
| kind | human(사람) · beast(짐승) · yokai(요괴) · ghost(귀신) · dragon(용·이무기) |
| tier | 1~5 (플레이어 신분 등급 ±1 인 적만 출현) |
| enemy_tier | NORMAL · ELITE |
| element | fire · holy · metal · none · water · wood · yin |
| yu_bul_seon_type | 유불선 상성: yu > bul > seon > yu, 없으면 none |
| res | 원소 저항. 음수 = 약점. 예 {"fire": -0.2} |
| hp / atk / def / speed | 아래 등급별 기준 참고 |
| skills | §5 의 id 에서 1~3개 (새 기술이 필요하면 new_skill_idea 에 글로 설명) |
| gimmicks | 싸우지 않고 제압: persuade · bribe · lure · purify · riddle · debate (없어도 됨) |
| terrains | road · mountain · water · trail · village_outskirt |
| allowed_time | ANY · NIGHT_ONLY |
| regions | §3 의 MAP_ id 목록, 전국이면 ["*"] |
| flee_rate | 도망 성공률 0.75~0.95 |

### 등급별 수치 기준 (보스 제외, 중앙값)

| tier | enemy_tier | 수 | hp | atk | def | speed |
|---|---|---|---|---|---|---|
| 1 | NORMAL | 17 | 61 | 14 | 7 | 94 |
| 1 | ELITE | 3 | 74 | 16 | 6 | 100 |
| 2 | NORMAL | 29 | 156 | 24 | 14 | 94 |
| 2 | ELITE | 10 | 196 | 27 | 17 | 98 |
| 3 | NORMAL | 17 | 300 | 39 | 26 | 100 |
| 3 | ELITE | 7 | 392 | 45 | 31 | 105 |
| 4 | NORMAL | 10 | 449 | 52 | 38 | 107 |
| 4 | ELITE | 8 | 597 | 59 | 44 | 112 |
| 5 | ELITE | 9 | 655 | 69 | 53 | 110 |

## 3. 부족한 곳

### 권역별 출현 적 수 (전국 출현 포함, 괄호 = 그 권역에만 사는 고유 원종)

| 권역 | 이름 | 적(고유) | human | beast | yokai | ghost | dragon | 물가 |
|---|---|---|---|---|---|---|---|---|
| MAP_01 | 경기 북부 | 30 (7) | 9 | 6 | 9 | 6 | 0 | 4 |
| MAP_02 | 경기 남부 | 28 (6) | 9 | 4 | 11 | 4 | 0 | 0 |
| MAP_03 | 강원 북부 | 34 (9) | 8 | 11 | 8 | 6 | 1 | 2 |
| MAP_04 | 강원 남부 | 35 (9) | 11 | 10 | 9 | 4 | 1 | 5 |
| MAP_05 | 충청 북부 | 29 (7) | 10 | 5 | 10 | 4 | 0 | 2 |
| MAP_06 | 충청 남부 | 30 (6) | 10 | 4 | 10 | 5 | 1 | 8 |
| MAP_07 | 전라 북부 | 34 (8) | 12 | 5 | 11 | 6 | 0 | 8 |
| MAP_08 | 전라 남부 | 36 (7) | 12 | 5 | 12 | 5 | 2 | 12 |
| MAP_09 | 경상 북부 | 32 (8) | 10 | 4 | 13 | 5 | 0 | 6 |
| MAP_10 | 경상 남부 | 36 (8) | 15 | 4 | 11 | 4 | 2 | 10 |
| MAP_11 | 황해 북부 | 30 (6) | 10 | 5 | 9 | 6 | 0 | 7 |
| MAP_12 | 황해 남부 | 31 (5) | 12 | 5 | 7 | 6 | 1 | 10 |
| MAP_13 | 평안 남부 | 26 (5) | 8 | 8 | 5 | 5 | 0 | 2 |
| MAP_14 | 평안 북부 | 31 (8) | 9 | 11 | 7 | 4 | 0 | 1 |
| MAP_15 | 함경 남부 | 30 (8) | 7 | 13 | 7 | 3 | 0 | 1 |
| MAP_16 | 함경 북부 | 32 (11) | 8 | 13 | 6 | 4 | 1 | 1 |
| MAP_17 | 제주도 | 24 (10) | 7 | 3 | 8 | 3 | 3 | 7 |

### 등급 × 종류 (원종만)

| tier | human | beast | yokai | ghost | dragon |
|---|---|---|---|---|---|
| 1 | 2 | 2 | 3 | 1 | 0 |
| 2 | 7 | 3 | 5 | 4 | 0 |
| 3 | 3 | 2 | 6 | 2 | 0 |
| 4 | 3 | 3 | 1 | 2 | 2 |
| 5 | 1 | 1 | 3 | 0 | 1 |

- 지형별: road 67, mountain 79, water 27, trail 19, village_outskirt 10
- 원소별: water 26, metal 25, none 23, fire 14, yin 13, wood 9
- 밤에만 나오는 적 23종: 늑대 무리, 꼬마 도깨비, 야광귀(夜光鬼), 처녀귀신, 어둑시니, 제주 도채비, 영감(도깨비신), 달걀귀신, 제주 물귀신, 창귀(倀鬼), 도깨비불 장난꾼, 초겨울 성에귀, 흰갈기 설원 늑대, 먹빛 야행 늑대, 흉터투성이 우두머리 늑대, 시퍼런 꼬마 도깨비, 불장난 꼬마 도깨비, 붉은 옷의 원귀, 물에 젖은 수살귀, 한밤 거대 어둑시니, 푸른불 제주 도채비, 노기 붉은 영감(도깨비신), 황혼 달걀귀신
- 특정 절기에만 나오는 적 1종: 야광귀(夜光鬼)
- 표에서 숫자가 0~1인 칸, 고유 원종이 적은 권역, 4~5등급의 짐승·사람, 절기 한정 적이 우선 보강 대상이다.

## 4. 현재 적 전체

| id | 이름 | kind | tier | 등급 | element | 지역 | 지형 | 변형 |
|---|---|---|---|---|---|---|---|---|
| en_bandit | 화적패 졸개 | human | 1 | NORMAL | metal | * | road,mountain | 붉은두건 화적(N), 도끼잡이 화적(N), 애꾸눈 백전 화적(E) |
| en_wolf | 늑대 무리 | beast | 1 | NORMAL | none | * | mountain | 흰갈기 설원 늑대(N), 먹빛 야행 늑대(N), 흉터투성이 우두머리 늑대(E) |
| en_dokkaebi_small | 꼬마 도깨비 | yokai | 1 | NORMAL | wood | * | road,mountain,trail | 시퍼런 꼬마 도깨비(N), 불장난 꼬마 도깨비(N) |
| en_yagwanggwi | 야광귀(夜光鬼) | yokai | 2 | ELITE | wood | 02,05,09 | road,village_outskirt |  |
| en_galjae_bandit | 갈재 화적패 두목 | human | 2 | ELITE | metal | 07 | mountain |  |
| en_pirate | 해적 무리 | human | 2 | NORMAL | water | 04,08,10,12 | water,road | 작살잡이 해적(N), 외눈 해적 두령(E) |
| en_tiger | 산군 호랑이 | beast | 2 | NORMAL | none | 03,04,14,15,16 | mountain | 눈빛 서늘한 백호(E), 먹줄무늬 흑호(N) |
| en_dokkaebi | 도깨비 | yokai | 2 | NORMAL | wood | * | road,mountain | 청면 외뿔 도깨비(N), 적면 불방망이 도깨비(N), 금뿔 도깨비 대장(E) |
| en_ghost | 처녀귀신 | ghost | 2 | NORMAL | yin | * | road,mountain,trail | 붉은 옷의 원귀(E), 물에 젖은 수살귀(N) |
| en_cultist | 단군굴 사교도 | human | 3 | NORMAL | yin | * | road,mountain | 흰 가면 주술사(N), 핏빛 두루마기 사교 제주(E) |
| en_gumiho | 구미호 | yokai | 3 | NORMAL | fire | * | road,mountain | 은빛 꼬리 구미호(E) |
| en_spirit_minion | 원령 권속 | ghost | 3 | NORMAL | yin | * | road,mountain |  |
| en_cheolgwi | 철귀(鐵鬼) | yokai | 3 | NORMAL | metal | * | road,mountain | 붉은 녹슨 철귀(N) |
| en_lava_serpent | 화산 이무기 새끼 | dragon | 4 | NORMAL | fire | 16 | mountain | 불씨 화산 이무기 새끼(E) |
| en_yeokcheon_disciple | 역천 사도 | human | 4 | NORMAL | yin | * | road,mountain | 암흑 역천 사도(E) |
| en_bulgasari | 불가사리 | yokai | 4 | BOSS | metal | * | road,mountain |  |
| en_imugi | 이무기 | dragon | 4 | BOSS | water | * | road,mountain |  |
| en_jirisan_sanshin | 지리산 타락 산신 | ghost | 4 | BOSS | yin | * | road,mountain |  |
| en_arang | 아랑사령 | ghost | 5 | BOSS | yin | * | road,mountain |  |
| en_heukryong | 천지 흑룡 | dragon | 5 | BOSS | fire | * | road,mountain |  |
| en_yeokcheon | 역천지마 | yokai | 5 | BOSS | yin | * | road,mountain |  |
| en_city_pickpocket | 도성 소매치기 | human | 1 | NORMAL | none | 01,02 | road,village_outskirt | 날다람쥐 소매치기(N), 왈패 두목(E) |
| en_reed_waterghost | 갈대밭 수귀 | ghost | 2 | NORMAL | water | 01,06,11 | water,road | 안개 갈대밭 수귀(N) |
| en_salt_smuggler | 소금 밀수꾼 | human | 2 | NORMAL | metal | 05,06,11,12 | road,water | 달빛 소금 밀수꾼(N) |
| en_eoduksini | 어둑시니 | yokai | 3 | NORMAL | yin | 01,02,05,11 | road,mountain | 한밤 거대 어둑시니(E) |
| en_ginseng_poacher | 산삼 도굴패 | human | 2 | NORMAL | wood | 03,04,05 | mountain | 심산 산삼 도굴패(N) |
| en_nakdong_raider | 낙동강 수적 | human | 2 | NORMAL | water | 09,10 | water,road | 여울 낙동강 수적(N) |
| en_tomb_guardian | 고분 석인 | yokai | 3 | ELITE | metal | 09 | mountain,road | 청석 고분 석인(N) |
| en_taebaek_snowspirit | 태백 눈설녀 | ghost | 4 | NORMAL | water | 03,04 | mountain | 설풍 태백 눈설녀(E) |
| en_waegu_scout | 왜구 척후 | human | 2 | NORMAL | metal | 08,10,17 | water,road | 긴 창 왜구(N), 쌍칼 왜구 검객(E) |
| en_waegu_raider | 왜구 쾌선대 | human | 3 | NORMAL | metal | 07,08,10 | water | 주홍 갑주 왜구 쾌선대(E) |
| en_mudflat_crab | 갯벌 대게괴 | beast | 2 | NORMAL | water | 06,07,08,12 | water | 붉은집게 갯벌 대게괴(N) |
| en_oreum_boar | 오름 흑멧돼지 | beast | 3 | NORMAL | none | 17 | mountain,road | 은엄니 오름 멧돼지(E) |
| en_halla_serpent | 한라 뱀신 권속 | dragon | 4 | NORMAL | wood | 17 | mountain | 비취 한라 뱀신 권속(E) |
| en_jurchen_rider | 여진 약탈기병 | human | 4 | NORMAL | metal | 13,14,15,16 | road,mountain | 철갑 여진 약탈기병(E) |
| en_amnok_ice_spirit | 압록강 얼음정령 | ghost | 4 | NORMAL | water | 13,14 | water,mountain | 서리 압록강 얼음정령(E) |
| en_gaema_leopard | 개마고원 설표 | beast | 4 | NORMAL | none | 15,16 | mountain | 설원 그림자 표범(E) |
| en_baekdu_flame_spirit | 백두산 화정령 | yokai | 5 | ELITE | fire | 16 | mountain | 작열 백두산 화정령(E) |
| en_ancient_bulgasari | 고대 철갑 불가사리 | yokai | 5 | ELITE | metal | 14,15 | mountain,road | 청동 고대 불가사리(E) |
| en_sea_imugi | 동해 광풍 이무기 | dragon | 5 | ELITE | water | 03,04,10,17 | water | 심연 동해 이무기(E) |
| en_jeju_dochaebi | 제주 도채비 | yokai | 1 | NORMAL | fire | 17 | road,mountain,trail | 푸른불 제주 도채비(N) |
| en_jeju_yeonggam | 영감(도깨비신) | yokai | 2 | ELITE | fire | 17 | road,mountain | 노기 붉은 영감(도깨비신)(E) |
| en_hwangdangseon | 황당선 선원 | human | 2 | NORMAL | water | 06,12,13,17 | water,road | 폭풍 황당선 선원(N) |
| en_majeok | 북방 마적 | human | 3 | NORMAL | metal | 14,15,16 | road,mountain | 흑기 북방 마적(N) |
| en_boar_herd | 멧돼지 떼 | beast | 2 | NORMAL | none | * | mountain | 붉은갈기 멧돼지(N), 강철어금니 대멧돼지(E) |
| en_bear | 반달곰 | beast | 3 | NORMAL | none | 03,04,14,15,16 | mountain | 우람한 불곰(N), 백발 성성 늙은 곰(E) |
| en_samhan_imperial_dragon | 삼한 천년 수호신룡 (창세의 황룡) | dragon | 5 | BOSS | holy |  |  |  |
| en_dalgyal_gwisin | 달걀귀신 | ghost | 1 | NORMAL | yin | 01,02,05,07 | road,trail,village_outskirt | 황혼 달걀귀신(N) |
| en_jeju_mulgwisin | 제주 물귀신 | ghost | 2 | NORMAL | water | 17 | water,road |  |
| en_mountain_wildcat | 산고양이 떼 | beast | 1 | NORMAL | none | 01,03,05,07,09 | mountain,trail |  |
| en_bakdal_stag | 백두 사슴 맹수 | beast | 4 | NORMAL | none | 14,15,16 | mountain,trail |  |
| en_hwanghae_sea_wolf | 황해 바다늑대 무리 | beast | 4 | NORMAL | water | 11,12 | water,road,trail |  |
| en_baekdu_white_bear | 천지 설원 곰 | beast | 5 | ELITE | none | 15,16 | mountain |  |
| en_border_warlord | 국경 반란 무장 | human | 4 | NORMAL | metal | 13,14,16 | road,mountain |  |
| en_corrupt_magistrate_guard | 탐관 호위 무사 | human | 5 | ELITE | metal | 02,07,08,10 | road,village_outskirt |  |
| en_changgui | 창귀(倀鬼) | ghost | 3 | NORMAL | yin | 03,04,09,10 | mountain,trail |  |
| en_dalpaeng_yokai | 거대 달팽이 요괴 | yokai | 2 | NORMAL | water | 06,07,08,17 | water,trail,mountain |  |
| en_hyeonmu_tortoise_spirit | 현무 영구(靈龜) | yokai | 4 | ELITE | water | 01,04,09,11 | water,mountain |  |
| en_yeokcheon_flame_demon | 업화 역천마 | yokai | 5 | ELITE | fire | 02,09,16,17 | mountain,road |  |
| en_boss_ganghwa_haerin | 강화 해린 대장 | human | 3 | BOSS | water | 01,11,12 | water,road |  |
| en_boss_baekdu_cheongryong | 백두 청풍룡 | dragon | 4 | BOSS | wood | 03,15,16 | mountain |  |
| en_boss_jeju_seolmundae | 탐라 설문대 거신 | yokai | 5 | BOSS | water | 17 | mountain,water |  |
| en_geumgang_sanryeong | 금강 암령(岩靈) | yokai | 3 | NORMAL | metal | 03,04 | mountain,trail |  |
| en_chungcheong_dokkaebi_fire | 도깨비불 장난꾼 | yokai | 1 | NORMAL | fire | 05,06 | road,trail,village_outskirt |  |
| en_honam_mud_spirit | 진흙 수렁 요괴 | yokai | 2 | NORMAL | water | 07,08 | water,trail,village_outskirt |  |
| en_gyeongsang_goma_spirit | 고마(곰) 산령 권속 | yokai | 3 | NORMAL | wood | 09,10 | mountain,trail |  |
| en_seol_season_gwi | 초겨울 성에귀 | ghost | 2 | NORMAL | water | 01,03,11,13 | road,village_outskirt,mountain |  |

## 5. 쓸 수 있는 id

### 적 기술

| id | 이름 | 원소 | 설명 |
|---|---|---|---|
| sk_en_arang_wail | 원한의 곡성 | yin | 적 전체에게 위력 0.80 타격, 50% 저주(2턴). (3AP · 대기 1턴) |
| sk_en_bandit_rush | 떼몰이 | weapon | 적 1명에게 위력 1.15 타격. (2AP) |
| sk_en_bite | 물어뜯기 | weapon | 적 1명에게 위력 1.25 타격, 25% 출혈(2턴). (2AP) |
| sk_en_bleed_slash | 난도질 | weapon | 적 1명에게 위력 1.00 타격, 60% 출혈(3턴). (2AP) |
| sk_en_boar_charge | 저돌 맹진 | none | 육중한 엄니를 앞세워 돌진해 큰 피해와 함께 기절을 유발합니다. |
| sk_en_bulgasari_devour | 쇠 삼키기 | weapon | 3턴 방어 +30%. (2AP · 대기 4턴) |
| sk_en_bulgasari_stomp | 철기 짓밟기 | metal | 적 전체에게 위력 0.75 타격. (3AP · 대기 1턴) |
| sk_en_burn_breath | 화염 숨결 | fire | 적 전체에게 위력 0.70 타격, 50% 화상(2턴). (3AP) |
| sk_en_cavalry_raid | 기마 돌격 | metal | 준마를 몰아 아군 진영을 휩쓸며 35% 확률로 출혈을 남깁니다. |
| sk_en_club_smash | 방망이 강타 | wood | 도깨비 방망이로 내리쳐 행동 게이지를 250 밀어내고 확률적으로 기절시킵니다. |
| sk_en_cult_curse | 사교 저주 | yin | 적 1명에게 위력 0.80 타격, 70% 저주(3턴). (2AP) |
| sk_en_flame_surge | 화산 열파 | fire | 용암의 뜨거운 열기를 뿜어 아군 전체에게 화상 위험을 안깁니다. |
| sk_en_fox_charm | 여우 홀림 | none | 80% 홀림(2턴). (3AP · 대기 3턴) |
| sk_en_frost_wave | 혹한 파동 | water | 살을 에는 냉기를 흩뿌려 전체 피해와 함께 동상을 유발합니다. |
| sk_en_heukryong_eruption | 천지 분화 | fire | 적 전체에게 위력 0.72 타격, 35% 화상(2턴). (3AP · 대기 1턴) |
| sk_en_imugi_tidal | 해일 | water | 적 전체에게 위력 0.75 타격, 30% 동상(2턴). (3AP · 대기 1턴) |
| sk_en_iron_shell | 철갑 응집 | metal | 무쇠 파편을 몸에 두르며 3턴간 방어력을 35% 끌어올립니다. |
| sk_en_pickpocket | 소매치기 기습 | none | 허점을 찔러 잽싸게 치고 빠지며 대상의 행동 게이지를 200 늦춥니다. |
| sk_en_pirate_net | 투망 투척 | water | 질긴 그물을 던져 이동·전투 속도를 25% 늦추고 행동 게이지를 200 밀어냅니다. |
| sk_en_poison_fang | 독니 물기 | wood | 독이 묻은 송곳니로 물어 3턴간 지속되는 중독을 입힙니다. |
| sk_en_sanshin_wrath | 산군 노호 | yin | 적 전체에게 위력 0.75 타격, 40% 공포(2턴). (3AP · 대기 1턴) |
| sk_en_shadow_gaze | 어둑시니 응시 | yin | 거대해지는 어둠의 시선으로 대상을 짓눌러 2턴간 저주를 겁니다. |
| sk_en_steal_shoes | 신발 훔치기 | none | 적 1명에게 위력 0.60 타격, 100% 신발 도둑맞음(3턴), 행동 게이지 -500. (2AP · 대기 3턴) |
| sk_en_stone_slam | 석인 강타 | earth | 무거운 화강암 주먹으로 갑옷을 20% 뚫는 묵직한 타격을 가합니다. |
| sk_en_tiger_roar | 산군 포효 | none | 산군 호랑이의 우렁찬 포효로 아군 전체의 공격력을 낮추고 공포를 겁니다. |
| sk_en_wail | 곡성 | yin | 적 전체에게 위력 0.60 타격, 30% 공포(2턴). (3AP) |
| sk_en_yeokcheon_chaos | 역천 혼돈 | yin | 적 전체에게 위력 0.85 타격, 2턴 적 방어 -15%. (3AP · 대기 1턴) |

### 전리품 (drops)

`bk_mar_armor` 경번갑 단조서, `bk_mar_boots` 목화 비각 단조서, `bk_mar_bow` 각궁·화전 단조서, `bk_mar_charm` 벽사 패물 단조서, `bk_mar_flail` 편곤 단조서, `bk_mar_hwando` 환도 단조서, `bk_mar_shield` 등패 단조서, `bk_mar_spear` 당파창 단조서, `food_anchovy` 말린 멸치, `food_bean` 메주콩, `food_bear` 반달곰 고기, `food_boar` 멧돼지 고기, `food_fresh_fish` 민물고기, `food_hare` 산토끼 고기, `food_rice` 백미 한 섬, `food_songgi` 송기(소나무 속껍질), `food_squid` 동해 오징어, `food_venison` 사슴고기, `food_wild_greens` 산나물, `herb_bakha` , `herb_cheonma` , `herb_dongchunghacho` , `herb_hwangnyeon` , `herb_insam` , `herb_jinpi` , `herb_nokyong` , `herb_seokcheong` , `herb_ssuk` , `herb_ungdam` , `herb_yongnoehyang` , `item_caltrops` 쇠마름쇠, `item_exorcism_talisman` 벽사 주사부, `item_fire_arrows` 화전 다발, `item_salt_pouch` 소금·팥 주머니, `item_smoke_bomb` 연막통, `mat_bamboo` 대나무, `mat_basalt` 제주 현무암, `mat_bear_hide` 반달곰 가죽, `mat_black_iron` 오철, `mat_bluestone` 청석, `mat_boar_hide` 멧돼지 가죽, `mat_bronze` 청동, `mat_cinnabar` 경면주사, `mat_copper` 구리, `mat_cowhide` 소가죽, `mat_dokkaebi_shard` 도깨비 쇳조각, `mat_dragon_scale` 천년 용비늘, `mat_ghost_silk` 원혼의 비단, `mat_gold` 황금, `mat_granite` 화강석, `mat_gumiho_fur` 구미호 여우털, `mat_gunpowder` 흑색화약, `mat_hemp` 삼베, `mat_imugi_scale` 이무기 비늘, `mat_iron` 무쇠, `mat_jade` 백옥, `mat_jayeom` 자염(구운 소금), `mat_mercury` 수은, `mat_meteor_iron` 운철(별쇠), `mat_rabbit_hide` 토끼가죽, `mat_rock_salt` 암염, `mat_saltpeter` 염초, `mat_sarira_crystal` 사리 수정, `mat_silk_cloth` 비단 옷감, `mat_silver` 은괴, `mat_songyeon` 송연(松煙), `mat_steel` 단련 강철, `mat_sulfur` 유황, `mat_tiger_hide` 호피, `mat_wolf_hide` 늑대가죽, `mat_yokai_charcoal` 요기 숯, `sp_jeju_malchong` 제주 말총

## 6. 답 형식

```json
{
 "new_enemies": [
  {
   "id": "en_example",
   "name": "수식어가 붙은 이름",
   "desc": "한두 문장 설명(생김새·성격을 꾸미는 말과 함께)",
   "look": "English visual description for sprite generation (body shape, colors, weapon; say 'on four legs' for animals)",
   "source": "설화·문헌 근거",
   "kind": "beast",
   "tier": 2,
   "enemy_tier": "NORMAL",
   "element": "none",
   "yu_bul_seon_type": "none",
   "hp": 160,
   "atk": 25,
   "def": 14,
   "speed": 90,
   "res": {},
   "skills": [
    "sk_en_bite"
   ],
   "gimmicks": [],
   "drops": [
    {
     "id": "bk_mar_armor",
     "rate": 0.3
    }
   ],
   "regions": [
    "MAP_03"
   ],
   "terrains": [
    "mountain"
   ],
   "allowed_time": "ANY",
   "new_skill_idea": ""
  }
 ],
 "variants": [
  {
   "id": "en_tiger_example",
   "base": "en_tiger",
   "name": "수식어가 붙은 이름",
   "grade": "sim 또는 elite",
   "regions": [
    "MAP_14"
   ],
   "look": "what changes: fur/clothes color, weapon",
   "desc": "한두 문장 설명",
   "extra_skill": "elite 만, §5 의 id"
  }
 ]
}
```
