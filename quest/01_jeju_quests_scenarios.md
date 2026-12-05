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
