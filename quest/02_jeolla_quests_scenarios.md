# 전라도(MAP_07 전라북부 · MAP_08 전라남부) 퀘스트 및 시나리오 명세 (구조화 MD)

- 대상 권역: `MAP_07`, `MAP_08` (총 `23`건 변환 완료)
- 검증 상태: 모든 `route`, `stages`, `start_node`가 `데이터셋_전체.xlsx`의 유효 노드 ID와 일치 (`errors: 0`)

## 1. 동료 영입 연계 퀘스트 (10건 / 11명 통합)
### `q_cp_c51` — 동료 영입: 전주 한지장이 (`cp_c51`)
- 권역 / 등급 / 최소 신분: `MAP_07` / Tier `1` / Rank `1`
- 조건: 닥나무 껍질(mat_mulberry) 채집 및 한지 발 뜨기 완료
- 동선(`route`): `["ND_07_CITY_NAMWONDOHOBU", "ND_07_CITY_JEONJUJEONRAGAMYEONG"]`
  - 선택지 `know`: 〔공(工) 2〕 닥풀 농도와 잿물 삶는 시간을 정확히 맞춘다. | req=`{"knowledge": {"gong": 2}}` | effects=`{"knowledge_xp": {"gong": 25}, "flag": "choice:q_cp_c51:know"}`
  - 선택지 `pay`: 〔엽전 40냥〕 상등 닥나무 껍질과 닥풀 값을 대어 준다. | req=`{"money": 40}` | effects=`{"money": -40, "knowledge_xp": {"sang": 15}, "flag": "choice:q_cp_c51:pay"}`
  - 선택지 `plain`: 냇가에서 닥나무 껍질 벗기는 일부터 거든다. | req=`{}` | effects=`{"flag": "choice:q_cp_c51:plain"}`

### `q_cp_bobusang` — 동료 영입: 삼남 보부상(부상) (`cp_bobusang`)
- 권역 / 등급 / 최소 신분: `MAP_07` / Tier `1` / Rank `1`
- 조건: 세 도시에 걸친 특산물 무역 3회 완수
- 동선(`route`): `["ND_07_CITY_NAMWONDOHOBU", "ND_07_CITY_JEONJUJEONRAGAMYEONG"]`
  - 선택지 `know`: 〔상(商) 2〕 삼남 오일장 시세표와 물류 경로를 한눈에 짚어 낸다. | req=`{"knowledge": {"sang": 2}}` | effects=`{"knowledge_xp": {"sang": 30}, "flag": "choice:q_cp_bobusang:know"}`
  - 선택지 `pay`: 〔엽전 60냥〕 부상단 통행 신표와 여비를 보태어 준다. | req=`{"money": 60}` | effects=`{"money": -60, "knowledge_xp": {"sang": 20}, "flag": "choice:q_cp_bobusang:pay"}`
  - 선택지 `plain`: 직접 짐을 지고 장터를 돌며 거래 실적을 쌓는다. | req=`{}` | effects=`{"flag": "choice:q_cp_bobusang:plain"}`

### `q_cp_c22` — 동료 영입: 구휼 관리 채규서 (`cp_c22`)
- 권역 / 등급 / 최소 신분: `MAP_07` / Tier `2` / Rank `2`
- 조건: 흉년 구휼미 확보 및 빈민 구제 완수
- 동선(`route`): `["ND_07_CITY_NAMWONDOHOBU", "ND_07_CITY_JEONJUJEONRAGAMYEONG"]`
  - 선택지 `know`: 〔농(農) 3〕 벽골제 수리 논법과 조창 재고 장부를 대조한다. | req=`{"knowledge": {"nong": 3}}` | effects=`{"knowledge_xp": {"nong": 40}, "flag": "choice:q_cp_c22:know"}`
  - 선택지 `pay`: 〔엽전 100냥〕 구휼미 매입 자금을 쾌척한다. | req=`{"money": 100}` | effects=`{"money": -100, "knowledge_xp": {"yu": 25}, "flag": "choice:q_cp_c22:pay"}`
  - 선택지 `plain`: 진휼소에서 죽을 쑤고 곡식을 나누는 일손을 거든다. | req=`{}` | effects=`{"flag": "choice:q_cp_c22:plain"}`

### `q_cp_c55` — 동료 영입: 성춘향 & 암행어사 이몽룡 연작 (`cp_c55`)
- 권역 / 등급 / 최소 신분: `MAP_07` / Tier `2` / Rank `2`
- 조건: 변학도 비리 장부 확보 및 암행어사 재판 통과 (cp_c55·cp_c56 연동)
- 동선(`route`): `["ND_07_CITY_JEONJUJEONRAGAMYEONG", "ND_07_STATION_OSUYEOK", "ND_07_CITY_NAMWONDOHOBU"]`
  - 선택지 `know`: 〔유(儒) 2〕 탐관오리의 횡포를 법도와 증거로 단죄하겠다고 다짐한다. | req=`{"knowledge": {"yu": 2}}` | effects=`{"knowledge_xp": {"yu": 35}, "flag": "choice:q_cp_c55:know"}`
  - 선택지 `pay`: 〔엽전 60냥〕 옥중의 춘향에게 전할 약재와 삯을 챙긴다. | req=`{"money": 60}` | effects=`{"money": -60, "knowledge_xp": {"sa": 20}, "flag": "choice:q_cp_c55:pay"}`
  - 선택지 `plain`: 곧장 오수역으로 발걸음을 옮긴다. | req=`{}` | effects=`{"flag": "choice:q_cp_c55:plain"}`

### `q_cp_c57` — 동료 영입: 인덕의 사나이 흥부 (`cp_c57`)
- 권역 / 등급 / 최소 신분: `MAP_08` / Tier `2` / Rank `2`
- 조건: 다리 부러진 제비 치료 및 구례 이웃 나눔 완수
- 동선(`route`): `["ND_08_CITY_GWANGJUMOK", "ND_08_TOWN_GURYEHYEONCHISO"]`
  - 선택지 `know`: 〔농(農) 3〕 약초 찜질과 대나무 부목으로 제비 다리를 정교하게 고정한다. | req=`{"knowledge": {"nong": 3}}` | effects=`{"knowledge_xp": {"nong": 35}, "flag": "choice:q_cp_c57:know"}`
  - 선택지 `pay`: 〔엽전 50냥〕 아이들 먹일 곡식과 치료 약재 값을 보태어 준다. | req=`{"money": 50}` | effects=`{"money": -50, "knowledge_xp": {"yu": 20}, "flag": "choice:q_cp_c57:pay"}`
  - 선택지 `plain`: 명주실로 상처를 동여매고 정성껏 돌본다. | req=`{}` | effects=`{"flag": "choice:q_cp_c57:plain"}`

### `q_cp_honggildong` — 동료 영입: 활빈당 수장 홍길동 (`cp_honggildong`)
- 권역 / 등급 / 최소 신분: `MAP_08` / Tier `3` / Rank `3`
- 조건: 탐관오리 율도미 압류 및 둔갑 분신술 시험 통과
- 동선(`route`): `["ND_07_CITY_NAMWONDOHOBU", "ND_08_CITY_NAJUMOK", "ND_08_TEMPLE_JANGSEONGBAEKYANGSA"]`
  - 선택지 `know`: 〔선(仙) 4〕 도술의 기운을 읽어 여덟 분신 중 본체를 단번에 꿰뚫는다. | req=`{"knowledge": {"seon": 4}}` | effects=`{"knowledge_xp": {"seon": 55}, "flag": "choice:q_cp_honggildong:know"}`
  - 선택지 `pay`: 〔엽전 120냥〕 활빈당 빈민 구휼 군자금을 보탠다. | req=`{"money": 120}` | effects=`{"money": -120, "knowledge_xp": {"sang": 30}, "flag": "choice:q_cp_honggildong:pay"}`
  - 선택지 `plain`: 정면 승부로 시험을 통과하겠다고 선언한다. | req=`{}` | effects=`{"flag": "choice:q_cp_honggildong:plain"}`

### `q_cp_jeongyakyong` — 동료 영입: 다산 정약용 (`cp_jeongyakyong`)
- 권역 / 등급 / 최소 신분: `MAP_08` / Tier `3` / Rank `3`
- 조건: 《목민심서》 초고 회수 및 강진 다산초당 교유 완수
- 동선(`route`): `["ND_07_CITY_NAMWONDOHOBU", "ND_08_CITY_NAJUMOK", "ND_08_TOWN_GANGJINHYEONCHISO"]`
  - 선택지 `know`: 〔유(儒) 4〕 경세유표와 목민심서의 애민·법제 논리로 아전을 논파한다. | req=`{"knowledge": {"yu": 4}}` | effects=`{"knowledge_xp": {"yu": 60}, "flag": "choice:q_cp_jeongyakyong:know"}`
  - 선택지 `pay`: 〔엽전 120냥〕 유배지 필사 한지와 먹·서책 비용을 지원한다. | req=`{"money": 120}` | effects=`{"money": -120, "knowledge_xp": {"gong": 30}, "flag": "choice:q_cp_jeongyakyong:pay"}`
  - 선택지 `plain`: 직접 흩어진 원고 낱장을 추적하러 나선다. | req=`{}` | effects=`{"flag": "choice:q_cp_jeongyakyong:plain"}`

### `q_cp_c08` — 동료 영입: 추사 김정희 (`cp_c08`)
- 권역 / 등급 / 최소 신분: `MAP_08` / Tier `3` / Rank `3`
- 조건: 전주 한지와 먹을 갖추어 제주 대정현 유배지에서 《세한도》 교유
- 동선(`route`): `["ND_08_CITY_SUNCHEONDOHOBU", "ND_17_CITY_JEJUMOKJEJUEUPSEONG", "ND_17_TOWN_DAEJEONGHYEON"]`
  - 선택지 `know`: 〔사(史) 4〕 금석학과 추사체의 필법을 논하며 예술혼을 기린다. | req=`{"knowledge": {"sa": 4}}` | effects=`{"knowledge_xp": {"sa": 60}, "flag": "choice:q_cp_c08:know"}`
  - 선택지 `pay`: 〔엽전 120냥〕 최고급 한지와 송연먹을 마련해 전달한다. | req=`{"money": 120}` | effects=`{"money": -120, "knowledge_xp": {"yu": 30}, "flag": "choice:q_cp_c08:pay"}`
  - 선택지 `plain`: 유배지 가시 울타리 너머로 안부를 전하며 길을 잇는다. | req=`{}` | effects=`{"flag": "choice:q_cp_c08:plain"}`

### `q_cp_c33` — 동료 영입: 보조국사 지눌 (`cp_c33`)
- 권역 / 등급 / 최소 신분: `MAP_08` / Tier `3` / Rank `3`
- 조건: 순천 송광사 수선사 결사문 서명 및 조계산 법담 완료
- 동선(`route`): `["ND_10_CITY_DONGRAEHYEON", "ND_08_CITY_NAJUMOK", "ND_08_TEMPLE_SONGGWANGSA"]`
  - 선택지 `know`: 〔불(佛) 4〕 돈오점수와 정혜쌍수의 이치를 화답한다. | req=`{"knowledge": {"bul": 4}}` | effects=`{"knowledge_xp": {"bul": 60}, "flag": "choice:q_cp_c33:know"}`
  - 선택지 `pay`: 〔엽전 120냥〕 수선사 결사 도량 공양 시주를 올린다. | req=`{"money": 120}` | effects=`{"money": -120, "knowledge_xp": {"bul": 30}, "flag": "choice:q_cp_c33:pay"}`
  - 선택지 `plain`: 발걸음을 옮겨 조계산 산문을 두드린다. | req=`{}` | effects=`{"flag": "choice:q_cp_c33:plain"}`

### `q_cp_yisunsin` — 동료 영입: 충무공 이순신 (`cp_yisunsin`)
- 권역 / 등급 / 최소 신분: `MAP_08` / Tier `3` / Rank `3`
- 조건: 난중일기 수첩 전달 및 남해안 해적 함대 격퇴
- 동선(`route`): `["ND_17_CITY_JEJUMOKJEJUEUPSEONG", "ND_08_CITY_NAJUMOK", "ND_08_SCENIC_YEOSUJINNAMGWAN"]`
  - 선택지 `know`: 〔사(史) 4〕 조수간만의 차와 학익진·일자진 해전 진법을 논한다. | req=`{"knowledge": {"sa": 4}}` | effects=`{"knowledge_xp": {"sa": 60}, "flag": "choice:q_cp_yisunsin:know"}`
  - 선택지 `pay`: 〔엽전 150냥〕 수군 군량과 화약 보급 자금을 지원한다. | req=`{"money": 150}` | effects=`{"money": -150, "knowledge_xp": {"yu": 35}, "flag": "choice:q_cp_yisunsin:pay"}`
  - 선택지 `plain`: 검을 쥐고 선봉에 서겠다고 맹세한다. | req=`{}` | effects=`{"flag": "choice:q_cp_yisunsin:plain"}`

### `q_cp_bari` — 동료 영입: 무조신 바리공주 (`cp_bari`)
- 권역 / 등급 / 최소 신분: `MAP_07` / Tier `3` / Rank `3`
- 조건: 서천 생명수 회수 및 부모 구원·씻김굿 제의 완수
- 동선(`route`): `["ND_10_CITY_DAEGUGYEONGSANGGAMYEONG", "ND_07_CITY_JEONJUJEONRAGAMYEONG", "ND_07_CITY_NAMWONDOHOBU"]`
  - 선택지 `know`: 〔선(仙) 4〕 무가(巫歌)의 진언과 오색 꽃의 영험한 기운을 풀이한다. | req=`{"knowledge": {"seon": 4}}` | effects=`{"knowledge_xp": {"seon": 60}, "flag": "choice:q_cp_bari:know"}`
  - 선택지 `pay`: 〔엽전 120냥〕 제향에 쓸 맑은 향과 꽃 공양 비용을 보탠다. | req=`{"money": 120}` | effects=`{"money": -120, "knowledge_xp": {"bul": 30}, "flag": "choice:q_cp_bari:pay"}`
  - 선택지 `plain`: 묵묵히 산길의 요기를 막아 주며 동행한다. | req=`{}` | effects=`{"flag": "choice:q_cp_bari:plain"}`

## 2. 전설 · 비전 전수 통합 퀘스트 (3건)
### `q_lore_122` — 【전설】 익산 미륵사지 석탑과 왕궁리 사리장엄구 (연작 통합)
- 분류 / 등급 / 최소 신분: `lore` / Tier `5` / Rank `4`
- 동선(`route`): `["ND_07_STATION_SAMRYEYEOK", "ND_07_TEMPLE_GEUMSANSA", "ND_07_STUPA_IKSANWANGGUNGRIOCHEUNGSEOKTAPSARIJANGEOMGU", "ND_07_STUPA_IKSANMIREUKSAJISEOKTAP"]`
- 보상: `{"heritage_unlock": "her_122", "secondary_unlock": "her_n105"}`

### `q_lore_063` — 【전설】 조계산 송광사 국사전과 목조삼존불감 (연작 통합)
- 분류 / 등급 / 최소 신분: `lore` / Tier `5` / Rank `4`
- 동선(`route`): `["ND_08_STATION_NAKANEUPSEONGIYANGYEOKCHAM", "ND_08_SCENIC_SUNCHEONSEONAMSASEUNGSEONGYO", "ND_08_CITY_SUNCHEONDOHOBU", "ND_08_TEMPLE_SONGGWANGSA"]`
- 보상: `{"heritage_unlock": "her_063", "secondary_unlock": "her_n044"}`

### `q_rcp_gangjin_celadon` — 비전 전수: 강진 비색 상감청자 매병 (통합판)
- 분류 / 등급 / 최소 신분: `recipe` / Tier `4` / Rank `3`
- 동선(`route`): `["ND_08_TOWN_GANGJINHYEONCHISO", "ND_08_TEMPLE_WOLCHULSANMUWISA", "ND_08_RUIN_GANGJINSADANGRICHEONGJAGAMATEO"]`
- 보상: `{"item": "spr_gangjin_celadon"}`

## 3. 전라도 설화 · 역사 · 초중등 감동 이벤트 (7건)
### `ev_jeolla_byeokgolje` — 벽골제의 쌍룡과 단야 낭자 (`설화` · Tier `2`)
- 발동 조건(`trigger`): `{"region": "MAP_07", "rank_min": 1, "solar_terms": ["망종", "하지", "소서"]}`
- 도감 요약: 우리나라 최고(最古)의 저수지 김제 벽골제 축조와 청룡·백룡의 싸움 속에서 제방을 지킨 단야 낭자의 설화.
  - 1단계 (`ND_07_TOWN_GIMJEGUNBYEOKGOLJECHISO` · `talk`): 김제 벽골제 치소. 장마철 큰물이 불어나 제방이 무너질 위기다. 청룡과 백룡의 싸움 전설이 전해진다.
  - 2단계 (`ND_07_TOWN_GIMJEGUNBYEOKGOLJECHISO` · `choice`): 수문을 열어 물길을 다스릴 방도를 정한다.
  - 3단계 (`ND_07_TOWN_GIMJEGUNBYEOKGOLJECHISO` · `minigame`): 물길을 잠재우는 수호 부적을 획순대로 그린다.

### `ev_jeolla_osu_dog` — 오수역의 불길을 막은 의로운 개 (`설화` · Tier `1`)
- 발동 조건(`trigger`): `{"region": "MAP_07", "rank_min": 1}`
- 도감 요약: 술에 취해 들판에 잠든 주인을 구하려 온몸에 물을 적셔 산불을 끈 의견(義犬) 설화. 지명 '오수(獒樹)'의 유래.
  - 1단계 (`ND_07_STATION_OSUYEOK` · `talk`): 오수역 주막에서 주인을 위해 목숨을 바친 의로운 개와 지팡이가 나무가 된 의견비 이야기를 듣는다.
  - 2단계 (`ND_07_STATION_OSUYEOK` · `battle`): 들불 소동을 틈타 역마를 노리는 화적패 졸개들을 물리친다.

### `ev_jeolla_kongjwi_patjwi` — 전주 서문 밖 30리, 콩쥐와 착한 두꺼비 (`설화` · Tier `1`)
- 발동 조건(`trigger`): `{"region": "MAP_07", "rank_min": 1}`
- 도감 요약: 전북 완주·전주 일대에 전승되는 한국 대표 전래동화 《콩쥐팥쥐전》 설화. 권선징악과 협동의 가치를 전한다.
  - 1단계 (`ND_07_CITY_JEONJUJEONRAGAMYEONG` · `talk`): 전주 감영 서문 밖 들판에서 밑 빠진 독과 거친 돌밭 때문에 울고 있는 착한 콩쥐를 만난다.
  - 2단계 (`ND_07_CITY_JEONJUJEONRAGAMYEONG` · `choice`): 두꺼비와 검은 소를 도와 콩쥐의 일손을 거든다.
  - 3단계 (`ND_07_CITY_JEONJUJEONRAGAMYEONG` · `deliver`): 잔치에 갈 수 있도록 고운 신발(짚신 또는 비단 짚신)을 전해 준다.

### `ev_jeolla_jeonjusago_silrok` — 목숨 걸고 지킨 조선왕조실록 (안의·손홍록) (`역사` · Tier `2`)
- 발동 조건(`trigger`): `{"region": "MAP_07", "rank_min": 2}`
- 도감 요약: 1592년 임진왜란 속에서도 전주 선비 안의·손홍록이 목숨을 바쳐 유일하게 남은 《조선왕조실록》 전주사고본을 지켜낸 감동 실화.
  - 1단계 (`ND_07_SEOWON_JEONJUGYEONGGIJEON` · `talk`): 전주 경기전. 한양·충주·성주 사고가 모두 불타고 오직 전주사고본만이 남은 절체절명의 위기다.
  - 2단계 (`ND_07_CITY_JEONJUJEONRAGAMYEONG` · `deliver`): 실록과 태조 어진을 안전하게 싸기 위해 전주 한지를 조달한다.
  - 3단계 (`ND_07_TOWN_JEONGEUP` · `battle`): 내장산 암자로 실록을 옮기는 길목을 가로막는 약탈대를 격퇴한다.

### `ev_jeolla_yeongsan_skates` — 영산포 홍어장수 문순득의 표류기 (`역사` · Tier `2`)
- 발동 조건(`trigger`): `{"region": "MAP_08", "rank_min": 1}`
- 도감 요약: 우이도 홍어장수 문순득이 유구국·필리핀·마카오를 표류하고 3년 만에 살아서 돌아온 실화. 정약전의 《표해시말》의 모델.
  - 1단계 (`ND_08_STATION_YEONGSANPOJOCHANGYEOKCHAM` · `talk`): 영산포 조창 역참에서 먼 남쪽 나라들을 표류하고 살아 돌아온 상인 문순득의 기적 같은 항해담을 듣는다.
  - 2단계 (`ND_08_CITY_NAJUMOK` · `choice`): 문순득의 낯선 화폐와 항해 지식을 어떻게 활용할까?

### `ev_jeolla_jindo_ssitgim` — 진도 씻김굿과 울돌목의 진혼곡 (`설화` · Tier `2`)
- 발동 조건(`trigger`): `{"region": "MAP_08", "rank_min": 2, "time": "NIGHT_ONLY"}`
- 도감 요약: 망자의 한을 씻어 극락왕생을 비는 국가무형유산 진도 씻김굿과 명량 울돌목의 진혼 설화.
  - 1단계 (`ND_08_SHRINE_JINDOSSITGIMGUTDANGGOLPAN` · `minigame`): 진도 씻김굿 당골판에서 무가 장단에 맞춰 넋건지기 제의를 올린다.
  - 2단계 (`ND_08_WRECK_MYEONGRYANGULDOLMOK` · `talk`): 명량 울돌목의 거친 물살이 잠잠해지며 바다 위 뱃길의 가호를 얻는다.

### `ev_jeolla_gurye_unjoru` — 구례 운조루의 쌀뒤주 '타인능해' (`역사` · Tier `1`)
- 발동 조건(`trigger`): `{"region": "MAP_08", "rank_min": 1}`
- 도감 요약: 노블레스 오블리주의 상징 구례 운조루 '타인능해(他人能解)' 쌀뒤주 실화.
  - 1단계 (`ND_08_TOWN_GURYEHYEONCHISO` · `talk`): 구례현 치소. 흉년마다 가난한 이웃이 누구든 쌀을 퍼 갈 수 있도록 아래에 구멍을 뚫어 둔 운조루 쌀뒤주 이야기를 듣는다.
  - 2단계 (`ND_08_TOWN_GURYEHYEONCHISO` · `deliver`): 쌀뒤주에 백미 한 말을 보태어 어려운 이웃들과 나눈다.

## 4. 전라도 독립 시나리오 (2편)
### `sc_jeolla_gyeonhwon` — 후백제 견훤 — 완산주의 미륵불 (주인공: `견훤` · `cls_eosa`)
- 시작 거점: `ND_07_CITY_JEONJUJEONRAGAMYEONG` | 시대 안내: 본편(1861)보다 약 960년 앞선 후삼국 격동기의 설화적 재구성입니다.
  - 1장 (Tier 1 · 지렁이의 아들과 완산주): ND_07_CITY_JEONJUJEONRAGAMYEONG(talk) → ND_07_TOWN_GIMJEGUNBYEOKGOLJECHISO(battle)
  - 2장 (Tier 2 · 미륵불의 계시): ND_07_STUPA_IKSANMIREUKSAJISEOKTAP(minigame) → ND_07_TEMPLE_MOAKSANGEUMSANSA(talk)
  - 3장 (Tier 3 · 영산강과 월출산 비보): ND_08_CITY_NAJUMOK(talk) → ND_08_STATION_YEONGSANPOJOCHANGYEOKCHAM(deliver) → ND_08_RUIN_YEONGAMDOGAPSAHAETALMUN(choice)
  - 4장 (Tier 4 · 대야성의 혈전): ND_07_CITY_NAMWONDOHOBU(talk) → ND_10_TOWN_HAPCHEON(talk) → ND_10_CITY_DAEGUGYEONGSANGGAMYEONG(battle)
  - 5장 (Tier 5 · 금산사의 눈물과 미륵의 꿈): ND_06_CITY_GONGJUCHUNGCHEONGGAMYEONG(talk) → ND_01_CITY_GAESEONGBU(talk) → ND_07_TEMPLE_MOAKSANGEUMSANSA(minigame)

### `sc_jeolla_myeongryang_12ships` — 열두 척의 배와 백성의 노 — 이순신과 이름 없는 사공들 (주인공: `이순신 전령` · `cls_eosa`)
- 시작 거점: `ND_08_CITY_SUNCHEONDOHOBU` | 시대 안내: 1597년 정유재란, 칠천량 패전 직후 회령포에서 울돌목까지 이순신 장군과 전라도 백성들이 함께 일군 기적의 기록입니다.
  - 1장 (Tier 1 · 백의종군과 수군 재건): ND_08_CITY_SUNCHEONDOHOBU(talk) → ND_08_TOWN_JANGHEUNGDOHOBUCHISO(deliver)
  - 2장 (Tier 2 · 신에게는 아직 열두 척의 배가 있사옵니다): ND_08_TOWN_GANGJINHYEONCHISO(talk) → ND_08_TOWN_HAENAM(choice)
  - 3장 (Tier 3 · 울돌목의 물때와 강강술래): ND_08_TOWN_JINDO(talk) → ND_08_SHRINE_JINDOSSITGIMGUTDANGGOLPAN(minigame) → ND_08_WRECK_MYEONGRYANGULDOLMOK(battle)
  - 4장 (Tier 4 · 곡창 호남을 지킨 보급로): ND_08_RUIN_WANDOMYODANGDOICHUNGMUGONGYUJEOK(talk) → ND_08_STATION_YEONGSANPOJOCHANGYEOKCHAM(talk) → ND_07_CITY_JEONJUJEONRAGAMYEONG(minigame)
  - 5장 (Tier 5 · 난중일기에 새긴 백성의 이름): ND_08_SCENIC_YEOSUJINNAMGWAN(talk) → ND_02_CITY_HANYANGGYEONGJO(talk)
