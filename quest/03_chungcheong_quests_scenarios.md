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
