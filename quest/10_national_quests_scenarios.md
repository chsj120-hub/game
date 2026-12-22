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