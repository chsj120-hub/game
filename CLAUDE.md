# koreanmap 협업 규칙 (Claude · Antigravity 공용)

## 1. 세션 시작 시 필수 확인
1. 작업 전 반드시 [`docs/작업_핸드오프.md`](docs/작업_핸드오프.md)와 [`docs/기획서_v3.md`](docs/기획서_v3.md)를 먼저 읽고 현재 Phase 및 미커밋 파일 현황을 확인한다.
2. `git status`에 다른 에이전트의 미커밋 파일이 있으면 **수정하거나 되돌리지 않는다**.
3. **AI 역할 분담:** [`docs/AI_역할분담_지침.md`](docs/AI_역할분담_지침.md)를 따른다. Claude=허브(코드·데이터 변환·검증·최종 쓰기), Gemini 역할(=Antigravity)=시나리오·대사·고증·긴 문서, Codex=코드 2차 리뷰·한복 이미지 프롬프트. 긴 글은 Claude 창에서 만들지 않고 파일로 받는다.
4. **그림 작업:** [`docs/아트_지침.md`](docs/아트_지침.md)를 따른다(인물·일러스트는 지금 셀 채색 유지, 명소·배경만 새 방식. 어려운 것은 ChatGPT, 대량은 ComfyUI).

## 2. 확정된 핵심 규칙·스키마
- **저장 규칙:** 대도시·촌락·역참 구분 없이 `jumak` 시설이 있는 모든 거점 내부에서 저장 가능(`00_overview.json` `save.city_inn_only: false, any_inn: true`).
- **세이브 버전:** `GameState.SAVE_VERSION = 3` (`serialize_state`/`deserialize_state` 경유, 구 세이브 호환 유지).
- **대사 작성 지침:** 퀘스트·시나리오·이벤트 대사는 [`docs/대사_작성_지침.md`](docs/대사_작성_지침.md)의 확장 줄 스키마(`emotion`·`reaction`·`illust`·`scene_desc`, 상황별 `minigame_dialogue`·`battle_dialogue`·`deliver_dialogue`)와 화자별 어조·일러스트 선별 기준을 따른다. 런타임 검사 `tests/dialogue_schema_test.gd`.
- **대화 표정 규격:** 화자 문자열 뒤에 `@표정` 사용 (`hero@joy`, `npc:guide:복순@cheer`, `cp_c08@serious`). `DialogueSystem.split_who()`가 파싱하며 미존재 시 기본 초상으로 폴백.
- **오디오 카탈로그:** `data/28_audio.json` + `default_bus_layout.tres` + `AudioManager.gd`. 효과음은 `plinkfx`(총 57종 임포트 완료, V12 `se_illust_*` 8종 전용 `.ogg` 포함), 국악 BGM은 Suno BGM 12곡 임포트·`loop=true` 완료.
- **데이터 파이프라인(`run_pipeline.py`):** 28단계(`phase_d_world`~`phase_v_systems` 포함)로 `data/*.json`을 생성한다.
- **신규 데이터 시트(`25~28`):** 파이프라인 생성기가 덮어쓰지 않는 수동/전용 시트이며 `tools/validate_data.py`에서 직접 검증한다.
- **`data/` 직접 수정 금지:** `run_pipeline.py`가 시작할 때 지난 결과와 비교해 직접 고친 파일이 있으면 멈추고 `data_src/overrides/_captured_<날짜>.json` 초안을 만든다(`tools/data_guard.py`). 그림 도구는 `tools/art/`, 끝난 보고서는 `docs/archive/`.
- **`00_overview.json` / `regions.json` 수정 원칙:** `run_pipeline.py` 실행 시 날아가지 않도록 `data_src/overrides/local.json` 또는 해당 `tools/phase_*.py`에 반드시 함께 기록한다.

## 3. 작업 종료 시 필수 절차
1. 데이터 무결성 & 밸런스 검증:
   - `"C:\AI\ComfyUI_windows_portable\python_embeded\python.exe" -c "import sys, runpy; sys.path.insert(0, 'tools'); runpy.run_path('tools/validate_data.py', run_name='__main__')"`
   - `"C:\AI\ComfyUI_windows_portable\python_embeded\python.exe" -c "import sys, runpy; sys.path.insert(0, 'tools'); sys.argv=['tools/balance_sim.py','--trials','80']; runpy.run_path('tools/balance_sim.py', run_name='__main__')"`
2. Godot 헤드리스 회귀 테스트(전체 26종 모두 통과 확인):
   - `tests\*_test.gd` 23종(`baedari`, `dialogue_schema`, `fix_stage1`, `fix_stage2`, `free_move`, `phase_a`~`phase_d`, `phase_q`~`phase_u`, `phase_v_visual`, `phase_v_systems`, `phase1`~`phase4`, `phase5a`, `phase5b2`, `townsfolk`) + `tests/crossing_check.gd` + `tests/tutorial_bot.gd` + `tests/grid_reach.gd`
   - 참고: `tutorial_bot.gd`는 9단계 전투 난수로 간헐 실패할 수 있으므로 실패 시 단독 재실행 및 배치 재확인.
3. [`docs/작업_핸드오프.md`](docs/작업_핸드오프.md)의 **Phase 체크리스트**와 **최근 작업 로그**를 갱신하고 마무리한다.
