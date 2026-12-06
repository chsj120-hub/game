# koreanmap 협업 규칙 (Claude · Antigravity 공용)

## 1. 세션 시작 시 필수 확인
1. 작업 전 반드시 [`docs/작업_핸드오프.md`](docs/작업_핸드오프.md)와 [`docs/기획서_v3.md`](docs/기획서_v3.md)를 먼저 읽고 현재 Phase 및 미커밋 파일 현황을 확인한다.
2. `git status`에 다른 에이전트의 미커밋 파일이 있으면 **수정하거나 되돌리지 않는다**.
3. **AI 역할 분담:** [`docs/AI_역할분담_지침.md`](docs/AI_역할분담_지침.md)를 따른다. Claude=허브(코드·데이터 변환·검증·최종 쓰기), Gemini 역할(=Antigravity)=시나리오·대사·고증·긴 문서, Codex=코드 2차 리뷰·한복 이미지 프롬프트. 긴 글은 Claude 창에서 만들지 않고 파일로 받는다.

## 2. 확정된 핵심 규칙·스키마
- **저장 규칙:** 대도시·촌락·역참 구분 없이 `jumak` 시설이 있는 모든 거점 내부에서 저장 가능(`00_overview.json` `save.city_inn_only: false, any_inn: true`).
- **세이브 버전:** `GameState.SAVE_VERSION = 3` (`serialize_state`/`deserialize_state` 경유, 구 세이브 호환 유지).
- **대사 작성 지침:** 퀘스트·시나리오·이벤트 대사는 [`docs/대사_작성_지침.md`](docs/대사_작성_지침.md)의 확장 줄 스키마(`emotion`·`reaction`·`illust`·`scene_desc`, 상황별 `minigame_dialogue`·`battle_dialogue`·`deliver_dialogue`)와 화자별 어조·일러스트 선별 기준을 따른다. 런타임 검사 `tests/dialogue_schema_test.gd`.
- **대화 표정 규격:** 화자 문자열 뒤에 `@표정` 사용 (`hero@joy`, `npc:guide:복순@cheer`, `cp_c08@serious`). `DialogueSystem.split_who()`가 파싱하며 미존재 시 기본 초상으로 폴백.
- **오디오 카탈로그:** `data/28_audio.json` + `default_bus_layout.tres` + `AudioManager.gd`. 효과음은 `plinkfx`(로컬 CLI/MCP), 국악 BGM은 Suno API/MCP 연동 예정.
- **신규 데이터 시트(`25~28`):** 파이프라인 생성기가 덮어쓰지 않는 수동/전용 시트이며 `tools/validate_data.py`에서 직접 검증한다.
- **`data/` 직접 수정 금지:** `run_pipeline.py`가 시작할 때 지난 결과와 비교해 직접 고친 파일이 있으면 멈추고 `data_src/overrides/_captured_<날짜>.json` 초안을 만든다(`tools/data_guard.py`). 그림 도구는 `tools/art/`, 끝난 보고서는 `docs/archive/`.
- **`00_overview.json` / `regions.json` 수정 원칙:** `run_pipeline.py` 실행 시 날아가지 않도록 `data_src/overrides/local.json`에도 반드시 함께 기록한다.

## 3. 작업 종료 시 필수 절차
1. 데이터 무결성 검증:
   - `"C:\AI\ComfyUI_windows_portable\python_embeded\python.exe" -c "import sys, runpy; sys.path.insert(0, 'tools'); runpy.run_path('tools/validate_data.py', run_name='__main__')"`
2. Godot 헤드리스 회귀 테스트(모두 통과 확인):
   - `godot --headless --path . -s tests/phase1_test.gd`
   - `godot --headless --path . -s tests/phase2_test.gd`
   - `godot --headless --path . -s tests/fix_stage1_test.gd`
   - `godot --headless --path . -s tests/fix_stage2_test.gd`
   - `godot --headless --path . -s tests/free_move_test.gd`
   - `godot --headless --path . -s tests/townsfolk_test.gd`
   - `godot --headless --path . -s tests/baedari_test.gd`
   - `godot --headless --path . -s tests/tutorial_bot.gd`
   - `godot --headless --path . -s tests/dialogue_schema_test.gd`
3. [`docs/작업_핸드오프.md`](docs/작업_핸드오프.md)의 **Phase 체크리스트**와 **최근 작업 로그**를 갱신하고 마무리한다.
