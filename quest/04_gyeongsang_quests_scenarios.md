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