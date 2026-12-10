# 대동여지도(Daedong Yeojido) — Google Flow & Antigravity 영상·일러스트·효과음 제작 마스터 가이드

- **연동 데이터 버전:** `DAEDONG_GAME_MASTER_UNIFIED_V12.json` (`2026.12.07_unified_v12_sesi_clusters_nocomic_sfx`)
- **타깃 연령층:** 초등학생 고학년(4~6학년) 이상
- **영상 제작 환경:** Google AI Pro 구독형 **Google Flow** (Veo 3.1 Lite / Omni Flash 1.2 기반, 월 1,000크레딧 × 3개월 로드맵)
- **에셋 확장 목적:** 본 문서를 Antigravity에 전달하여 ① Flow 입력용 기준 일러스트(Ingredients) 생성, ② 각 컷별 추천 효과음(SFX) 및 앰비언트 사운드 매칭, ③ 3개월 단위 영상 제작 파이프라인 실행에 활용합니다.

---

## 1. 공통 아트 디렉션 및 연출 원칙 (Antigravity 전달용 핵심 규칙)

1. **통일 화풍 (Style Anchor):**
   - `Warm Korean traditional ink-and-watercolor animation style, storybook aesthetic, soft natural lighting, gentle brushstroke textures, rich cultural heritage details, studio Ghibli-inspired emotional warmth, 16:9 cinematic aspect ratio`
2. **초등 고학년 감성 서사 및 역사·설화 준수:**
   - 과도하게 폭력적이거나 공포스러운 연출 대신 **따뜻한 희망, 작은 선의, 평화로운 일상의 회복, 감동적인 여운**을 강조합니다.
   - **전설 퀘스트 및 유물 컷(`person_depicted: false`)**: 유산과 자연의 숭고함을 살리기 위해 **인물을 등장시키지 않고** 건축물·유물·자연광·바람의 움직임만 담습니다.
3. **일관성 유지 워크플로우 (`Ingredients to Video`):**
   - 먼저 Antigravity에서 주인공 3인(김만덕·박문수·전우치)의 **기준 레퍼런스 일러스트(정면·반측면)**를 확정한 뒤, Google Flow의 `Ingredients` 탭에 등록하여 모든 컷에서 복장과 얼굴이 유지되도록 생성합니다.
4. **오디오 및 효과음(SFX) 연동:**
   - Flow 영상은 무음(Silent) 또는 기본 환경음으로 생성 후, 게임 엔진에서 V12 규격의 효과음(`se_illust_chime_soft`, `se_illust_warm_swell`, `se_wind_chime`, `se_paper_rustle`, `se_drum_soft` 등)을 입혀 용량과 연출 퀄리티를 최적화합니다.

---

## 2. 3개월 분할 제작 로드맵 (월 1,000크레딧 기준)

| 주차/월 | 제작 목표 | 포함 항목 | 권장 길이 & 수량 |
| :--- | :--- | :--- | :--- |
| **1개월 차** | **게임 코어 & 첫인상 완성** | ① 게임 공통 인트로 (3컷 연결)<br>② 메인 타이틀 & 로딩 배경 루프<br>③ 주인공 3인 캐릭터 선택(Select) 모션 | 24초(3컷)<br>8초 × 2편<br>6초 × 3편 |
| **2개월 차** | **서사의 클라이맥스 & 진엔딩** | ① 주인공 3인 진엔딩 컷신 (김만덕·박문수·전우치)<br>② 에필로그 '말없이 건네지는 감사' 소품 클립<br>③ 3등급 이상 국보·전설 유물 컷신 (인물 없음) | 16초(2컷) × 3편<br>8초 × 2편<br>6~8초 × 5편 |
| **3개월 차** | **월드 디테일 & 세시풍속 확장** | ① 팔도 주요 권역 진입 풍경 컷신<br>② 대표 세시풍속 명절 이벤트 연출 (인물 없음)<br>③ 1~2개월 차 아쉬운 컷 리테이크(재생성) | 6초 × 6~8편<br>6초 × 4편<br>여유 크레딧 활용 |

---

## 3. [1개월 차] 게임 공통 인트로 & 타이틀·캐릭터 선택 상세 가이드

### 3-1. 게임 공통 인트로 (총 24초 / Flow Scenebuilder 3컷 연결)

* **필요 기준 일러스트 (Ingredients):**
  1. `ref_intro_map_desk`: 촛불 켜진 조선 시대 나무 책상 위 《대동여지도》 목판과 붓·벼루 일러스트
  2. `ref_intro_baekdu_landscape`: 아침 안개가 걷히는 백두대간 산맥과 팔도 강산 전경 일러스트
  3. `ref_intro_three_heroes`: 언덕 위에서 각자의 길(바다·도성·산맥)을 바라보는 김만덕·박문수·전우치 3인 실루엣 일러스트

| 컷 번호 | 길이 | 구도 및 카메라 무빙 | Google Flow 영문 프롬프트 | 추천 SFX & BGM 큐 |
| :--- | :--- | :--- | :--- | :--- |
| **Cut 1** (지도 펼쳐짐) | 8초 | 탑다운에서 45도 기울어지는 `Slow tilt-down & push-in` | `Warm candlelight flickering over an ancient wooden desk in Joseon Korea, a traditional woodblock map Daedong Yeojido unrolling slowly, black ink lines glowing softly and tracing mountain ranges and rivers across the Korean peninsula, floating golden dust motes, warm watercolor animation style` | BGM: `bgm_story_epic_warm` 시작<br>SFX: `se_paper_rustle` → `se_illust_chime_soft` |
| **Cut 2** (팔도 강산) | 8초 | 구름을 가르며 전진하는 `Aerial sweeping crane shot` | `Breathtaking aerial view sweeping over misty Korean mountains, winding rivers, peaceful thatched-roof villages, and a bustling coastal harbor at dawn, warm golden morning sunlight breaking through clouds, gentle breeze moving pine trees and waves, Korean watercolor animation style` | SFX: `se_wind_chime` + 잔잔한 바람·물결 앰비언스 |
| **Cut 3** (세 주인공 출정) | 8초 | 등 뒤에서 넓게 잡는 `Wide back-shot to gentle pan` | `Three Joseon travelers standing on a grassy hill overlooking the vast land at sunrise: a kind female merchant looking toward the sea, a dignified royal inspector facing the capital path, and a playful Taoist scholar with a fan gazing at high peaks, robes fluttering gently in morning wind, inspiring watercolor animation style` | SFX: `se_illust_warm_swell` + `se_drum_soft` |

---

### 3-2. 메인 타이틀 배경 루프 & 캐릭터 선택 모션

| 구분 | ID | 구도 & 길이 | Google Flow 영문 프롬프트 | 추천 SFX |
| :--- | :--- | :--- | :--- | :--- |
| **타이틀 루프 1** | `vid_title_daedong_mountain` | 고정 앵글 + 미세 구름 이동 (`Static wide shot, seamless loop`, 8초) | `Serene panoramic view of Baekdudaegan mountain peaks in Korea under a clear sky with drifting white clouds, distant traditional pavilion, soft sunlight shifting gently, peaceful watercolor animation background loop, no characters` | `se_wind_chime` (은은한 풍경 소리 루프) |
| **타이틀 루프 2** | `vid_title_candle_map` | 근접 고정 앵글 (`Close-up static shot, seamless loop`, 8초) | `Cozy wooden study table at night, warm candle flame swaying gently beside an open Joseon map scroll, inkstone, and brass compass yundo, soft shadows dancing on hanji paper window, peaceful watercolor animation loop` | `se_paper_rustle` (미세한 종이·촛불 앰비언스) |
| **캐릭터 선택 1** (김만덕) | `vid_select_mandeok` | 상반신 바스트샷 (`Medium close-up`, 6초 루프) | `Gentle portrait animation of Joseon female merchant Kim Man-deok in neat traditional hanbok at a sunny harbor pier, warm trustworthy smile, hair ribbon and silk skirt swaying softly in sea breeze, wooden ships blurred in background, Korean watercolor animation` | `se_abacus_click` + `se_illust_chime_soft` |
| **캐릭터 선택 2** (박문수) | `vid_select_parkmunsu` | 상반신 바스트샷 (`Medium close-up`, 6초 루프) | `Gentle portrait animation of Joseon royal secret inspector Park Mun-su wearing a traditional gat hat and scholar robe, holding a royal map scroll, warm and upright expression, soft breeze moving robe ties, Korean watercolor animation` | `se_paper_rustle` + `se_illust_chime_soft` |
| **캐릭터 선택 3** (전우치) | `vid_select_jeonwoochi` | 상반신 바스트샷 (`Medium close-up`, 6초 루프) | `Gentle portrait animation of playful Joseon Taoist magician Jeon Woo-chi wearing a slightly tilted gat hat and flowing blue-white robe, holding a folding fan, cheerful confident wink and smile, swirling wind petals around him, Korean watercolor animation` | `se_wind_chime` + `se_illust_soft_tap` |

---

## 4. [2개월 차] 주인공별 진엔딩 컷신 & 에필로그·전설 유물 가이드

### 4-1. 주인공 3인 진엔딩 컷신 (각 16초 / 2컷 연결 권장)

1. **상인 김만덕 진엔딩 (`sc_nation_joun_sea_loop` · 탐라 도회지 대번영 완공)**
   - **연동 일러스트 ID:** `ill_nat_joun_ending`
   - **감성 핵심:** 굶주림을 이겨 내고 웃음꽃이 핀 제주 포구 아침, 작은 밥 한 그릇과 연대가 만든 희망
   - **Cut A (8초, 부두와 마을 사람들):** `Warm golden sunrise over Jeju harbor in Joseon Korea, wooden grain ships docked safely at a bustling pier, joyful villagers, elders, and children waving and smiling warmly, soft sea waves sparkling in morning light, Korean watercolor animation style, gentle pan across the harbor`
   - **Cut B (8초, 김만덕의 미소 클로즈업):** `Medium close-up of merchant Kim Man-deok standing on the Jeju pier looking out at the sunlit ocean with deep warmth and tears of joy in her eyes, soft sea breeze fluttering her hanbok, warm glowing atmosphere, slow push-in, Korean watercolor animation style`
   - **추천 SFX:** `se_chime` → `se_drum_soft` → `se_illust_warm_swell`

2. **어사 박문수 진엔딩 (`sc_nation_tongsinsa` · 어사대부 제수와 왕의 신임)**
   - **연동 일러스트 ID:** `ill_nat_tongsinsa_ending`
   - **감성 핵심:** 칼 대신 진심과 예의로 평화를 지킨 걸음, 맑은 하늘 아래 미소 짓는 한양 경조 백성들
   - **Cut A (8초, 한양 경조 평화 행렬):** `Bright clear blue sky over Hanyang palace courtyard and wide street in Joseon Korea, peaceful diplomatic envoys returning home, townspeople smiling and greeting them warmly, cherry blossom petals drifting gently in the breeze, Korean watercolor animation style, sweeping wide shot`
   - **Cut B (8초, 박문수의 다짐):** `Medium close-up of royal inspector Park Mun-su looking up at the clear sky over Hanyang with a serene, proud smile, holding a peace scroll gently, warm sunlight illuminating his face, slow tilt-up, Korean watercolor animation style`
   - **추천 SFX:** `se_paper_rustle` → `se_chime` → `se_illust_chime_soft`

3. **도사 전우치 진엔딩 (`sc_nation_baekdu_halla` · 팔도 진인의 봉인 완성)**
   - **연동 일러스트 ID:** `ill_nat_baekdu_halla_ending`
   - **감성 핵심:** 백두에서 한라까지 이어진 지맥과 평온한 일상을 되찾은 한반도 산하
   - **Cut A (8초, 백두에서 한라까지 지맥의 빛):** `Majestic view of Hallasan Baengnokdam crater lake and Korean mountain ridges bathed in pure morning sunlight, soft golden aura of peace settling over green valleys and distant villages, clouds parting gently, Korean watercolor animation style, wide aerial shot`
   - **Cut B (8초, 전우치의 자유로운 작별 미소):** `Medium shot of Taoist scholar Jeon Woo-chi standing on a breezy mountain ridge, adjusting his tilted gat hat with a warm, carefree smile, waving gently toward the villages below as his robe flutters in the wind, Korean watercolor animation style, slow crane-up`
   - **추천 SFX:** `se_wind_chime` → `se_chime` → `se_illust_warm_swell`

---

### 4-2. 에필로그 '말없이 건네지는 감사' 소품 클립 (각 8초, 인물 없음)

> **연출 의도:** V12의 핵심 감성인 *"구해진 아이의 편지·소품·흔적"*을 엔딩 스태프롤이나 챕터 마무리 배경으로 활용합니다. **인물이 직접 나오지 않고 소품과 햇살·바람만 움직입니다.**

| 소품 클립 ID | 연동 소품 (`unspoken_thanks_prop`) | Google Flow 영문 프롬프트 | 추천 SFX |
| :--- | :--- | :--- | :--- |
| `vid_epilogue_letter` | 구해진 아이의 삐뚤빼뚤한 닥종이 편지 (`prop_reg_jeju_mandeok_letter`) | `Close-up static shot of a small folded Korean hanji paper letter weighted down by a smooth seaside pebble on wooden steps at dawn, gentle morning breeze fluttering the paper corner, warm sunlight and soft shadows, emotional storybook watercolor animation, no people` | `se_paper_rustle` + `se_illust_chime_soft` |
| `vid_epilogue_seeds` | 노란 짚끈으로 묶은 볍씨 주머니 & 들꽃 (`prop_nat_joun_rice_charm`) | `Close-up shot of a small woven hemp seed pouch tied with yellow straw string resting on a sunlit stone wall beside a blooming wildflower, gentle wind swaying the flower, warm golden hour glow, emotional Korean watercolor animation, no people` | `se_wind_chime` + `se_illust_warm_swell` |

---

### 4-3. 국보급 전설·유물 컷신 5선 (각 6~8초, `person_depicted: false`)

| 클립 ID | 대상 유산 (V12 연동) | Google Flow 영문 프롬프트 (인물 제외 엄수) | 추천 SFX |
| :--- | :--- | :--- | :--- |
| `vid_leg_seokguram` | 경주 석굴암 & 토함산 아침빛 | `Interior of ancient stone grotto Seokguram in Gyeongju at sunrise, warm golden morning sunbeam slowly illuminating the serene stone Buddha statue, dust motes floating in tranquil light, Korean watercolor animation, slow push-in, no people` | `se_chime` + 깊은 산사 종소리 잔향 |
| `vid_leg_incense` | 부여 능산리 백제 금동대향로 | `Close-up of the intricate Baekje Gilt-bronze Incense Burner on a dark wooden table, delicate wisps of fragrant white incense smoke rising and curling slowly in soft lantern light, serene atmosphere, Korean watercolor animation, no people` | `se_illust_chime_soft` + 은은한 바람 소리 |
| `vid_leg_mireuksa` | 익산 미륵사지 석탑 | `Majestic ancient stone pagoda at Mireuksaji temple site in Iksan standing tall against a vast sunset sky, drifting clouds and tall grass swaying gently in the evening breeze, Korean watercolor animation, slow tilt-up, no people` | `se_wind_chime` + `se_drum_soft` |
| `vid_leg_hwaseong` | 수원화성 화홍문 & 방화수류정 | `Picturesque Hwahongmun water gate and Banghwasuryujeong pavilion of Suwon Hwaseong Fortress reflected in a calm willow-lined pond, water ripples and willow branches swaying in gentle spring breeze, Korean watercolor animation, no people` | 잔잔한 물결 소리 + `se_chime` |
| `vid_leg_baekdu` | 백두산 천지 새벽 물결 | `Breathtaking panoramic view of Baekdusan Cheonji crater lake surrounded by rugged peaks at dawn, crystal clear blue water rippling softly under golden sunrise clouds, Korean watercolor animation, slow aerial pan, no people` | `se_wind_chime` + `se_illust_warm_swell` |

---

## 5. [3개월 차] 권역 진입 풍경 & 세시풍속 대표 연출 가이드

### 5-1. 주요 권역 진입 테마 풍경 (각 6초, 짧은 전환 컷신)

- **한양 경조 (`MAP_02`):** `Wide shot of traditional Korean palace roofs and bustling Hanyang market street in soft morning sunlight, banners fluttering gently, Korean watercolor animation` (SFX: `se_footstep_light` + `se_chime`)
- **강원·금강산 (`MAP_03/04`):** `Scenic view of Geumgangsan waterfall cascading into a clear emerald pool surrounded by autumn maple and pine trees, mist rising softly, Korean watercolor animation` (SFX: 물보라 소리 + `se_wind_chime`)
- **전라·호남평야 (`MAP_07/08`):** `Golden rice paddies swaying like waves in the autumn breeze in Honam plain, distant traditional pavilion and white herons flying across a warm sky, Korean watercolor animation` (SFX: `se_wind_chime` + `se_illust_chime_soft`)
- **경상·동해 (`MAP_09/10`):** `Sunrise over the East Sea waves crashing gently against Daewangam rocky islets in Gyeongju, warm orange sky reflecting on water, Korean watercolor animation` (SFX: 파도 소리 + `se_chime`)
- **탐라·제주 (`MAP_17`):** `Traditional Jeju basalt stone walls, blooming yellow canola flowers, and green tangerine orchards under a bright blue coastal sky with Hallasan in the background, Korean watercolor animation` (SFX: `se_wind_chime` + `se_illust_soft_tap`)

### 5-2. 세시풍속 명절 클립 4선 (각 6초, `person_depicted: false`)

| 세시풍속 | 클립 ID | Google Flow 영문 프롬프트 (인물 제외) | 추천 SFX |
| :--- | :--- | :--- | :--- |
| **정월 대보름** (달맞이·쥐불놀이) | `vid_sesi_daeboreum` | `Luminous full moon rising over a peaceful Korean village hill at night, traditional pine torches glowing warmly along rice paddy ridges, soft moonlight on tiled roofs, Korean watercolor animation, no people` | `se_drum_soft` + 밤벌레·바람 소리 |
| **단오** (창포물·그네터) | `vid_sesi_dano` | `Empty wooden swing hanging from a giant lush zelkova tree in a sunlit Korean village meadow during Dano festival, gentle summer breeze swaying the ropes and wildflowers, Korean watercolor animation, no people` | `se_wind_chime` + 나뭇잎 흔들리는 소리 |
| **한가위** (송편·보름달) | `vid_sesi_chuseok` | `Traditional Korean wooden veranda at dusk with a bamboo basket of freshly steamed songpyeon rice cakes on pine needles under a bright harvest moon, warm lantern glow, Korean watercolor animation, no people` | `se_illust_chime_soft` |
| **동지** (팥죽 가마솥) | `vid_sesi_dongji` | `Warm steam rising from a traditional iron cauldron of red bean porridge patjuk in a snowy Korean courtyard at twilight, cozy warm light shining through hanji paper doors, Korean watercolor animation, no people` | 장작 타는 소리 + `se_illust_warm_swell` |

---

## 6. Antigravity 전달용 작업 요청 체크리스트

Antigravity에 본 문서를 전달하실 때 아래 3가지를 함께 요청하시면 바로 제작 파이프라인을 가동할 수 있습니다.

1. **기준 일러스트(Ingredients) 우선 생성:**
   - 3-1절의 인트로 기준 일러스트 3종(`ref_intro_map_desk`, `ref_intro_baekdu_landscape`, `ref_intro_three_heroes`)과 주인공 3인(김만덕·박문수·전우치)의 고정 캐릭터 시트 이미지를 먼저 생성해 주세요.
2. **효과음(SFX) 및 루프 오디오 패키징:**
   - 본 가이드의 `추천 SFX & BGM 큐` 항목에 맞춰 게임에 바로 삽입할 수 있는 OGG/WAV 효과음 파일 리스트와 재생 타이밍(초 단위 큐시트)을 매칭해 주세요.
3. **월별 크레딧 점검표 출력:**
   - 1개월 차 → 2개월 차 → 3개월 차 순서대로 Flow 생성 결과를 검수하고, 각 영상 파일명(`vid_*.mp4`)을 `DAEDONG_GAME_MASTER_UNIFIED_V12.json`의 시나리오·유산 노드에 매핑하는 JSON 패치 테이블을 함께 작성해 주세요.
