# Antigravity 요청서 — 경기 북부(MAP_01) 유산 탐험 퀘스트 연작 1/1

먼저 읽을 것: `docs/퀘스트_제작_지침.md`(규격·등급·선택지·실패·유산 연결 규칙, **반드시 지킬 것**), `docs/대사_작성_지침.md`(어조),
레퍼런스(이미 완성된 시범 3편): `docs/퀘스트_초안/MAP_08_시범.json` — **줄 스키마(line_id·role_type·emotion·reaction·illust·scene_desc·hero_variants), 전투·제출·미니게임 대사 구조, 직업·지식·동료 혼합 선택지(`any`/`kin`), `fail_safe.low_reward` 를 그대로 따를 것.**
셸 명령은 쓰지 말고 파일 읽기·검색 도구만 사용한다. 파일을 만들지 말고 **최종 답변 전체를 순수 JSON 하나**(코드블록·설명 없이)로만 출력한다.


## 이번에 만들 것: **딱 한 편** (1/3)
| 편 | 유산 | 노드 | 등급 | 분류 | 보상 | 설명 |
|---|---|---|---|---|---|---|
| 1 | `her_146` 장단 장승·서낭당 | `ND_01_TOWN_JANGDAN` | 1등급 | architecture | 보상 `rec_her_146` | 임진강 북안 장단군 치소 들머리에 놓인 마을 수호신 장승·서낭당. 고랑포 나루와 조운선 물길이 모여들고 장단콩으로 이름난 경기 북부 곡창 고을이다. |

- 이벤트 id 는 `ev_her_<유산id>` (표의 유산 id 그대로). 등급(`tier`)은 표의 유산 등급과 같게.
- **등급 규칙:** 1등급=연계 시작점·도입(선택 없이 보상, 마지막 단계 `effects.flag` 로 다음 편을 여는 플래그). 2등급=전투 또는 미니게임 필수. 3등급=전투+미니게임+물품 제출 중 여러 개, 4~5등급=전부 + 분기가 이후에 영향.
- 편들은 `trigger.req_flag`(앞 편 선택 flag)로 이어지게 하고, flag 이름은 `fl_01a_<의미>` 로 쓴다. 첫 편만 `trigger: {"region":"MAP_01","rank_min":1}`.
- 2등급 이상은 **직업 전용(상인·어사·도사) 혼합 선택지**를 하나 이상(가능하면 직업 3종) 넣고, 조건 없는 기본 선택지를 항상 둔다. 대립·억지 실패 장면은 쓰지 않는다. 2·3편급 이벤트에는 `fail_safe: {"mode":"time_decay","low_reward":true,"text":"…"}`.
- 단계 `node` 는 아래 경유지와 표의 노드만 쓴다(권역 밖 금지). 같은 권역 안에서 동선이 3노드 이상이 되게 하되, 규칙에 안 맞으면 `route_free: true` 를 둔다.
- 유산 설명과 어긋나는 사실·확신 없는 연도는 쓰지 않고 `notes` 에 `[확인필요]`. 전설은 "전해 온다" 식으로.
- 보상 금액은 쓰지 않는다. `reward: {"item":"<표의 보상 id>","knowledge_xp":{…소량}}`.


## 앞선 편(이어받되, 구조·말투·사건을 되풀이하지 말 것)
(없음 — 이번이 연작의 첫 편)

## 이야기 품질 기준 (가장 중요)
- 먼저 이 유산·이 고을에서만 일어날 수 있는 사건을 정한다: 유산 설명의 실제 소재(재료·인물·생업·지형·전설)를 갈등의 핵심에 둔다. 유산 이름만 바꿔 끼워도 통하는 줄거리는 실패다.
- 이름과 사정이 있는 인물 1~2명(직업·원하는 것·말버릇이 분명하게). "마을 어른이 도움을 청한다"식의 틀 금지.
- "귀한 인연이구려", "큰 도움이 되었소", "뜻깊은", "선조의 지혜" 같은 상투구와 교훈조 마무리를 쓰지 않는다. 설명하지 말고 행동·구체적 사물·짧은 대화로 보여 준다. 유머나 긴장 중 하나는 반드시.
- 주인공 3인 말투 변형(hero_variants)은 어휘만 바꾸지 말고 반응의 초점이 다르게.
- 물품 제출·전투는 이야기 속에서 이유가 있어야 한다.

## 쓸 수 있는 id
### 경유지(권역 노드)
ND_01_CITY_GAESEONGBU=개성부(city)
ND_01_CITY_GANGHWAYUSUBU=강화유수부(city)
ND_01_TOWN_PAJUMOK=파주목(town)
ND_01_TOWN_JANGDAN=장단(town)
ND_01_TOWN_YEONCHEON=연천(town)
ND_01_TOWN_GYODONG=교동(town)
ND_01_STATION_CHEONGGYOYEOK=청교역(station)
ND_01_STATION_MAJEONYEOK=마전역(station)
ND_01_STATION_IMJINCHAM=임진참(station)
ND_01_TEMPLE_JEONDEUNGSA=전등사(temple)
ND_01_TEMPLE_BOGWANGSA=보광사(temple)
ND_01_TOWN_MUNSANPOGU=문산포구(town)
ND_01_FORT_DEOKJINJIN=덕진진(fort)
ND_01_TOWN_INCHEONDOHOBUGWANA=인천도호부 관아(town)
ND_01_TOWN_YEONCHEONHYEONSUNGUIJEON=연천현 숭의전(town)
ND_01_TOWN_BYEOKRANDO=벽란도(town)
ND_01_FORT_GOYANGHAENGJUSANSEONG=고양 행주산성 권율 장군 전승지(fort)

### 미니게임
mg_hangul_jamo=훈민정음 자모 조합
mg_hanji_sliding=한지 수묵 슬라이딩 퍼즐
mg_history_timeline=역사 연표 배치
mg_pottery_shard=도자기 파편 맞추기
mg_pyeonjeon=편전 사복개궁
mg_jeonggan=정간보 리듬 박자
mg_tightrope=줄타기 균형잡기
mg_bell=범종 타종
mg_janggyeong_vent=장경판전 통풍창 개폐(습도 60%)
mg_abacus=조선 산학 주판 계산
mg_herbal_fire=약방 탕약 불조절
mg_amhaeng_trial=암행어사 출두 심판
mg_idiom=사자성어 4자 조합
mg_three_teachings=유불선 삼도 문답
mg_dokkaebi_riddle=도깨비 수수께끼
mg_talisman_stroke=부적 획순 일필휘지
mg_chilseong=도깨비불 칠성진 잇기
mg_takbon=대동여지도 목판 탁본 인출
mg_forge=대장간 망치 단조
mg_salvage=수중 인양
mg_jesa_table=제향 진설도 배치

### 적(적당한 등급·시대·지역으로, 1회 전투가 과하지 않게)
en_bandit=화적패 졸개(T1,NORMAL)
en_wolf=늑대 무리(T1,NORMAL)
en_dokkaebi_small=꼬마 도깨비(T1,NORMAL)
en_yagwanggwi=야광귀(夜光鬼)(T2,ELITE)
en_galjae_bandit=갈재 화적패 두목(T2,ELITE)
en_pirate=해적 무리(T2,NORMAL)
en_tiger=산군 호랑이(T2,NORMAL)
en_dokkaebi=도깨비(T2,NORMAL)
en_ghost=처녀귀신(T2,NORMAL)
en_cultist=단군굴 사교도(T3,NORMAL)
en_gumiho=구미호(T3,NORMAL)
en_spirit_minion=원령 권속(T3,NORMAL)
en_cheolgwi=철귀(鐵鬼)(T3,NORMAL)
en_lava_serpent=화산 이무기 새끼(T4,NORMAL)
en_yeokcheon_disciple=역천 사도(T4,NORMAL)
en_bulgasari=불가사리(T4,NORMAL)
en_imugi=이무기(T4,NORMAL)
en_jirisan_sanshin=지리산 타락 산신(T4,NORMAL)
en_arang=아랑사령(T5,NORMAL)
en_heukryong=천지 흑룡(T5,NORMAL)
en_yeokcheon=역천지마(T5,NORMAL)
en_city_pickpocket=도성 소매치기(T1,NORMAL)
en_reed_waterghost=갈대밭 수귀(T2,NORMAL)
en_salt_smuggler=소금 밀수꾼(T2,NORMAL)
en_eoduksini=어둑시니(T3,NORMAL)
en_ginseng_poacher=산삼 도굴패(T2,NORMAL)
en_nakdong_raider=낙동강 수적(T2,NORMAL)
en_tomb_guardian=고분 석인(T3,ELITE)
en_taebaek_snowspirit=태백 눈설녀(T4,NORMAL)
en_waegu_scout=왜구 척후(T2,NORMAL)
en_waegu_raider=왜구 쾌선대(T3,NORMAL)
en_mudflat_crab=갯벌 대게괴(T2,NORMAL)
en_oreum_boar=오름 흑멧돼지(T3,NORMAL)
en_halla_serpent=한라 뱀신 권속(T4,NORMAL)
en_jurchen_rider=여진 약탈기병(T4,NORMAL)
en_amnok_ice_spirit=압록강 얼음정령(T4,NORMAL)
en_gaema_leopard=개마고원 설표(T4,NORMAL)
en_baekdu_flame_spirit=백두산 화정령(T5,ELITE)
en_ancient_bulgasari=고대 철갑 불가사리(T5,ELITE)
en_sea_imugi=동해 광풍 이무기(T5,ELITE)
en_jeju_dochaebi=제주 도채비(T1,NORMAL)
en_jeju_yeonggam=영감(도깨비신)(T2,ELITE)
en_hwangdangseon=황당선 선원(T2,NORMAL)
en_majeok=북방 마적(T3,NORMAL)
en_boar_herd=멧돼지 떼(T2,NORMAL)
en_bear=반달곰(T3,NORMAL)
en_samhan_imperial_dragon=삼한 천년 수호신룡 (창세의 황룡)(T5,NORMAL)
en_dalgyal_gwisin=달걀귀신(T1,NORMAL)
en_jeju_mulgwisin=제주 물귀신(T2,NORMAL)
en_mountain_wildcat=산고양이 떼(T1,NORMAL)
en_bakdal_stag=백두 사슴 맹수(T4,NORMAL)
en_hwanghae_sea_wolf=황해 바다늑대 무리(T4,NORMAL)
en_baekdu_white_bear=천지 설원 곰(T5,ELITE)
en_border_warlord=국경 반란 무장(T4,NORMAL)
en_corrupt_magistrate_guard=탐관 호위 무사(T5,ELITE)
en_changgui=창귀(倀鬼)(T3,NORMAL)
en_dalpaeng_yokai=거대 달팽이 요괴(T2,NORMAL)
en_hyeonmu_tortoise_spirit=현무 영구(靈龜)(T4,ELITE)
en_yeokcheon_flame_demon=업화 역천마(T5,ELITE)
en_boss_ganghwa_haerin=강화 해린 대장(T3,NORMAL)
en_boss_baekdu_cheongryong=백두 청풍룡(T4,NORMAL)
en_boss_jeju_seolmundae=탐라 설문대 거신(T5,NORMAL)
en_geumgang_sanryeong=금강 암령(岩靈)(T3,NORMAL)
en_chungcheong_dokkaebi_fire=도깨비불 장난꾼(T1,NORMAL)
en_honam_mud_spirit=진흙 수렁 요괴(T2,NORMAL)
en_gyeongsang_goma_spirit=고마(곰) 산령 권속(T3,NORMAL)
en_seol_season_gwi=초겨울 성에귀(T2,NORMAL)
en_bandit_red=붉은두건 화적(T1,NORMAL)
en_bandit_axe=도끼잡이 화적(T1,NORMAL)
en_bandit_veteran=애꾸눈 백전 화적(T1,ELITE)
en_wolf_white=흰갈기 설원 늑대(T1,NORMAL)
en_wolf_black=먹빛 야행 늑대(T1,NORMAL)
en_wolf_alpha=흉터투성이 우두머리 늑대(T1,ELITE)
en_dokkaebi_small_blue=시퍼런 꼬마 도깨비(T1,NORMAL)
en_dokkaebi_small_fire=불장난 꼬마 도깨비(T1,NORMAL)
en_dokkaebi_blue=청면 외뿔 도깨비(T2,NORMAL)
en_dokkaebi_red=적면 불방망이 도깨비(T2,NORMAL)
en_dokkaebi_general=금뿔 도깨비 대장(T2,ELITE)
en_ghost_red=붉은 옷의 원귀(T2,ELITE)
en_ghost_water=물에 젖은 수살귀(T2,NORMAL)
en_pirate_harpoon=작살잡이 해적(T2,NORMAL)
en_pirate_captain=외눈 해적 두령(T2,ELITE)
en_city_pickpocket_swift=날다람쥐 소매치기(T1,NORMAL)
en_city_pickpocket_boss=왈패 두목(T1,ELITE)
en_boar_red=붉은갈기 멧돼지(T2,NORMAL)
en_boar_iron=강철어금니 대멧돼지(T2,ELITE)
en_tiger_white=눈빛 서늘한 백호(T2,ELITE)
en_tiger_black=먹줄무늬 흑호(T2,NORMAL)
en_bear_brown=우람한 불곰(T3,NORMAL)
en_bear_elder=백발 성성 늙은 곰(T3,ELITE)
en_cultist_white=흰 가면 주술사(T3,NORMAL)
en_cultist_high=핏빛 두루마기 사교 제주(T3,ELITE)
en_waegu_spearman=긴 창 왜구(T2,NORMAL)
en_waegu_swordmaster=쌍칼 왜구 검객(T2,ELITE)
en_gumiho_silver=은빛 꼬리 구미호(T3,ELITE)
en_cheolgwi_crimson=붉은 녹슨 철귀(T3,NORMAL)
en_eoduksini_midnight=한밤 거대 어둑시니(T3,ELITE)
en_tomb_guardian_jade=청석 고분 석인(T3,NORMAL)
en_taebaek_snowspirit_blizzard=설풍 태백 눈설녀(T4,ELITE)
en_waegu_raider_crimson=주홍 갑주 왜구 쾌선대(T3,ELITE)
en_mudflat_crab_crimson=붉은집게 갯벌 대게괴(T2,NORMAL)
en_oreum_boar_tusk=은엄니 오름 멧돼지(T3,ELITE)
en_jurchen_rider_iron=철갑 여진 약탈기병(T4,ELITE)
en_gaema_leopard_shadow=설원 그림자 표범(T4,ELITE)
en_majeok_black=흑기 북방 마적(T3,NORMAL)
en_salt_smuggler_night=달빛 소금 밀수꾼(T2,NORMAL)
en_ginseng_poacher_deep=심산 산삼 도굴패(T2,NORMAL)
en_nakdong_raider_river=여울 낙동강 수적(T2,NORMAL)
en_reed_waterghost_pale=안개 갈대밭 수귀(T2,NORMAL)
en_jeju_dochaebi_blue=푸른불 제주 도채비(T1,NORMAL)
en_jeju_yeonggam_red=노기 붉은 영감(도깨비신)(T2,ELITE)
en_hwangdangseon_storm=폭풍 황당선 선원(T2,NORMAL)
en_lava_serpent_ember=불씨 화산 이무기 새끼(T4,ELITE)
en_yeokcheon_disciple_shadow=암흑 역천 사도(T4,ELITE)
en_halla_serpent_emerald=비취 한라 뱀신 권속(T4,ELITE)
en_amnok_ice_spirit_frost=서리 압록강 얼음정령(T4,ELITE)
en_baekdu_flame_spirit_blazing=작열 백두산 화정령(T5,ELITE)
en_ancient_bulgasari_bronze=청동 고대 불가사리(T5,ELITE)
en_sea_imugi_abyss=심연 동해 이무기(T5,ELITE)
en_dalgyal_gwisin_dusk=황혼 달걀귀신(T1,NORMAL)
en_imjin_waebyeong_ghost=임진 왜병 원혼(T3,NORMAL)
en_byeongja_cheonggun_ghost=병자 청군 원혼(T3,NORMAL)
en_japan_oni=뿔 달린 왜요괴(오니)(T3,NORMAL)

### 물품(deliver·give 용, 권역에서 구하거나 만들 수 있는 것만)
food_rice=백미 한 섬, food_barley=보리 한 섬, food_millet=조 한 섬, food_acorn=도토리, food_kudzu=칡뿌리, food_songgi=송기(소나무 속껍질), food_buckwheat=메밀, food_hare=산토끼 고기, food_pheasant=꿩고기, food_boar=멧돼지 고기, food_bear=반달곰 고기, food_white_deer=백두 백록 고기, food_geonryang=건량(미숫가루) 한 봉, food_nurungji=누룽지 한 덩이, food_yukpo=육포, food_potato=감자, food_sweet_potato=고구마, food_bean=메주콩, food_red_bean=붉은 팥, food_chicken=닭고기, food_pork=돼지고기, food_venison=사슴고기, food_fresh_fish=민물고기, food_anchovy=말린 멸치, food_croaker=민어, food_squid=동해 오징어, food_radish=무·배추, food_wild_greens=산나물, food_shiitake=표고버섯, food_matsutake=송이버섯, food_jocheong=조청, food_honey=토종꿀, food_chili=고춧가루, flv_josamosa_acorn_pack=조삼모사 밤톨·도토리 꾸러미(아침 3·저녁 4 내기용), flv_yuja_sour_tea_pack=표정 찡그리기 방지 꿀유자차 한 봉지, food_rice_mal=백미 한 말, food_barley_mal=보리 한 말, food_millet_mal=조 한 말, food_beef=쇠고기, food_kongnamul=콩나물, food_wild_leek=산달래, food_chestnut=생밤, food_sea_lettuce=파래, food_river_snail=다슬기, food_sweet_fish=강은어, food_geumgang_songi_prime=금강 최상급 송이, food_jeju_okdom=제주 옥돔, food_baekdu_snow_pheasant=설원 백꿩 고기, food_paldo_royal_rice=팔도 진상 백미, food_cheongi_herb_meat=천기 약초 사슴고기, food_egg=달걀, food_tofu=두부, food_garlic=마늘, food_kimchi=김치 한 독, food_jeotgal=젓갈 한 단지, food_unknown=알 수 없는 음식, food_unknown_med=알 수 없는 탕약, mat_iron=무쇠, mat_charcoal=참숯, mat_cowhide=소가죽, mat_fish_glue=어교(민어부레풀), mat_lacquer=옻칠, mat_mulberry=닥나무 껍질, mat_salt=천일 소금, mat_cotton=무명, mat_hemp=삼베, mat_bamboo=대나무, mat_ox_horn=물소뿔, mat_copper=구리, mat_tin=주석, mat_white_clay=백토, mat_celadon_clay=청자토, mat_mother_of_pearl=자개, mat_silk_thread=명주실, mat_wood=느티나무 판재, mat_meteor_iron=운철(별쇠), mat_sarira_crystal=사리 수정, mat_cinnabar=경면주사, item_torch=관솔 횃불, item_tonghaengjeung=관문 통행증, item_bait=짐승 먹이 미끼, item_tent=노숙 텐트(초막), item_chebak=대문에 거는 체, mat_bronze=청동, mat_brass=백동(놋쇠), mat_mercury=수은, mat_steel=단련 강철, mat_silver=은괴, mat_gold=황금, mat_black_iron=오철, mat_saltpeter=염초, mat_sulfur=유황, mat_gunpowder=흑색화약, mat_pine=소나무 판재, mat_oak=참나무 판재, mat_birch=박달나무, mat_ginkgo=은행나무, mat_chunyang_pine=춘양목, mat_rosewood=자단목, mat_rabbit_hide=토끼가죽, mat_wolf_hide=늑대가죽, mat_boar_hide=멧돼지 가죽, mat_deer_hide=사슴가죽, mat_tiger_hide=호피, mat_bear_hide=반달곰 가죽, mat_imugi_scale=이무기 비늘, mat_dragon_scale=천년 용비늘, mat_granite=화강석, mat_basalt=제주 현무암, mat_bluestone=청석, mat_jade=백옥, mat_jayeom=자염(구운 소금), mat_jukyeom=죽염, mat_rock_salt=암염, mat_silk_cloth=비단 옷감, mat_dokkaebi_shard=도깨비 쇳조각, mat_yokai_charcoal=요기 숯, mat_ghost_silk=원혼의 비단, mat_gumiho_fur=구미호 여우털, item_caltrops=쇠마름쇠, item_smoke_bomb=연막통, item_salt_pouch=소금·팥 주머니, item_fire_arrows=화전 다발, item_exorcism_talisman=벽사 주사부, item_poison_dart=황련 독침, item_jillyeopo=질려포, item_bigyeok=비격진천뢰, item_caravan_pack=행단 보급 꾸러미, item_scent_pouch=구충 향낭, item_straw_spare=행장 수선 꾸러미, item_horse_feed=콩 여물, item_flint_kit=화승·부싯돌 묶음, flv_mask_chin_strap_silk=하회탈 양반탈 턱끈용 튼튼한 무명·비단실, flv_cauldron_lid_iron=방패 대신 밥솥 뚜껑에 쓰는 무쇠 조각, gift_silk_knot=오색 비단 매듭 노리개, gift_bamboo_fan=청죽 합죽선, gift_honey_yakgwa=꿀 약과 꾸러미, gift_incense_pouch=백단 향낭 주머니, gift_inkstone=송연 벼루와 묵 세트, gift_najeon_box=나전칠기 패물함, gift_pansori_fan=명창의 홍칠 합죽선, gift_talchum_charm=하회 목각 탈 부적, gift_jongmyo_jade=종묘 청옥 노리개, gift_arirang_flute=정선 오죽 피리, mat_jang=장(간장·된장), mat_songyeon=송연(松煙), gth_rice_straw=마른 볏짚 단, gth_hemp_fiber=삼베·무명 실뭉치, gth_wild_chestnut_walnut=산밤·호두 꾸러미, gth_five_grain_mix=오곡 곡식 주머니, gth_dyed_cloth_scrap=고운 색천 자투리, gth_bamboo_reed_strip=얇은 대나무·갈대살, gth_mulberry_hanji_sheet=질긴 한지·실 꾸러미, gth_dawn_spring_water=새벽 샘물(용알) 항아리, gth_fresh_rice_grain=정성껏 고른 햅쌀, gth_pine_needles=향긋한 솔잎 다발, gth_glutinous_rice_flour=멥쌀·반죽 재료, gth_calamus_root=향긋한 창포 뿌리·잎, gth_summer_herb_leaf=산들 약초 잎, gth_red_bean_grain=붉은 팥·곡식 자루, gth_sweet_rice_dough=새알심 반죽 뭉치, gth_tin_can_scrap=구멍 뚫린 깡통·철편, gth_dry_pine_torchwood=마른 소나무 관솔·장작, gth_thick_straw_bundle=굵은 볏짚 묶음, gth_iron_stake_ring=무쇠 말뚝·고리, gth_jeju_seaweed_tot=바다 미역·톳 다발, gth_jeju_wild_herb=제주 들풀 약초, gth_mountain_namul=여린 산나물·취나물, gth_dried_herb_root=말린 약초·뿌리, gth_malted_barley_rice=엿기름·곡식 자루, gth_nuruk_ferment_cake=발효 누룩·떡고물, gth_soybean_meju_block=삶은 콩·메주 덩어리, gth_charcoal_dried_pepper=참숯·말린 고추, gth_tender_tea_sprout=여린 봄 찻잎, gth_clean_brazier_coal=은은한 숯불 덩이, gth_hemp_ramie_stalk=삼베·모시 줄기, gth_spun_yarn_bobbin=곱게 잣은 실타래, gth_clam_shell_basket=갯벌 바지락·조개 바구니, gth_twined_net_cord=그물 깁는 튼튼한 끈, gth_five_color_ribbon=오색 천·실 오라기, gth_winter_radish_siraegi=무·시래기 꾸러미, gth_fine_pottery_clay=고운 찰흙·모래, gth_roasted_soy_powder=볶은 콩·콩고물 자루, gth_sea_salt_crystal=햇볕 말린 천일염, gth_basalt_hearth_stone=구멍 뚫린 현무암 돌, mat_haeju_surok_clay=해주 수록 찰흙, mat_pyeongyang_munsu_stone=대동강 문수석 조각, mat_samhan_cheongdong_ingot=삼한 고동(古銅) 조각, mat_baekdu_cheongi_iron=백두 천기 철광석, mat_sesame_oil=참기름, mat_perilla_oil=들기름, mat_vinegar=막걸리 식초, mat_firewood=장작 한 단, mat_straw_rope=새끼줄, mat_oil_paper=유지(기름 먹인 종이), item_oil_lantern=기름 등롱, gift_misori=미투리 한 켤레, gift_oiled_umbrella=지우산(기름 먹인 우산), gift_sesame_dasik=깨다식, herb_gamcho=감초, herb_danggwi=당귀, herb_cheongung=천궁, herb_jakyak=작약, herb_hwanggi=황기, herb_baekchul=백출, herb_daechu=건대추(약재), herb_saenggang=생강, herb_ssuk=강화 약쑥, herb_sukjihwang=숙지황, herb_bokryeong=복령, herb_yukgye=육계, herb_geumeunhwa=금은화, herb_insam=산양삼(山養蔘), herb_yeongji=영지, herb_nokyong=녹용, herb_uhwang=우황, herb_sahyang=사향, herb_sansam=백두 산삼, herb_gilgyeong=길경(도라지), herb_bakha=박하, herb_jinpi=진피(귤껍질), herb_omija=오미자, herb_hwangnyeon=황련, herb_gugija=구기자, herb_maekmundong=맥문동, herb_cheonma=천마, herb_seokcheong=석청(바위꿀), herb_ungdam=웅담, herb_yongnoehyang=용뇌향, herb_dongchunghacho=동충하초, flv_toad_lucky_herb=허당 두꺼비가 문 앞에 두고 간 풀잎 약초, herb_gwangju_cheongung=광주 산천궁, herb_hwanghae_baekha=황해 들박하, herb_pyeongnam_doraji=평남 산길경, herb_seorak_hwanggi=설악 황기 뿌리, herb_cheongi_seoncho=천기 선초(仙草), fr_gukbap=장터 국밥, fr_kongnamul=콩나물국밥, fr_jumeokbap=주먹밥, fr_sujebi=수제비, fr_bindaetteok=빈대떡, fr_seolleongtang=설렁탕, fr_tteokguk=떡국, fr_jeonju_bibimbap=전주 비빔밥, fr_pyeongyang_naengmyeon=평양 냉면, fr_galbijjim=갈비찜, fr_gujeolpan=구절판, fr_jeonbokcho=전복초, fr_eomandu=어만두, fr_tarakjuk=타락죽, fr_yaksik=약식, fr_gungjung_tteokbokki=궁중 떡볶이, fr_daehajjim=대하찜, fr_sinseollo=신선로, fr_gamja_ongsimi=강원 감자옹심이, fr_jeju_goguma=제주 고구마범벅, fr_andong_jjimdak=안동 찜닭, fr_jeyuk=매콤 제육볶음, fr_fish_jorim=동해 생선조림, fr_mushroom_hotpot=송이 버섯전골, fr_abalone_juk=제주 전복죽, fr_sannamul_bibim=산나물 비빔밥, fr_gaeseong_bossam=개성 보쌈, fr_eobok_jaengban=평양 어복쟁반, fr_ganggye_baeksuk=강계 산삼백숙, fr_jukyeom_boar=죽염 멧돼지 구이, fr_tangpyeongchae=탕평채, fr_yakgwa=약과, fr_yuja_hwachae=유자화채, fr_miyeokguk=미역국, fr_dotorimuk=도토리묵, fr_songgitteok=송기떡, fr_sanjeok=야영 산적, fr_ungjang=웅장찜(熊掌), fr_nokpo=녹포(鹿脯), fr_jeju_seolmundae_juk=설문대 메밀죽, fr_t1_dalrae_bap=산달래 비빔밥, fr_t1_bam_juk=생밤 쑤기 죽, fr_t1_parae_bap=파래 얹은 조밥, fr_t1_daseulgi_guk=다슬기 된장국, fr_t1_eogeo_gui=강은어 구이, fr_t1_nurungji_tang=누룽지 끓임, fr_d_chamgireum_bibimbap=참기름 비빔밥, fr_d_deulgireum_bap=들기름 나물밥, fr_d_dubu_jeongol=두부 전골, fr_d_gyeran_jjim=달걀찜, fr_d_memil_guksu=메밀 국수, fr_d_jeotgal_ssambap=젓갈 쌈밥, fr_d_yakbap=약밥, sp_jeonju_hanji=전주 한지, sp_hansan_mosi=한산 모시, sp_andong_po=안동포, sp_damyang_bamboo=담양 죽물, sp_yeonggwang_gulbi=영광 굴비, sp_gaeseong_insam=개성 인삼(開城人蔘), sp_gaeseong_hongsam=개성 인삼 상품, sp_jeju_gamgyul=제주 진상 감귤, sp_hamgyeong_myeongtae=북관 명태, sp_ganghwa_hwamunseok=강화 화문석, sp_anseong_yugi=안성 유기, sp_uljin_daege=울진 대게, sp_boeun_daechu=보은 대추, sp_gochang_bokbunja=고창 복분자주, sp_sangju_gotgam=상주 곶감, sp_haeju_meok=해주 먹, sp_bongsan_bae=봉산 참배, sp_pyeongyang_chilgi=평양 칠기, sp_uiju_dambi=의주 담비 가죽, sp_hoeryeong_oji=회령 오지그릇, sp_gangjin_celadon=강진 상감청자, sp_bunwon_porcelain=분원 백자 달항아리, sp_tongyeong_najeon=통영 나전칠기함, sp_her_066=명량 해저 인양 청자, sp_her_112=삼척 해저 인양 청자, sp_her_115=단양 복원 도자, sp_her_121=태안 해저 인양 청자, sp_her_123=부안 복원 도자, sp_her_125=신안 해저 인양 청자, sp_her_138=압록강 해저 인양 청자, sp_her_142=회령 복원 도자, sp_her_n007=제주 목관아지 출토 분청사기 재현품, sp_her_n020=차귀도 해역 침몰선 해저 청자 재현품, sp_her_n024=강진 청자 상감운학문 매병 재현품, sp_her_n030=진도 용장산성 행궁터 유물 재현품, sp_her_n032=강진 사당리 고려청자 요지 비색발 재현품, sp_her_n067=동래 동삼동 패총 융기문토기 재현품, sp_her_n232=철원 궁예 태봉국 철원도성 금와 재현품, sp_her_n292=평양 안학궁터 고구려 수막새 재현품, sp_her_n395=경성 온천 도요지 고려 흑유자기 재현품, sp_her_n408=무산 오진리 원시 주거지 빗살무늬토기 재현품, sp_her_n419=부령 고려청자 가마터 출토 명품완 재현품, sp_her_n426=무산 도요지 백자 청화항아리 재현품, sp_her_n439=경원 고려청자 가마터 출토 명품완 재현품, sp_her_n446=종성 도요지 백자 청화항아리 재현품, sp_chuncheon_jat=춘천 잣, sp_pyeongyang_nokdu=평양 녹두, sp_ongjin_daeha=옹진 대하, sp_uiju_jinmal=의주 진말, sp_gadeok_daegu=가덕 대구, sp_jeju_malchong=제주 말총, sp_jeju_jeonbok=제주 전복, sp_hanyang_tarak=타락, sp_namhae_yuja=남해 유자, sp_hadong_jakseol=하동 작설차, sp_yeonan_chamgireum=연안 참기름, sp_jeju_miyeok=제주 미역, sp_dongnae_waegwan=동래 왜관 교역품, sp_ganggye_sam=강계 삼, sp_tongyeong_gat=통영 갓, sp_haeju_songyeonmuk=해주 송연먹, sp_hansan_mosi_jeoksam=한산 모시 적삼, sp_jeonju_hanji_g1=전주 한지 상품, sp_jeonju_hanji_g2=전주 한지 진상품, sp_hansan_mosi_g1=한산 모시 상품, sp_hansan_mosi_g2=한산 모시 진상품, sp_andong_po_g1=안동포 상품, sp_andong_po_g2=안동포 진상품, sp_damyang_bamboo_g1=담양 죽물 상품, sp_damyang_bamboo_g2=담양 죽물 진상품, sp_yeonggwang_gulbi_g1=영광 굴비 상품, sp_yeonggwang_gulbi_g2=영광 굴비 진상품, sp_gaeseong_insam_g2=개성 인삼 진상품, sp_jeju_gamgyul_g1=제주 감귤 상품, sp_hamgyeong_myeongtae_g1=북관 명태 상품, sp_hamgyeong_myeongtae_g2=북관 명태 진상품, sp_ganghwa_hwamunseok_g1=강화 화문석 상품, sp_anseong_yugi_g1=안성 유기 상품, sp_anseong_yugi_g2=안성 유기 진상품, sp_chuncheon_jat_g1=춘천 잣 상품, sp_chuncheon_jat_g2=춘천 잣 진상품, sp_uljin_daege_g1=울진 대게 상품, sp_uljin_daege_g2=울진 대게 진상품, sp_boeun_daechu_g1=보은 대추 상품, sp_boeun_daechu_g2=보은 대추 진상품, sp_gochang_bokbunja_g1=고창 복분자주 상품, sp_gochang_bokbunja_g2=고창 복분자주 진상품, sp_sangju_gotgam_g1=상주 곶감 상품, sp_sangju_gotgam_g2=상주 곶감 진상품, sp_haeju_meok_g1=해주 먹 상품, sp_bongsan_bae_g1=봉산 참배 상품, sp_bongsan_bae_g2=봉산 참배 진상품, sp_pyeongyang_chilgi_g1=평양 칠기 상품, sp_uiju_dambi_g1=의주 담비 가죽 상품, sp_hoeryeong_oji_g1=회령 오지그릇 상품, sp_hoeryeong_oji_g2=회령 오지그릇 진상품, sp_paju_jangdan_kong=파주 장단콩 상품, sp_icheon_salsal=이천 쌀 상품, sp_jaeryeong_gam=재령 감 상품, sp_sincheon_pyeongya_ori=신천 평야 찰벼, sp_pyeongyang_euneo_dry=대동강 은어 말린 것, sp_sakju_sambe=삭주 삼베 상품, sp_deokwon_haejo=덕원 해조 상품


## 산출물 형식
`{"events":[ 이벤트 1개 ],"notes":["확인필요·가정"]}` 순수 JSON 하나만.
