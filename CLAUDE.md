# koreanmap 협업 규칙 (Claude · Antigravity 공용)

## 1. 세션 시작 시 필수 확인
1. 작업 전 반드시 [`docs/작업_핸드오프.md`](docs/작업_핸드오프.md)와 [`docs/기획서_v3.md`](docs/기획서_v3.md)를 먼저 읽고 현재 Phase 및 미커밋 파일 현황을 확인한다.
2. `git status`에 다른 에이전트의 미커밋 파일이 있으면 **수정하거나 되돌리지 않는다**.
3. **AI 역할 분담:** [`docs/AI_역할분담_지침.md`](docs/AI_역할분담_지침.md)를 따른다. Claude=코드·데이터 최종 반영·점검, Gemini(=Antigravity)=시나리오·대사·고증·자료 검색·점검, ChatGPT=그림·코드 2차 리뷰. 긴 글은 파일로 받는다.
4. **그림 작업:** [`docs/아트_지침.md`](docs/아트_지침.md)를 따른다. 기준은 ChatGPT·Gemini 그림이다. ComfyUI 결과는 쓰기 전에 사용자에게 묻는다. 새 그림은 사용자가 보고 고른 뒤 넣는다. 빠진 장면 그림을 ChatGPT로 그려 넣는 일은 사용자가 허락했다(2026-12-25): `tools/art/review_art_jobs.json`(주문) → `review_art_gen.py`(그리기, 한도가 차면 멈추고 다시 부르면 이어 감) → 한 장씩 보고 → `review_art_install.py`(넣기) → `review_art_link.py`(이야기에 연결).
5. **할 일 목록은 한 곳뿐이다:** 핸드오프 §5의 "남은 할 일". 일을 마치면 거기서 지우고 로그에 적는다. 할 일로 올리기 전에 데이터와 파일을 열어 이미 끝난 일인지 확인한다.

## 2. 확정된 핵심 규칙·스키마
- **저장 규칙:** 대도시·촌락·역참 구분 없이 `jumak` 시설이 있는 모든 거점 내부에서 저장 가능(`00_overview.json` `save.city_inn_only: false, any_inn: true`).
- **세이브 버전:** `GameState.SAVE_VERSION = 3` (`serialize_state`/`deserialize_state` 경유).
- **적 등장 규칙:** 노상 조우 편성은 [`docs/적_등장_규칙.md`](docs/적_등장_규칙.md)를 따른다(정예 6~8전마다 1회, 같은 원종·역속성 연속 억제).
- **대사 작성 지침:** 퀘스트·시나리오·이벤트 대사는 [`docs/대사_작성_지침.md`](docs/대사_작성_지침.md)의 확장 줄 스키마(`emotion`·`reaction`·`illust`·`scene_desc`, 상황별 `minigame_dialogue`·`battle_dialogue`·`deliver_dialogue`)와 화자별 어조·일러스트 선별 기준을 따른다. 런타임 검사 `tests/dialogue_schema_test.gd`.
- **대화 표정 규격:** 화자 문자열 뒤에 `@표정` 사용 (`hero@joy`, `npc:guide:복순@cheer`, `cp_c08@serious`). `DialogueSystem.split_who()`가 파싱하며 미존재 시 기본 초상으로 폴백.
- **오디오 카탈로그:** `data/28_audio.json` + `default_bus_layout.tres` + `AudioManager.gd`. 효과음은 `plinkfx`(총 57종 임포트 완료, V12 `se_illust_*` 8종 전용 `.ogg` 포함), 국악 BGM은 Suno 12곡이 들어 있다. BGM 자리는 30개이고 18개는 음원이 없어 대체 곡이 나온다(정상).
- **데이터 단일 진실(Option A):** `data/*.json`(36개)이 유일한 원본이다. `data/` 직접 수정이 허용되며, 수정 후 반드시 `python tools/validate_data.py`와 `bash tools/run_checks.sh` 검증을 통과해야 한다.
- **`data/`를 덮어쓰는 옛 생성기는 돌리지 않는다:** `build_world.py` · `gen_story.py` · `gen_systematic.py` · `gen_affixes.py` · `gen_bosses.py` · `gen_daily.py`(반영 옵션) · `overrides.py set/unset/apply` · `economy_sim.py --write`. 직접 고친 값이 사라질 수 있다. `data_src/`의 overrides·story·scenarios·world_table 은 옛 기록이며 게임에 자동 반영되지 않는다.
- **직접 편집 도구(Option A 복구):** `docs/대화_서사.xlsx` 수정 반영은 `python tools/story_tool.py import [--check]`, 신규 시나리오 1편 추가는 `python tools/scenario_tool.py add <파일> [--check]`를 사용한다(단, `data_src/scenarios/` 옛 원본에 `--replace` 실행 시 최신 `data/` 대사가 덮어씌워지므로 주의).
- **신규 데이터 시트(`25~34`):** 수동/전용 시트이며 `tools/validate_data.py`에서 함께 검증한다.
- **데이터 파이프라인(`run_pipeline.py`):** 데이터 검증·밸런스/이동/교역 시뮬·에셋 매니페스트·엑셀/대본 내보내기(`validate_data`, `balance_sim`, `travel_sim`, `trade_sim`, `gen_asset_manifest`, `export_xlsx`, `story_tool export`, `report_heritage450`, 선택 `--terrain`)를 실행한다. 완료된 1회성 마이그레이션(`phase_*.py`, `import_*.py`, 구 `db15/`)은 `tools/archive/`에 보관한다.
- **에셋 관리:** `assets/`는 Git에서 빼고 Google Drive 백업으로 관리한다(링크는 핸드오프 2026-12-13 기록). 커밋으로 되돌릴 수 없으므로 그림·소리를 덮어쓰기 전에 원본을 따로 복사한다. 그림 도구는 `tools/art/`, 끝난 문서는 `docs/archive/`.
- **전우치:** 주인공(도사)만 전우치다. `24_story`의 `【전우치 N장】`은 그대로 둔다. 동료 `cp_jeonuchi`(내부 id)는 토정 이지함이다.
- **이순신:** 동료가 아니다. 내부 id `cp_yisunsin`은 **어영담**이고, 나대용은 `cp_nadaeyong`이다(2026-12-17에 끝남). 이순신은 이야기 속 인물 `npc:yisunsin_spirit`로만 나온다.
- **지어낸 이야기 표시:** 전해 오는 이야기를 고쳐 쓰거나 지어낸 글에는 도감 끝에 〔각색〕·〔창작〕이 붙는다(`LoreNote.gd`, 글은 `24_story`의 `lore_notes`). 기록에서 확인되지 않는 유산이나 물건을 넣으면 `lore_notes.by_id`에도 한 줄 적는다.
- **세이브 호환:** 아직 배포 전이라 **옛 세이브와의 호환은 보장하지 않는다.** 새 게임 시작과 그 세이브·불러오기만 정상이면 된다. `SAVE_VERSION`은 3으로 두되, 필드를 추가해도 구 세이브 이관 코드는 쓰지 않는다.
- **보호 파일(사용자 허락 없이 수정 금지):** `scripts/world/FreePath.gd`, `tests/baedari_test.gd`, `tests/fix_stage1_test.gd`, `tests/grid_reach.gd`. 그 밖의 테스트를 고쳤을 때는 `docs/작업_핸드오프.md` 로그에 **무엇을 왜 고쳤는지** 적는다.
- **거점 건물:** 주인공 본편(`ev_main_*`)의 **1장 끝 단계 `effects.homestead: true`** 로만 세운다(주막에서 돈 내고 세우기 없음, 다른 시나리오에는 거점 없음). 새 주인공을 넣으면 그 주인공의 메인 시나리오에 같은 단계와 시작 마을(`NewGameSetup.START_NODES`·`OutpostSystem.START_HOMES`)·건물 그림 3단계를 함께 넣는다. **여정 마감(은퇴)은 거점 건물에서만** 한다. 새 회차(NG+)는 같은 주인공의 거점 단계·발전도를 되살리고(`HomesteadDepot`), 보관함 내용물은 초기화하되 장비·가보는 택배 창고로 남겨 비용·날짜를 내고 받는다. 다른 주인공의 거점은 시작 마을에 흔적으로 남는다.
- **상점 창:** 사기·팔기는 모두 **거래창(장바구니)에 담은 뒤 [결제하기]/[판매하기]로 한꺼번에** 처리한다(`InventoryShop.gd`). 바로 사고파는 버튼을 새로 만들지 않는다. 짐 한도는 화면에서만 막고(`TradeSystem.buy` 는 한도를 보지 않음), 70%/100%를 넘으면 느려진다는 경고를 보인다.
- **데이터 파일 줄바꿈:** `20_events`·`12_enemies`·`23_tutorial`·`24_story`·`25_townsfolk`·`01_heritage`·`regions` 은 CRLF 다. 파이썬 JSON 왕복으로 저장하지 말고 `newline=''` 문자열 삽입으로 고친다. 소스(`*.gd`)는 편집 도구로만 고치고 일괄 치환 스크립트로 바꾸지 않는다.

## 3. 작업 종료 시 필수 절차
1. 작업 중에는 바뀐 부분만: `bash tools/run_checks.sh quick [파일...]` 또는 `area economy|battle|companion|world|ui|dialogue`.
2. 마무리 때 한 번 전부: `bash tools/run_checks.sh full` (데이터 검증 + 밸런스 80회 + 스크립트 읽기 + Godot 테스트 전체(`tests/*_test.gd` 등 47종, 약 1~2분; 개수는 늘어나므로 숫자보다 '전부 통과'를 본다)). 메모리 점검은 `leak`.
   - `tutorial_bot.gd`는 전투 난수로 간헐 실패할 수 있어 실행기가 한 번 더 돌린다.
3. [`docs/작업_핸드오프.md`](docs/작업_핸드오프.md)의 **Phase 체크리스트**와 **최근 작업 로그**를 갱신하고 마무리한다.
