# koreanmap 협업 규칙 (Claude · Antigravity 공용)

## 1. 세션 시작 시 필수 확인
1. 작업 전 반드시 [`docs/작업_핸드오프.md`](docs/작업_핸드오프.md)와 [`docs/기획서_v3.md`](docs/기획서_v3.md)를 먼저 읽고 현재 Phase 및 미커밋 파일 현황을 확인한다.
2. `git status`에 다른 에이전트의 미커밋 파일이 있으면 **수정하거나 되돌리지 않는다**.
3. **AI 역할 분담:** [`docs/AI_역할분담_지침.md`](docs/AI_역할분담_지침.md)를 따른다. Claude=코드·데이터 최종 반영·점검, Gemini(=Antigravity)=시나리오·대사·고증·자료 검색·점검, ChatGPT=그림·코드 2차 리뷰. 긴 글은 파일로 받는다.
4. **그림 작업:** [`docs/아트_지침.md`](docs/아트_지침.md)를 따른다. 기준은 ChatGPT·Gemini 그림이다. ComfyUI 결과는 쓰기 전에 사용자에게 묻는다. 새 그림은 사용자가 보고 고른 뒤 넣는다.

## 2. 확정된 핵심 규칙·스키마
- **저장 규칙:** 대도시·촌락·역참 구분 없이 `jumak` 시설이 있는 모든 거점 내부에서 저장 가능(`00_overview.json` `save.city_inn_only: false, any_inn: true`).
- **세이브 버전:** `GameState.SAVE_VERSION = 3` (`serialize_state`/`deserialize_state` 경유, 구 세이브 호환 유지).
- **적 등장 규칙:** 노상 조우 편성은 [`docs/적_등장_규칙.md`](docs/적_등장_규칙.md)를 따른다(정예 6~8전마다 1회, 같은 원종·역속성 연속 억제).
- **대사 작성 지침:** 퀘스트·시나리오·이벤트 대사는 [`docs/대사_작성_지침.md`](docs/대사_작성_지침.md)의 확장 줄 스키마(`emotion`·`reaction`·`illust`·`scene_desc`, 상황별 `minigame_dialogue`·`battle_dialogue`·`deliver_dialogue`)와 화자별 어조·일러스트 선별 기준을 따른다. 런타임 검사 `tests/dialogue_schema_test.gd`.
- **대화 표정 규격:** 화자 문자열 뒤에 `@표정` 사용 (`hero@joy`, `npc:guide:복순@cheer`, `cp_c08@serious`). `DialogueSystem.split_who()`가 파싱하며 미존재 시 기본 초상으로 폴백.
- **오디오 카탈로그:** `data/28_audio.json` + `default_bus_layout.tres` + `AudioManager.gd`. 효과음은 `plinkfx`(총 57종 임포트 완료, V12 `se_illust_*` 8종 전용 `.ogg` 포함), 국악 BGM은 Suno BGM 12곡 임포트·`loop=true` 완료.
- **데이터 단일 진실(Option A):** `data/*.json`(31개)이 유일한 원본이다. `data/` 직접 수정이 허용되며, 수정 후 반드시 `python tools/validate_data.py`와 `bash tools/run_checks.sh` 검증을 통과해야 한다.
- **`data/`를 덮어쓰는 옛 생성기는 돌리지 않는다:** `build_world.py` · `gen_story.py` · `gen_systematic.py` · `gen_affixes.py` · `gen_bosses.py` · `gen_daily.py`(반영 옵션) · `overrides.py set/unset/apply` · `economy_sim.py --write`. 직접 고친 값이 사라질 수 있다. `data_src/`의 overrides·story·scenarios·world_table 은 옛 기록이며 게임에 자동 반영되지 않는다.
- **직접 편집 도구(Option A 복구):** `docs/대화_서사.xlsx` 수정 반영은 `python tools/story_tool.py import [--check]`, 신규 시나리오 1편 추가는 `python tools/scenario_tool.py add <파일> [--check]`를 사용한다(단, `data_src/scenarios/` 옛 원본에 `--replace` 실행 시 최신 `data/` 대사가 덮어씌워지므로 주의).
- **신규 데이터 시트(`25~29`):** 수동/전용 시트이며 `tools/validate_data.py`에서 함께 검증한다.
- **데이터 파이프라인(`run_pipeline.py`):** 데이터 검증·밸런스/이동/교역 시뮬·에셋 매니페스트·엑셀/대본 내보내기(`validate_data`, `balance_sim`, `travel_sim`, `trade_sim`, `gen_asset_manifest`, `export_xlsx`, `story_tool export`, `report_heritage450`, 선택 `--terrain`)를 실행한다. 완료된 1회성 마이그레이션(`phase_*.py`, `import_*.py`, 구 `db15/`)은 `tools/archive/`에 보관한다.
- **에셋 관리:** `assets/`는 Git에서 빼고 Google Drive 백업으로 관리한다(링크는 핸드오프 2026-12-13 기록). 커밋으로 되돌릴 수 없으므로 그림·소리를 덮어쓰기 전에 원본을 따로 복사한다. 그림 도구는 `tools/art/`, 끝난 문서는 `docs/archive/`.
- **전우치:** 주인공(도사)만 전우치다. `24_story`의 `【전우치 N장】`은 그대로 둔다. 동료 `cp_jeonuchi`(내부 id)는 토정 이지함이다.

## 3. 작업 종료 시 필수 절차
1. 작업 중에는 바뀐 부분만: `bash tools/run_checks.sh quick [파일...]` 또는 `area economy|battle|companion|world|ui|dialogue`.
2. 마무리 때 한 번 전부: `bash tools/run_checks.sh full` (데이터 검증 + 밸런스 80회 + 스크립트 읽기 + Godot 테스트 27종, 약 1분). 메모리 점검은 `leak`.
   - `tutorial_bot.gd`는 전투 난수로 간헐 실패할 수 있어 실행기가 한 번 더 돌린다.
3. [`docs/작업_핸드오프.md`](docs/작업_핸드오프.md)의 **Phase 체크리스트**와 **최근 작업 로그**를 갱신하고 마무리한다.
