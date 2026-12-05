# 제주도(MAP_17) 퀘스트 및 시나리오 명세 (구조화 MD)

- 대상 권역: `MAP_17` (제주도)
- 검증 상태: 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

## 1. 시나리오: `sc_jeju_mandeok` ([테스트] 제주 객주 김만덕 편)
- 주인공 / 직업: `김만덕` / `cls_merchant`
- 시작 노드: `ND_17_CITY_JEJUMOKJEJUEUPSEONG`
- 초기 자금 / 소지품: `500`냥 / `{"food_rice_mal": 3, "mat_jang": 1, "bk_food_jumak": 1}`
- 시대 안내: 김만덕(1739~1812)의 실제 생애(1790년대)를 따르는 시나리오. 본편 배경(1861)과 시대가 다르며, 이 시나리오에서만 정조 대 인물이 등장한다.
- 구성: 메인 5장(14단계) + 튜토리얼 `tut_jeju`(13단계) + 연동 이벤트 8종(`ev_eulmyo_wonhaeng`, `ev_jeju_folklore_side`, `ev_jeju_gwana_commission`, `ev_jeju_boatman_recruit`, `ev_jeju_500_pot`, `ev_jeju_seolmundae`, `ev_jeju_yeongdeung`, `ev_jeju_hwangdang`)

## 2. 퀘스트 목록 (4종)
### `q_lore_n001` — 【전설】 제주 삼도동 탐라성주 옥인
- 분류 / 등급 / 최소 신분: `lore` / Tier `4` / Rank `3`
- 동선(`route`, 3노드): `["ND_17_STATION_SAMYANGCHAM", "ND_17_FORT_HWABUKJIN", "ND_17_CITY_JEJUMOKJEJUEUPSEONG"]`
- 보상(`reward`): `{"heritage_unlock": "her_n001"}`
- 개방 조건(`avail`): `{"region": "MAP_17", "heritage_unvisited": "her_n001"}`
- 도입 대사 및 선택지:
  - `npc:official:제주 목관 아전`: 삼성혈 세 신인(고을나·양을나·부을나)과 벽랑국 삼공주의 개국 전설이 깃든 탐라성주 옥인의 내력을 쫓아보시오.
  - `hero`: 삼양참과 화북진을 거쳐 제주목 성안의 옛 자취를 확인해 보겠습니다.
  - 선택지 `know`: 〔유(儒) 4〕 삼성혈 개국 설화와 탐라 통치 규범을 풀어 말한다. | req=`{"knowledge": {"yu": 4}}` | effects=`{"knowledge_xp": {"yu": 60}, "flag": "choice:q_lore_n001_intro:know"}`
  - 선택지 `pay`: 〔엽전 120냥〕 제물과 향촉을 올려 예를 갖춘다. | req=`{"money": 120}` | effects=`{"money": -120, "knowledge_xp": {"sa": 25}, "flag": "choice:q_lore_n001_intro:pay"}`
  - 선택지 `plain`: 조용히 옛 기록을 되새기며 길을 나선다. | req=`{}` | effects=`{"flag": "choice:q_lore_n001_intro:plain"}`

### `q_lore_sanbang_vein` — 【전설】 산방산의 끊어진 용맥과 호종단의 비기
- 분류 / 등급 / 최소 신분: `lore` / Tier `4` / Rank `2`
- 동선(`route`, 3노드): `["ND_17_TOWN_DAEJEONGHYEON", "ND_17_FORT_CHAGWIJIN", "ND_17_SCENIC_SEONGSANILCHULBONG"]`
- 보상(`reward`): `{"heritage_unlock": "her_107"}`
- 개방 조건(`avail`): `{"region": "MAP_17", "min_rank": 2}`
- 도입 대사 및 선택지:
  - `npc:elder:대정 촌로`: 산방산 용맥과 서남해 바닷길에 얽힌 옛 구전이 전해 내려오고 있소.
  - `hero`: 대정현과 차귀진을 거쳐 해안 지맥의 단서를 찾아보겠습니다.
  - 선택지 `seon_vein`: 〔선(仙) 3〕 선도(仙)의 눈으로 지맥의 흐름과 비기를 짚어 낸다. | req=`{"knowledge": {"seon": 3}}` | effects=`{"knowledge_xp": {"seon": 45}, "flag": "choice:q_lore_sanbang_vein:seon"}`
  - 선택지 `pay_vein`: 〔엽전 80냥〕 뱃길 안내와 구전 채록 비용을 건넨다. | req=`{"money": 80}` | effects=`{"money": -80, "knowledge_xp": {"sa": 25}, "flag": "choice:q_lore_sanbang_vein:pay"}`
  - 선택지 `plain_vein`: 구전의 내용을 수첩에 적고 길을 떠난다. | req=`{}` | effects=`{"flag": "choice:q_lore_sanbang_vein:plain"}`

### `q_lore_jeju_dragon` — 【전설】 용두암과 한라산 산신령의 옥구슬
- 분류 / 등급 / 최소 신분: `lore` / Tier `4` / Rank `3`
- 동선(`route`, 3노드): `["ND_17_CITY_JEJUMOKJEJUEUPSEONG", "ND_17_TEMPLE_GWANEUMSA", "ND_17_STUPA_HANRASANBAEKROKDAMMAAEMYEONGMUN"]`
- 보상(`reward`): `{"heritage_unlock": "her_n001"}`
- 개방 조건(`avail`): `{"region": "MAP_17", "min_rank": 3}`
- 도입 대사 및 선택지:
  - `npc:shaman:제주 심방`: 용두암 용과 용연 기우제, 그리고 한라산 산신령의 옥구슬 전설이 이어지고 있소.
  - `hero`: 관음사를 거쳐 한라산 백록담 마애명문 자취까지 올라가 보겠습니다.
  - 선택지 `know_seon`: 〔선(仙) 4〕 선(仙)의 호흡으로 산신령과 용의 기운을 풀이한다. | req=`{"knowledge": {"seon": 4}}` | effects=`{"knowledge_xp": {"seon": 60}, "flag": "choice:q_lore_jeju_dragon:seon"}`
  - 선택지 `pay_jade`: 〔엽전 120냥〕 기우제와 산행 공양 비용을 올린다. | req=`{"money": 120}` | effects=`{"money": -120, "knowledge_xp": {"sa": 30}, "flag": "choice:q_lore_jeju_dragon:pay"}`
  - 선택지 `plain_jade`: 묵묵히 한라산 오르는 길에 집중한다. | req=`{}` | effects=`{"flag": "choice:q_lore_jeju_dragon:plain"}`

### `q_rcp_her_n007` — 비전 전수: 제주 목관아지 출토 분청사기 재현품
- 분류 / 등급 / 최소 신분: `recipe` / Tier `3` / Rank `2`
- 동선(`route`, 3노드): `["ND_17_TOWN_AEWOL", "ND_17_TEMPLE_GWANEUMSA", "ND_17_CITY_JEJUMOKJEJUEUPSEONG"]`
- 보상(`reward`): `{"item": "spr_her_n007"}`
- 개방 조건(`avail`): `{"region": "MAP_17", "not_has": "spr_her_n007"}`
- 도입 대사 및 선택지:
  - `npc:merchant:제주 도공`: 제주 목관아지 출토 분청사기 재현품 비전서를 잃어버렸소. 애월과 관음사를 거쳐 되찾아 주시오.
  - `hero`: 재료와 요령을 갖추어 비전서를 복원해 보겠습니다.
  - 선택지 `know`: 〔공(工) 3〕 태토와 분장·유약 소성 순서를 짚어 낸다. | req=`{"knowledge": {"gong": 3}}` | effects=`{"knowledge_xp": {"gong": 50}, "flag": "choice:q_rcp_her_n007:know"}`
  - 선택지 `mats`: 〔재료 지참〕 참숯 ×3을 내어 가마 불을 지핀다. | req=`{"items": {"mat_charcoal": 3}}` | effects=`{"take": {"mat_charcoal": 3}, "knowledge_xp": {"gong": 65}, "flag": "choice:q_rcp_her_n007:mats"}`
  - 선택지 `pay`: 〔엽전 80냥〕 공방 복원 비용을 대어 전수받는다. | req=`{"money": 80}` | effects=`{"money": -80, "knowledge_xp": {"sang": 25}, "flag": "choice:q_rcp_her_n007:pay"}`
  - 선택지 `plain`: 곁에서 묵묵히 허드렛일을 거들며 익힌다. | req=`{}` | effects=`{"flag": "choice:q_rcp_her_n007:plain"}`

---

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

## 5. 전라도 신설 노드(3곳) 및 신규 동료(2명) 추가분
- 신설 노드 `ND_07_SCENIC_JINANMAISAN` (진안 마이산 은수사와 탑영제, `MAP_07`, pos=`[2690, 760]`): 겨울철 역고드름과 이성계의 몽금척 전설, 이갑용 처사의 돌탑 설화가 깃든 절경
- 신설 노드 `ND_07_TEMPLE_GOCHANGSEONUNSA` (고창 선운사 도솔암 마애불, `MAP_07`, pos=`[980, 1820]`): 검단선사 창건 설화와 동백숲, 도솔암 마애불 배꼽 속 비결(비기) 전설
- 신설 노드 `ND_08_SCENIC_GWANGJUMUDEUNGSAN` (광주 무등산 서석대와 입석대, `MAP_08`, pos=`[1680, 560]`): 천연기념물 주상절리 서석대·입석대와 충장공 김덕령 의병장 설화 거점
- 신규 동료 `cp_gyeonhwon` (견훤, Tier `4`, `seon`): 완산주(전주)에 도읍을 정해 후백제를 세웠으나 아들 신검에게 금산사에 유폐된 비운의 영웅. 미륵전에서 한을 풀고 호남 수호 영령으로 합류한다.
- 신규 동료 `cp_doseon` (도선국사, Tier `4`, `bul`): 영암 월출산에서 태어나 한반도 비보풍수와 산천비기를 정립한 대선사. 동행 시 은닉지('?') 탐색과 산악 지형 이동 효율을 크게 높인다.

---

# 충청도(MAP_05 충청북부 · MAP_06 충청남부) 퀘스트 및 시나리오 명세 (구조화 MD)

- 대상 권역: `MAP_05`, `MAP_06` (총 `27`건 변환 완료 — 신설 노드 5곳 + 신규 동료 2명 포함)
- 검증 상태: 모든 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

## 1. 충청도 신설 노드(5곳) 및 신규 동료(2명)
- 신설 노드 `ND_05_FORT_DANYANGONDALSANSEONG` (단양 온달산성(아단성)과 온달동굴, `MAP_05`, pos=`[2540, 480]`): 고구려 온달 장군과 평강공주의 충절 설화가 깃든 남한강 아단성 유적
- 신설 노드 `ND_05_SCENIC_JECHEONUIRIMJI` (제천 의림지와 우륵대, `MAP_05`, pos=`[2220, 210]`): 삼한 시대 저수지 의림지와 악성 우륵이 가야금을 연주하던 우륵대
- 신설 노드 `ND_05_FORT_CHEONGJUSANGDANGSANSEONG` (청주 상당산성, `MAP_05`, pos=`[1260, 1110]`): 호서 제일의 관방 산성으로 임진왜란 청주성 탈환과 연결되는 요충지
- 신설 노드 `ND_06_SHRINE_ASANHYEONCHUNGSA` (아산 현충사와 이충무공 고택, `MAP_06`, pos=`[2290, 660]`): 충무공 이순신 장군의 무과 수련 터와 백의종군 행로가 깃든 사당
- 신설 노드 `ND_06_SCENIC_BUYEONAKHWAAM` (부여 부소산성 낙화암과 고란사, `MAP_06`, pos=`[2110, 1730]`): 백제 사비성 함락 당시 삼천 궁녀의 충절 설화가 깃든 백마강 절벽과 고란사
- 신규 동료 `cp_ondal` (온달 & 평강공주, Tier `2`, `yu`): 편견을 딛고 평강공주의 지혜와 사랑으로 고구려 최고의 명장이 된 온달 장군 콤비. 단양 온달산성(아단성)을 지키며 아군을 든든히 보호한다.
- 신규 동료 `cp_joheon` (중봉 조헌, Tier `3`, `yu`): 임진왜란 때 옥천에서 의병을 일으켜 영규대사의 승병과 합세해 청주성을 탈환한 호국 유학자. 유·불 연합 호국 버프를 제공한다.

## 2. 동료 영입 연계 퀘스트 (10건)
### `q_cp_c38` — 동료 영입: 달천 철산 대장장이 (`cp_c38`)
- 권역 / 등급 / 최소 신분: `MAP_05` / Tier `1` / Rank `1`
- 동선(`route`): `["ND_05_CITY_CHEONGJUMOK", "ND_05_CITY_CHUNGJUMOK"]`
  - 선택지 `know`: 〔공(工) 2〕 참숯 불길과 담금질 물때를 정확히 맞춘다. | req=`{"knowledge": {"gong": 2}}` | effects=`{"knowledge_xp": {"gong": 25}, "flag": "choice:q_cp_c38:know"}`
  - 선택지 `pay`: 〔엽전 50냥〕 상등 달천 무쇠와 참숯 값을 대어 준다. | req=`{"money": 50}` | effects=`{"money": -50, "knowledge_xp": {"gong": 15}, "flag": "choice:q_cp_c38:pay"}`
  - 선택지 `plain`: 직접 무거운 쇠망치를 들고 풀무질을 거든다. | req=`{}` | effects=`{"flag": "choice:q_cp_c38:plain"}`

### `q_cp_c49` — 동료 영입: 단양 채석 광부 (`cp_c49`)
- 권역 / 등급 / 최소 신분: `MAP_05` / Tier `1` / Rank `1`
- 동선(`route`): `["ND_05_CITY_CHUNGJUMOK", "ND_05_TOWN_DANYANG"]`
  - 선택지 `know`: 〔공(工) 2〕 암반의 결을 읽고 튼튼한 지주목을 받친다. | req=`{"knowledge": {"gong": 2}}` | effects=`{"knowledge_xp": {"gong": 25}, "flag": "choice:q_cp_c49:know"}`
  - 선택지 `pay`: 〔엽전 40냥〕 새 쇠곡괭이와 횃불 값을 보태어 준다. | req=`{"money": 40}` | effects=`{"money": -40, "knowledge_xp": {"nong": 15}, "flag": "choice:q_cp_c49:pay"}`
  - 선택지 `plain`: 돌무더기를 나르며 묵묵히 일손을 거든다. | req=`{}` | effects=`{"flag": "choice:q_cp_c49:plain"}`

### `q_cp_c45` — 동료 영입: 한산·내포 짚신장이 (`cp_c45`)
- 권역 / 등급 / 최소 신분: `MAP_06` / Tier `1` / Rank `1`
- 동선(`route`): `["ND_06_CITY_HONGJUMOK", "ND_06_TOWN_BUYEO", "ND_06_CITY_GONGJUCHUNGCHEONGGAMYEONG"]`
  - 선택지 `know`: 〔공(工) 2〕 삼베와 왕골을 촘촘히 꼬아 내구도를 높인다. | req=`{"knowledge": {"gong": 2}}` | effects=`{"knowledge_xp": {"gong": 25}, "flag": "choice:q_cp_c45:know"}`
  - 선택지 `pay`: 〔엽전 40냥〕 상등 삼베와 왕골 재료를 사들인다. | req=`{"money": 40}` | effects=`{"money": -40, "knowledge_xp": {"sang": 15}, "flag": "choice:q_cp_c45:pay"}`
  - 선택지 `plain`: 짚을 두드리고 노끈을 꼬는 일부터 거든다. | req=`{}` | effects=`{"flag": "choice:q_cp_c45:plain"}`

### `q_cp_c17` — 동료 영입: 몽유도원도 화가 안견 (`cp_c17`)
- 권역 / 등급 / 최소 신분: `MAP_06` / Tier `2` / Rank `2`
- 동선(`route`): `["ND_06_CITY_GONGJUCHUNGCHEONGGAMYEONG", "ND_06_SCENIC_SEOSANYONGHYEONRIMAAEYEORAESAMJONSANG"]`
  - 선택지 `know`: 〔사(士) 3〕 몽유도원도의 구도와 발문 글귀를 해독해 순서를 맞춘다. | req=`{"knowledge": {"sa": 3}}` | effects=`{"knowledge_xp": {"sa": 40}, "flag": "choice:q_cp_c17:know"}`
  - 선택지 `pay`: 〔엽전 80냥〕 비단 화선지와 먹·안료 비용을 지원한다. | req=`{"money": 80}` | effects=`{"money": -80, "knowledge_xp": {"gong": 25}, "flag": "choice:q_cp_c17:pay"}`
  - 선택지 `plain`: 가야산 계곡을 수색해 흩어진 스케치 조각을 모은다. | req=`{}` | effects=`{"flag": "choice:q_cp_c17:plain"}`

### `q_cp_c61` — 동료 영입: 일월보검의 영웅 유충렬 (`cp_c61`)
- 권역 / 등급 / 최소 신분: `MAP_06` / Tier `2` / Rank `2`
- 동선(`route`): `["ND_06_CITY_HONGJUMOK", "ND_06_TOWN_CHEONAN"]`
  - 선택지 `know`: 〔선(仙) 3〕 자미원 별자리 진법과 검결의 이치를 화답한다. | req=`{"knowledge": {"seon": 3}}` | effects=`{"knowledge_xp": {"seon": 40}, "flag": "choice:q_cp_c61:know"}`
  - 선택지 `pay`: 〔엽전 80냥〕 보검 수리와 군마 마련 여비를 보탠다. | req=`{"money": 80}` | effects=`{"money": -80, "knowledge_xp": {"sa": 25}, "flag": "choice:q_cp_c61:pay"}`
  - 선택지 `plain`: 창검을 맞대어 무예 시험을 정면으로 통과한다. | req=`{}` | effects=`{"flag": "choice:q_cp_c61:plain"}`

### `q_cp_c62` — 동료 영입: 구운몽의 풍류 지략가 양소유 (`cp_c62`)
- 권역 / 등급 / 최소 신분: `MAP_05` / Tier `2` / Rank `2`
- 동선(`route`): `["ND_05_CITY_CHUNGJUMOK", "ND_05_TEMPLE_SOKRISANBEOPJUSA"]`
  - 선택지 `know`: 〔불(佛) 3〕 인간 세상의 부귀와 본성의 깨달음이 둘이 아님을 논한다. | req=`{"knowledge": {"bul": 3}}` | effects=`{"knowledge_xp": {"bul": 40}, "flag": "choice:q_cp_c62:know"}`
  - 선택지 `pay`: 〔엽전 80냥〕 법주사 팔상전 불전 공양을 올린다. | req=`{"money": 80}` | effects=`{"money": -80, "knowledge_xp": {"yu": 25}, "flag": "choice:q_cp_c62:pay"}`
  - 선택지 `plain`: 속리산 솔바람을 맞으며 시문과 거문고 가락으로 화답한다. | req=`{}` | effects=`{"flag": "choice:q_cp_c62:plain"}`

### `q_cp_c10` — 동료 영입: 천재 과학자 장영실 (`cp_c10`)
- 권역 / 등급 / 최소 신분: `MAP_05` / Tier `3` / Rank `3`
- 동선(`route`): `["ND_05_CITY_CHEONGJUMOK", "ND_05_STUPA_CHEONGJUHEUNGDEOKSAJIJIKJISIMCHEYOJEOLINPAN", "ND_02_CITY_HANYANGGYEONGJO"]`
  - 선택지 `know`: 〔공(工) 4〕 수차의 물레방아 동력과 톱니바퀴 기어비를 정확히 계산한다. | req=`{"knowledge": {"gong": 4}}` | effects=`{"knowledge_xp": {"gong": 65}, "flag": "choice:q_cp_c10:know"}`
  - 선택지 `pay`: 〔엽전 140냥〕 구리·무쇠와 정밀 공구 제작 자금을 지원한다. | req=`{"money": 140}` | effects=`{"money": -140, "knowledge_xp": {"sa": 30}, "flag": "choice:q_cp_c10:pay"}`
  - 선택지 `plain`: 밤을 새워 거푸집을 깎고 톱니를 맞추는 작업을 돕는다. | req=`{}` | effects=`{"flag": "choice:q_cp_c10:plain"}`

### `q_cp_c26` — 동료 영입: 황산벌 명장 계백 (`cp_c26`)
- 권역 / 등급 / 최소 신분: `MAP_06` / Tier `3` / Rank `3`
- 동선(`route`): `["ND_07_CITY_NAMWONDOHOBU", "ND_06_CITY_GONGJUCHUNGCHEONGGAMYEONG", "ND_06_TOWN_BUYEO"]`
  - 선택지 `know`: 〔사(史) 4〕 황산벌 4연승 전술과 백제 부흥의 역사를 엄숙히 기린다. | req=`{"knowledge": {"sa": 4}}` | effects=`{"knowledge_xp": {"sa": 65}, "flag": "choice:q_cp_c26:know"}`
  - 선택지 `pay`: 〔엽전 140냥〕 은산별신제 위령 제수와 제향 비용을 올린다. | req=`{"money": 140}` | effects=`{"money": -140, "knowledge_xp": {"yu": 35}, "flag": "choice:q_cp_c26:pay"}`
  - 선택지 `plain`: 부소산성 낙화암 앞에서 묵념하며 검의 맹세를 나눈다. | req=`{}` | effects=`{"flag": "choice:q_cp_c26:plain"}`

### `q_cp_ondal` — 동료 영입: 단양 온달산성의 온달 & 평강공주 (`cp_ondal`)
- 권역 / 등급 / 최소 신분: `MAP_05` / Tier `2` / Rank `2`
- 동선(`route`): `["ND_05_TOWN_DANYANG", "ND_05_FORT_DANYANGONDALSANSEONG", "ND_05_STUPA_DANYANGSINRAJEOKSEONGBI"]`
  - 선택지 `know`: 〔유(儒) 2〕 배움과 노력을 통해 편견을 이겨낸 뜻을 기린다. | req=`{"knowledge": {"yu": 2}}` | effects=`{"knowledge_xp": {"yu": 35}, "flag": "choice:q_cp_ondal:know"}`
  - 선택지 `pay`: 〔엽전 70냥〕 온달산성 수비군 군량과 편자 값을 보탠다. | req=`{"money": 70}` | effects=`{"money": -70, "knowledge_xp": {"sa": 20}, "flag": "choice:q_cp_ondal:pay"}`
  - 선택지 `plain`: 아단성 성벽을 함께 순찰하며 국경을 지킨다. | req=`{}` | effects=`{"flag": "choice:q_cp_ondal:plain"}`

### `q_cp_joheon` — 동료 영입: 옥천 의병장 중봉 조헌 (`cp_joheon`)
- 권역 / 등급 / 최소 신분: `MAP_05` / Tier `3` / Rank `3`
- 동선(`route`): `["ND_05_TOWN_OKCHEON", "ND_05_TOWN_BOEUN", "ND_05_FORT_CHEONGJUSANGDANGSANSEONG"]`
  - 선택지 `know`: 〔유(儒) 3〕 의병과 승병의 연합 전술과 충의 정신을 논한다. | req=`{"knowledge": {"yu": 3}}` | effects=`{"knowledge_xp": {"yu": 50}, "flag": "choice:q_cp_joheon:know"}`
  - 선택지 `pay`: 〔엽전 120냥〕 의병대 무기와 군량 조달 자금을 지원한다. | req=`{"money": 120}` | effects=`{"money": -120, "knowledge_xp": {"bul": 25}, "flag": "choice:q_cp_joheon:pay"}`
  - 선택지 `plain`: 창검을 들고 의병 행렬의 선봉에 선다. | req=`{}` | effects=`{"flag": "choice:q_cp_joheon:plain"}`

## 3. 전설 · 비전 전수 통합 퀘스트 (3건)
### `q_lore_n165` — 【전설】 남한강 삼국쟁패 — 충주 고구려비·중앙탑·단양 적성비 (통합)
- 분류 / 등급 / 최소 신분: `lore` / Tier `4` / Rank `3`
- 동선(`route`): `["ND_05_CITY_CHUNGJUMOK", "ND_05_STUPA_CHUNGJUTAPPYEONGRICHILCHEUNGSEOKTAP", "ND_05_STUPA_CHUNGJUGOGURYEOBI", "ND_05_STUPA_DANYANGSINRAJEOKSEONGBI"]`

### `q_lore_n125` — 【전설】 백제 웅진·사비 고도 — 무령왕릉 금제관식·정림사지·금동대향로 (통합)
- 분류 / 등급 / 최소 신분: `lore` / Tier `5` / Rank `3`
- 동선(`route`): `["ND_06_CITY_GONGJUCHUNGCHEONGGAMYEONG", "ND_06_TOMB_GONGJUSONGSANRIGOBUNGUN", "ND_06_STUPA_BUYEOJEONGRIMSAJIOCHEUNGSEOKTAP", "ND_06_RUIN_BUYEONEUNGSANRIBAEKJEGEUMDONGDAEHYANGRO"]`

### `q_rcp_her_121` — 비전 전수: 태안 마도 침몰선 해저 청자 복원
- 분류 / 등급 / 최소 신분: `recipe` / Tier `4` / Rank `3`
- 동선(`route`): `["ND_06_CITY_HONGJUMOK", "ND_06_TOWN_TAEAN", "ND_06_WRECK_TAEANMADOCHIMMOLSEON"]`

## 4. 충청도 설화 · 역사 · 초중등 감동 이벤트 (5건)
### `ev_chungcheong_ondal` — 단양 온달산성의 별 — 바보 온달과 평강공주 (`설화` · Tier `2`)
- 발동 조건: `{"region": "MAP_05", "rank_min": 1}` | 요약: 편견을 딛고 사랑과 노력으로 나라의 영웅이 된 온달 장군과 평강공주의 감동 설화.

### `ev_chungcheong_domi_wife` — 백제 도미 부부의 지조와 천성포의 배 (`설화` · Tier `2`)
- 발동 조건: `{"region": "MAP_06", "rank_min": 1}` | 요약: 권력의 협박 앞에서도 지혜와 사랑으로 부부의 신의를 지켜낸 《삼국사기》 열전 설화.

### `ev_chungcheong_seodong` — 마를 캐던 소년 서동, 백제 무왕이 되다 (`설화` · Tier `1`)
- 발동 조건: `{"region": "MAP_06", "rank_min": 1}` | 요약: 지혜와 용기로 신분의 벽을 넘어 백제 제30대 무왕이 된 서동(맛동)의 입지전적 설화.

### `ev_chungcheong_yisunsin_baekui` — 아산 현충사의 맹세와 백의종군 길 (`역사` · Tier `2`)
- 발동 조건: `{"region": "MAP_06", "rank_min": 2}` | 요약: 모진 고문과 어머니의 별세 속에서도 오직 나라와 백성을 위해 다시 칼을 쥔 이순신의 충효 실화.

### `ev_chungcheong_jikji` — 청주 흥덕사의 불꽃, 세계 최초 금속활자 직지 (`역사` · Tier `2`)
- 발동 조건: `{"region": "MAP_05", "rank_min": 2}` | 요약: 구텐베르크보다 78년 앞서 1377년 청주 흥덕사에서 금속활자로 간행된 《직지심체요절》의 탄생 이야기.

## 5. 충청도 독립 시나리오 (2편)
### `sc_chungcheong_ondal_star` — 단양 온달산성의 별 — 바보 온달과 평강공주의 약속 (주인공: `온달`)
  - 1장 (Tier 1 · 나무꾼과 공주의 약속): ND_05_TOWN_DANYANG(choice) → ND_05_SCENIC_JECHEONUIRIMJI(minigame)
  - 2장 (Tier 2 · 남한강의 첫 승전보): ND_05_CITY_CHUNGJUMOK(talk) → ND_05_STUPA_DANYANGSINRAJEOKSEONGBI(minigame)
  - 3장 (Tier 3 · 사냥 대회와 백성의 영웅): ND_05_STUPA_CHUNGJUGOGURYEOBI(talk) → ND_04_CITY_WONJUGANGWONGAMYEONG(talk) → ND_04_TOWN_PYEONGCHANG(battle)
  - 4장 (Tier 4 · 평양성 귀환과 어머니의 눈물): ND_05_CITY_CHEONGJUMOK(talk) → ND_02_CITY_HANYANGGYEONGJO(talk) → ND_01_CITY_GAESEONGBU(deliver)
  - 5장 (Tier 5 · 온달산성의 별이 되다): ND_05_FORT_MUNGYEONGSAEJAEJORYEONGGWAN(talk) → ND_05_FORT_DANYANGONDALSANSEONG(battle)

### `sc_chungcheong_gyebaek` — 황산벌의 맹세 — 계백과 사비성의 마지막 불꽃 (주인공: `계백`)
  - 1장 (Tier 1 · 웅진의 위기와 부소산의 결의): ND_06_TOMB_GONGJUSONGSANRIGOBUNGUN(talk) → ND_06_STUPA_BUYEOJEONGRIMSAJIOCHEUNGSEOKTAP(minigame)
  - 2장 (Tier 2 · 오천 결사대 출정): ND_06_RUIN_BUYEONEUNGSANRIBAEKJEGEUMDONGDAEHYANGRO(talk) → ND_06_TOWN_EUNJINHYEONGWANCHOKSANONSAN(battle)
  - 3장 (Tier 3 · 백제 부흥군의 불씨): ND_07_STUPA_IKSANMIREUKSAJISEOKTAP(talk) → ND_07_CITY_NAMWONDOHOBU(talk) → ND_06_SCENIC_BUYEONAKHWAAM(choice)
  - 4장 (Tier 4 · 서해 뱃길과 원군 요청): ND_06_TOWN_TAEAN(deliver) → ND_01_CITY_GANGHWAYUSUBU(talk) → ND_01_CITY_GAESEONGBU(talk)
  - 5장 (Tier 5 · 천년을 이어진 백제의 예술과 충절): ND_08_SHRINE_NAJUSINCHONRIGEUMDONGGWAN(talk) → ND_02_CITY_HANYANGGYEONGJO(minigame)

---

# 경상도(MAP_09 경상북부 · MAP_10 경상남부) 퀘스트 및 시나리오 명세 (구조화 MD)

- 대상 권역: `MAP_09`, `MAP_10` (총 `22`건 — 신설 노드 2곳 + 신규 동료 2명 포함)
- 검증 상태: 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

## 1. 경상도 신설 노드(2곳) 및 신규 동료(2명)
- 신설 노드 `ND_09_SCENIC_GYEONGJUMUNMUWANGREUNG` (경주 문무대왕릉(대왕암)과 감은사지, `MAP_09`): 문무대왕 수중릉 대왕암과 만파식적·감은사지 설화가 깃든 동해안 성지
- 신설 노드 `ND_10_SCENIC_JINJUCHOKSEOKRU` (진주성 촉석루와 의암(논개 사적), `MAP_10`): 임진왜란 진주대첩과 남강 의암에서 순국한 의기 논개의 충절이 깃든 유적
- 신규 동료 `cp_toegye` (퇴계 이황, Tier `4`, `yu`): 안동 도산서당에서 성리학과 경(敬)의 철학을 세운 대유학자. 유(儒) 지식 성장과 학문 문답에서 탁월한 지원력을 발휘한다.
- 신규 동료 `cp_kimyushin` (김유신, Tier `4`, `yu`): 김해 가야 왕족의 후예이자 신라 화랑도의 수장으로 삼국통일을 이끈 명장. 강인한 무예와 전술 지휘력을 지닌다.

## 2. 동료 영입 연계 퀘스트 (9건)
### `q_cp_c43` — 동료 영입: 영남 역졸(마부) (`cp_c43`)
- 동선(`route`): `["ND_09_CITY_ANDONGDAEDOHOBU", "ND_09_TOWN_MUNGYEONG"]`
### `q_cp_c47` — 동료 영입: 경주·안동 시골 훈장 (`cp_c47`)
- 동선(`route`): `["ND_09_CITY_GYEONGJUBU", "ND_09_CITY_ANDONGDAEDOHOBU"]`
### `q_cp_c37` — 동료 영입: 벽사 수호신 처용 (`cp_c37`)
- 동선(`route`): `["ND_10_CITY_JINJUMOK", "ND_10_TOMB_ULSANDAEGOKRIBANGUDAEAMGAKHWA"]`
### `q_cp_namsago` — 동료 영입: 풍수 지리가 남사고 (`cp_namsago`)
- 동선(`route`): `["ND_09_CITY_ANDONGDAEDOHOBU", "ND_09_CITY_GYEONGJUBU"]`
### `q_cp_c03` — 동료 영입: 목화씨를 전한 문익점 (`cp_c03`)
- 동선(`route`): `["ND_04_CITY_GANGREUNGDAEDOHOBU", "ND_10_CITY_DAEGUGYEONGSANGGAMYEONG", "ND_10_CITY_JINJUMOK"]`
### `q_cp_c31` — 동료 영입: 해동 화엄종의 의상대사 (`cp_c31`)
- 동선(`route`): `["ND_10_CITY_DAEGUGYEONGSANGGAMYEONG", "ND_09_CITY_SANGJUMOK", "ND_09_TEMPLE_BUSEOKSA"]`
### `q_cp_samyeong` — 동료 영입: 호국성승 사명대사 (`cp_samyeong`)
- 동선(`route`): `["ND_08_CITY_SUNCHEONDOHOBU", "ND_10_CITY_DAEGUGYEONGSANGGAMYEONG", "ND_10_TEMPLE_HAEINSA"]`
### `q_cp_toegye` — 동료 영입: 도산서원 퇴계 이황 (`cp_toegye`)
- 동선(`route`): `["ND_09_CITY_ANDONGDAEDOHOBU", "ND_09_SEOWON_ANDONGDOSANSEOWON"]`
### `q_cp_kimyushin` — 동료 영입: 화랑 명장 김유신 (`cp_kimyushin`)
- 동선(`route`): `["ND_09_CITY_GYEONGJUBU", "ND_10_TOMB_GIMHAESUROWANGREUNG", "ND_09_TOMB_GYEONGJUDAEREUNGWON"]`

## 3. 전설 · 비전 전수 · 이벤트 · 시나리오
- `q_lore_001` — 【전설】 경주 불국사·석굴암·다보탑 신라 불국토 (통합)
- `q_lore_013` — 【전설】 안동 도산서원과 훈민정음 해례본
- `q_rcp_tongyeong_najeon` — 비전 전수: 통영 12공방 나전칠기함
- `ev_gyeongsang_yeonorang` — 영일만의 해와 달 — 연오랑과 세오녀
- `ev_gyeongsang_manpasikjeok` — 동해의 피리 소리 — 만파식적과 문무대왕
- `ev_gyeongsang_suro_heo` — 구지가의 노래 — 김수로왕과 허황옥의 만남
- `ev_gyeongsang_jinju_nongae` — 진주성의 붉은 가락지 — 논개와 영남 의병의 약속
- `sc_gyeongsang_manpasik` — 만파식적의 울림 — 문무대왕의 호국룡과 화랑의 맹세
- `sc_gyeongsang_jinju_nongae` — 진주성의 붉은 가락지 — 논개와 영남 의병의 약속

---

# 강원도(MAP_03 강원북부 · MAP_04 강원남부) 퀘스트 및 시나리오 명세 (구조화 MD)

- 대상 권역: `MAP_03`, `MAP_04` (총 `20`건 — 신설 노드 2곳 + 신규 동료 1명 포함)
- 검증 상태: 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

## 1. 강원도 신설 노드(2곳) 및 신규 동료(1명)
- 신설 노드 `ND_04_TEMPLE_WONJUCHIAKSANSANGWONSA` (원주 치악산 상원사와 보은의 종, `MAP_04`): 은혜 갚은 꿩이 머리로 종을 세 번 울려 선비를 구했다는 감동 설화의 무대
- 신설 노드 `ND_04_TEMPLE_PYEONGCHANGSANGWONSA` (평창 오대산 상원사 동종, `MAP_04`): 현존 한국 최고(最古) 신라 동종과 세조의 문수동자 설화가 깃든 오대산 명찰
- 신규 동료 `cp_yulgok` (율곡 이이, Tier `4`, `yu`): 강릉 오죽헌에서 태어나 《격몽요결》과 개혁 사상을 남긴 대학자. 어머니 신사임당(cp_c19)과 함께 파티 학문·회복을 이끈다.

## 2. 동료 영입 연계 퀘스트 (9건)
- `q_cp_c05` — 동료 영입: 백두대간 심마니 (`cp_c05`)
- `q_cp_c40` — 동료 영입: 설악산 약초꾼 (`cp_c40`)
- `q_cp_c48` — 동료 영입: 아우라지 뗏목사공 (`cp_c48`)
- `q_cp_c50` — 동료 영입: 치악산·원주 옻칠장 (`cp_c50`)
- `q_cp_c60` — 동료 영입: 조웅전의 도술 영웅 조웅 (`cp_c60`)
- `q_cp_c19` — 동료 영입: 오죽헌 신사임당 (`cp_c19`)
- `q_cp_c12` — 동료 영입: 대동여지도 제작자 김정호 (`cp_c12`)
- `q_cp_heojun` — 동료 영입: 의성 허준 (`cp_heojun`)
- `q_cp_yulgok` — 동료 영입: 율곡 이이 (`cp_yulgok`)

## 3. 전설 · 비전 전수 · 이벤트 · 시나리오
- `q_lore_037` — 【전설】 금강산 구룡폭·유점사·관동팔경 연작 (통합)
- `q_lore_n212` — 【전설】 강릉 임영관 삼문과 오죽헌 초충도 연작 (통합)
- `q_rcp_her_112` — 비전 전수: 삼척 안택선 침몰지 해저 청자 복원
- `ev_gangwon_pheasant_bell` — 치악산 상원사의 은혜 갚은 꿩과 종소리
- `ev_gangwon_danjong_yeongwol` — 영월 청령포의 어린 임금 단종과 호장 엄흥도
- `ev_gangwon_jeongseon_arirang` — 정선 아우라지의 애달픈 뱃사공과 아라리
- `sc_gangwon_saimdang_yulgok` — 오죽헌의 묵포도와 검은 꿩 — 신사임당과 율곡 이이의 가르침
- `sc_gangwon_daedong_dongui` — 대동여지도와 동의보감 — 김정호·허준의 태백산맥 답사기

---

# 경기도·한양(MAP_01 경기북부 · MAP_02 경기남부) 퀘스트 및 시나리오 명세 (구조화 MD)

- 대상 권역: `MAP_01`, `MAP_02` (총 `18`건 — 신설 노드 2곳 + 신규 동료 1명 포함)
- 검증 상태: 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

## 1. 경기도·한양 신설 노드(2곳) 및 신규 동료(1명)
- 신설 노드 `ND_02_FORT_NAMHANHANBONG` (남한산성 수어장대와 행궁, `MAP_02`): 병자호란 항전의 상징이자 조선의 비상 임시수도 남한산성 수어장대
- 신설 노드 `ND_01_FORT_GOYANGHAENGJUSANSEONG` (고양 행주산성 권율 장군 전승지, `MAP_01`): 임진왜란 3대 대첩 중 하나인 행주대첩과 아녀자들의 치마폭 돌 나르기 설화가 깃든 산성
- 신규 동료 `cp_sejong` (세종대왕, Tier `5`, `yu`): 훈민정음 창제와 과학·예악·민생 안정을 이룬 조선의 성군. 파티 전체의 학문·명성·전술 효율을 최상위로 끌어올린다.

## 2. 동료 영입 연계 퀘스트 (8건)
- `q_cp_c42` — 동료 영입: 한양·경기도 역졸(마부) (`cp_c42`)
- `q_cp_c44` — 동료 영입: 경기·개성 목수 (`cp_c44`)
- `q_cp_c35` — 동료 영입: 천상의 도사 일지매 (`cp_c35`)
- `q_cp_c59` — 동료 영입: 도성의 기인 박씨부인 (`cp_c59`)
- `q_cp_c07` — 동료 영입: 개혁 정승 채제공 (`cp_c07`)
- `q_cp_c09` — 동료 영입: 훈민정음 창제 공신 신숙주 (`cp_c09`)
- `q_cp_parkjega` — 동료 영입: 북학파 실학자 박제가 (`cp_parkjega`)
- `q_cp_sejong` — 동료 영입: 성군 세종대왕 (`cp_sejong`)

## 3. 전설 · 비전 전수 · 이벤트 · 시나리오
- `q_lore_004` — 【전설】 수원화성과 정조의 효심 — 용주사·화성 팔달문 연작
- `q_lore_024` — 【전설】 강화유수부와 전등사·정족산사고 호국 연작
- `q_rcp_bunwon_baekja` — 비전 전수: 광주 분원 순백자 항아리 복원
- `ev_gyeonggi_namhansanseong` — 남한산성 수어장대의 겨울 밤과 백성의 항전
- `ev_gyeonggi_haengju_apron` — 행주산성의 돌비와 치마폭의 용기
- `ev_gyeonggi_hunmin_day` — 집현전 학자들과 훈민정음 창제의 비밀
- `sc_gyeonggi_sejong_hunmin` — 백성을 위한 새 글자 — 세종대왕과 훈민정음의 길

---

# 황해도(MAP_11 황해북부 · MAP_12 황해남부) 퀘스트 및 시나리오 명세 (구조화 MD)

- 대상 권역: `MAP_11`, `MAP_12` (총 `11`건 — 신설 노드 1곳 + 신규 동료 1명 포함)
- 검증 상태: 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

## 1. 황해도 신설 노드(1곳) 및 신규 동료(1명)
- 신설 노드 `ND_12_SCENIC_HAEJUGUWOLSANSAMSEONGSA` (구월산 삼성사와 단군 성소, `MAP_12`): 단군성왕이 하늘에 제사를 지낸 삼성사와 황해도 대표 명산 구월산 성소
- 신규 동료 `cp_simcheong` (효녀 심청, Tier `2`, `bul`): 눈먼 아버지 심학규의 눈을 뜨게 하려 지극한 효심을 다한 황해도 대표 설화 인물. 파티 치유와 정화 가호를 제공한다.

## 2. 동료 영입 연계 퀘스트 (4건)
- `q_cp_c52` — 동료 영입: 해주·신천 도공 (`cp_c52`)
- `q_cp_c53` — 동료 영입: 황주·해주 먹장 (`cp_c53`)
- `q_cp_c54` — 동료 영입: 봉산 탈춤 광대 (`cp_c54`)
- `q_cp_simcheong` — 동료 영입: 효녀 심청 (`cp_simcheong`)

## 3. 전설 · 비전 전수 · 이벤트 · 시나리오
- `q_lore_130` — 【전설】 구월산 단군 성소와 봉산탈춤·해상 방어 연작
- `q_rcp_haeju_meok` — 비전 전수: 해주 송연묵 비법
- `ev_hwanghae_simcheong` — 인당수의 연꽃과 효녀 심청의 귀환
- `ev_hwanghae_bongsantalk` — 봉산탈춤 마당의 풍자와 해학
- `sc_hwanghae_simcheong_filial` — 인당수에 피어난 효심 — 심청과 구월산의 축복

---

# 평안도(MAP_13 평안남부 · MAP_14 평안북부) 퀘스트 및 시나리오 명세 (구조화 MD)

- 대상 권역: `MAP_13`, `MAP_14` (총 `9`건 — 신설 노드 1곳 + 신규 동료 1명 포함)
- 검증 상태: 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

## 1. 평안도 신설 노드(1곳) 및 신규 동료(1명)
- 신설 노드 `ND_14_FORT_UIJUJEONGGUNYEONG` (의주 백마산성과 압록강 국경 방어선, `MAP_14`): 서북 국경의 관문 의주와 백마산성·외교 사신 왕래 거점
- 신규 동료 `cp_euljimundeok` (살수대첩 명장 을지문덕, Tier `4`, `yu`): 612년 살수대첩에서 수십만 대군을 물리친 고구려 최고의 지략가 겸 명장. 수계·방어·전술에서 압도적 위력을 발휘한다.

## 2. 동료 영입 연계 퀘스트 (3건)
- `q_cp_c36` — 동료 영입: 평안·서북의 퇴마사 (`cp_c36`)
- `q_cp_c14` — 동료 영입: 평양 기생·시인 계월향 (`cp_c14`)
- `q_cp_euljimundeok` — 동료 영입: 살수대첩 명장 을지문덕 (`cp_euljimundeok`)

## 3. 전설 · 비전 전수 · 이벤트 · 시나리오
- `q_lore_n326` — 【전설】 묘향산 보현사 팔만대장경 인쇄본 보관함 연작
- `q_rcp_her_138` — 비전 전수: 평양 나전·칠기 공예 복원
- `ev_pyeongan_salsu_strategy` — 살수의 물길을 연 을지문덕의 지략
- `sc_pyeongan_eulji_salsu` — 살수의 물결을 다스리다 — 을지문덕과 서북 수호의 길

---

# 함경도(MAP_15 함경남부 · MAP_16 함경북부) 퀘스트 및 시나리오 명세 (구조화 MD)

- 대상 권역: `MAP_15`, `MAP_16` (총 `8`건 — 신설 노드 1곳 + 신규 동료 1명 포함)
- 검증 상태: 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

## 1. 함경도 신설 노드(1곳) 및 신규 동료(1명)
- 신설 노드 `ND_16_FORT_HOERYEONG6JIN` (회령 6진 개척지와 두만강 변방, `MAP_16`): 세종대왕과 김종서 장군이 두만강 유역에 4군 6진을 개척한 북방 개척의 상징
- 신규 동료 `cp_kimjongseo` (북방 개척 명장 김종서, Tier `4`, `yu`): '백두산에 돌을 갈아 다놓았느냐'는 호기로운 시구를 남긴 북방 개척의 명장. 혹한과 산악 방어에서 탁월한 버프를 제공한다.

## 2. 동료 영입 연계 퀘스트 (2건)
- `q_cp_c41` — 동료 영입: 관북·함경 도공 (`cp_c41`)
- `q_cp_kimjongseo` — 동료 영입: 북방 개척 명장 김종서 (`cp_kimjongseo`)

## 3. 전설 · 비전 전수 · 이벤트 · 시나리오
- `q_lore_101` — 【전설】 백두산 천지와 용왕·단군 성조 신화
- `q_rcp_her_142` — 비전 전수: 회령·경성 전통 도자 복원
- `ev_hamgyeong_six_forts` — 백두산에 돌을 갈아 다놓았느냐 — 6진 개척과 북방 수호
- `sc_hamgyeong_kimjongseo_6jin` — 두만강에 울려 퍼진 개척의 북소리 — 김종서와 북관의 길

---

# 전국 횡단 · 해상 순환 · 포스트엔딩 통합 명세 (구조화 MD)

- 총 `15`건 (신설 노드 2곳 + 전국 시나리오 5편 + 포스트엔딩 공통 2종 + 메인 3·4장 필수 연동 6종)
- 검증 상태: 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

- `ND_04_ISLAND_ULLEUNGDOKDO` (new_node) — 울릉도와 독도(동해 수호 도서)
- `ND_02_SEOWON_HANYANGGYUJANGGAK` (new_node) — 한양 규장각과 사고 총괄 서고
- `sc_nation_joun_sea_loop` (scenario) — 삼남 조운선과 칠산바다의 물길 (김만덕 6장 진엔딩 필수 매칭 · 타 캐릭터 선택)
- `sc_nation_tongsinsa` (scenario) — 한양에서 동래 왜관까지 — 조선통신사 평화 사절단 길 (박문수 6장 진엔딩 필수 매칭 · 타 캐릭터 선택)
- `sc_nation_baekdu_halla` (scenario) — 백두산에서 한라산까지 — 한반도 오악 지맥 종주 (전우치 6장 진엔딩 필수 매칭 · 타 캐릭터 선택)
- `sc_nation_jangbogo_empire` (scenario) — 청해진의 푸른 돛 — 장보고와 동아시아 해상 교역
- `sc_nation_dokdo_anyongbok` (scenario) — 동해의 푸른 섬을 지킨 어부 — 안용복과 울릉도·독도의 약속
- `q_nat_daedong_22` (quest_edit) — 【포스트엔딩 공통 ①】 대동여지도 22첩 목판 인출 대장정
- `q_nat_samguk_treasures_boss` (quest_edit) — 【포스트엔딩 히든 ②】 삼국 보물 찾기와 천년 수호신룡 토벌
- `q_nat_jangbogo_cheonghaejin` (quest_edit) — 【김만덕 3장 필수】 청해진 해상왕 장보고의 삼각 무역로
- `q_nat_silk_cotton_road` (quest_edit) — 【김만덕 4장 필수】 팔도 직물 교역로
- `q_nat_1861_peasant_voices` (quest_edit) — 【박문수 3장 필수】 삼남의 아우성 — 민생 조사와 암행 출두
- `q_nat_gyujanggak_books` (quest_edit) — 【박문수 4장 필수】 규장각 사고와 팔도 고문서 수집
- `q_nat_three_battles` (quest_edit) — 【전우치 3장 필수】 구국의 불꽃 — 호국 성지 순례
- `q_nat_five_peaks_shrine` (quest_edit) — 【전우치 4장 필수】 한반도 오악 산신령 진혼과 지맥 봉인

---

# 주인공 전용 시나리오 3종 (1~6장 확장 및 진엔딩 목표 명세)

## `sc_jeju_mandeok_extended` — 김만덕 (`cls_merchant`)
- 시작 거점: `ND_17_CITY_JEJUMOKJEJUEUPSEONG`
- 3·4장 필수 전국 퀘스트: `["q_nat_jangbogo_cheonghaejin", "q_nat_silk_cotton_road"]`
- 6장 매칭 전국 시나리오: `sc_nation_joun_sea_loop`
- 진엔딩 달성 목표: 엽전 15,000냥 축적 + 팔도 5권역 교역 + 제주목 3단계 도시 발전 + 삼남 조운선 완주

## `sc_gyeonggi_parkmunsu_extended` — 박문수 (`cls_eosa`)
- 시작 거점: `ND_02_CITY_SUWONHWASEONG`
- 3·4장 필수 전국 퀘스트: `["q_nat_1861_peasant_voices", "q_nat_gyujanggak_books"]`
- 6장 매칭 전국 시나리오: `sc_nation_tongsinsa`
- 진엔딩 달성 목표: 유산 45종 기증 + 4개 도 명성 5단계 + 유·사 지식 각 5 + 조선통신사 평화 사절단 완주

## `sc_gyeongju_jeonuchi_extended` — 전우치 (`cls_dosa`)
- 시작 거점: `ND_09_CITY_GYEONGJUBU`
- 3·4장 필수 전국 퀘스트: `["q_nat_three_battles", "q_nat_five_peaks_shrine"]`
- 6장 매칭 전국 시나리오: `sc_nation_baekdu_halla`
- 진엔딩 달성 목표: 전국 6대 보스 토벌 + 오악·한라 지맥 100% 활성화 + 전설 무구 4종 수집 + 백두~한라 지맥종주 완주

---

# 잔여 퀘스트 통합 명세 (한국 설화·민담·야사 30선 + 특산물·상점·의약·조리)

- 총 `33`건 (설화·민담·야사 30선 + 특산 무역 2종 + 도시 상점 입문 생활 1종)
- 검증 상태: 노드 ID 및 `route`/`steps` 길이 정합성 확인 완료 (`errors: 0`)

- `q_folk_ureong_gaksi` (`MAP_02` · `folktale_30`) — 논두렁의 비밀 — 우렁각시와 착한 총각
- `q_folk_gold_axe` (`MAP_03` · `folktale_30`) — 산신령의 연못 — 금도끼 은도끼와 정직한 나무꾼
- `q_folk_patjuk_grandma` (`MAP_05` · `folktale_30`) — 동짓날 밤의 팥죽 할멈과 호랑이
- `q_folk_banggui_daughter` (`MAP_05` · `folktale_30`) — 천하장사 방귀쟁이 며느리와 무쇠 절구통
- `q_folk_hwanghui_ox` (`MAP_01` · `folktale_30`) — 누렁소와 검정소 — 명재상 황희 정승의 지혜
- `q_folk_hanseokbong` (`MAP_01` · `folktale_30`) — 불을 끄고 떡을 썰어라 — 명필 한석봉과 어머니
- `q_folk_jine_toad` (`MAP_06` · `folktale_30`) — 지네장터의 보은 두꺼비와 처녀
- `q_folk_dallaegang` (`MAP_05` · `folktale_30`) — 충주 달래강의 애달픈 남매 전설
- `q_folk_seonnyeo_namhae` (`MAP_10` · `folktale_30`) — 남해 금산 보리암의 원효대사와 해수관음
- `q_folk_silla_judge` (`MAP_09` · `folktale_30`) — 영일 냉수리 신라비의 재산 판결 야사
- `q_folk_yecheon_wheel` (`MAP_09` · `folktale_30`) — 돌리면 복이 오는 경전 — 예천 용문사 윤장대
- `q_folk_sungnyemun_fire` (`MAP_02` · `folktale_30`) — 숭례문 세로 현판과 관악산 불기운
- `q_folk_eulmil_fairy` (`MAP_13` · `folktale_30`) — 평양 을밀대의 선녀와 시인들의 풍류
- `q_folk_chilbosan_gem` (`MAP_16` · `folktale_30`) — 함경도 칠보산의 일곱 가지 보물과 효자
- `q_folk_15_ureong_deep` (`MAP_02` · `folktale_30`) — 연못 속 우렁이 각시와 남한강 잉어 전설
- `q_folk_16_gold_axe_spring` (`MAP_03` · `folktale_30`) — 온천과 계곡의 정직한 쇠도끼 — 설악·인제 기행
- `q_folk_17_patjuk_sejong` (`MAP_05` · `folktale_30`) — 동지 팥죽과 삭풍 구휼 — 속리산·청주
- `q_folk_18_hwanghui_cheongju` (`MAP_01` · `folktale_30`) — 황희 정승의 청렴과 백성의 지혜 — 반구정·개성
- `q_folk_19_hanseokbong_ink` (`MAP_01` · `folktale_30`) — 어둠 속에서 피어난 명필 — 한석봉과 해주 먹의 인연
- `q_folk_20_sudeok_toad_heal` (`MAP_06` · `folktale_30`) — 수덕사 약초와 보은 두꺼비의 치유 이야기
- `q_folk_21_boriam_sejong` (`MAP_10` · `folktale_30`) — 금산 보리암의 기도와 남해 수호
- `q_folk_22_silla_law_stone` (`MAP_09` · `folktale_30`) — 신라 비석에 새긴 약속 — 중성리·냉수리 신라비 탐구
- `q_folk_23_sungnyemun_guardian` (`MAP_02` · `folktale_30`) — 한양 도성의 수호신 — 숭례문과 종묘 정전의 예악
- `q_folk_24_chilbosan_filial` (`MAP_16` · `folktale_30`) — 칠보산의 효자와 만덕산의 산신 — 북관 효행담
- `q_folk_25_fairy_woodcutter` (`MAP_03` · `folktale_30`) — 선녀와 나무꾼 — 하늘과 땅을 잇는 날개옷 이야기
- `q_folk_26_rabbit_liver` (`MAP_08` · `folktale_30`) — 용궁에서 온 별주부 — 지혜와 의리의 토끼와 자라
- `q_folk_27_heungbu_gourd_seed` (`MAP_07` · `folktale_30`) — 제비가 물어 온 박씨 — 흥부와 놀부의 따뜻한 화해
- `q_folk_28_tiger_dried_persimmon` (`MAP_09` · `folktale_30`) — 산군 호랑이도 벌벌 떤 '곶감'의 비밀
- `q_folk_29_son_sun_burial` (`MAP_09` · `folktale_30`) — 신라 효자 손순과 돌종(石鍾)의 기적
- `q_folk_30_baekje_jeongnim_monk` (`MAP_06` · `folktale_30`) — 정림사지 오층석탑과 백제 석공의 밤하늘
- `q_trd_pyeongyang_nokdu` (`MAP_13` · `specialty_trade`) — 특산 무역: 평양 녹두 진상 및 빈대떡 연계
- `q_trd_namhae_yuja_waegwan` (`MAP_10` · `specialty_trade`) — 특산 무역: 남해 유자와 동래 왜관 교역품
- `q_intro_books_med_food` (`NATIONAL` · `shop_intro_lifestyle`) — 도시 상점 입문: 조리서·의약서·지게 수선 생활 퀘스트