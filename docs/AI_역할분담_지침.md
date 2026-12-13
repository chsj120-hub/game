# AI 역할 분담 지침 (2026-12-13 정리)

목적: Claude 사용량을 아끼면서 일을 나눈다. 충돌하면 **사용자 > Gemini 원고 > 로컬 AI**.

## 1. 누가 무엇을 하나

| 담당 | 맡는 일 | 결과 처리 |
|---|---|---|
| **Claude** | 코드 작성·수정, 초안의 `data/*.json` 반영, 점검 실행, 핸드오프 기록 | 최종 반영 |
| **Gemini (= Antigravity)** | 대사·퀘스트·시나리오 집필, 고증·자료 검색, 긴 문서, 큰 점검·설계 | 기본은 초안 파일. 사용자가 구조 작업을 직접 맡기면 고치고 핸드오프에 기록 |
| **ChatGPT (Codex)** | 그림 제작, 상태 머신(퀘스트·전투·저장) 2차 리뷰 | 그림은 검토 폴더 → 사용자 확인 후 설치 |
| **로컬 AI** (Ollama·ComfyUI) | 반복 대사 초안, 대량 그림 시안 | 쓰기 전에 사용자에게 묻거나 점검받는다 |

## 2. 토큰 절약

- 긴 글은 Claude 창에서 만들지 않고 파일로 받는다. 원문을 통째로 읽지 말고 검사 결과·요약부터 본다.
- 여러 건은 한 번에 묶어 맡긴다. 보고는 바꾼 것·검사 결과·남은 일만.

## 3. 안티그래비티 호출

사용자가 직접 맡기거나, Claude가 `python tools/agy_task.py`(`check` · `ask 요청.md --out <초안 경로>`)로 부른다.

- 호출 한 번에 약 3만 토큰이 든다. **대량 집필, 여러 자료 조사, 큰 변경의 교차 검토**만 부른다. 작은 수정·개수 세기·테스트는 Claude가 직접 한다.
- 먼저 `check`로 한도를 본다. 제미나이 한도가 비면 다른 모델로 바꾸지 않고 사용자에게 알린다.
- `--dangerously-skip-permissions`는 쓰지 않는다. API 키는 Claude가 입력하지 않는다.

## 4. 작업 흐름

- **대사·퀘스트:** 초안(`data_src/story/ai_drafts/`) → Claude가 `data/*.json`에 반영 → `python tools/validate_data.py` → `bash tools/run_checks.sh area dialogue`.
- **대사 검토:** `python tools/export_review.py` → `docs/검토/` → Antigravity가 수정표 작성 → Claude가 반영.
- **기능 구현:** Claude가 구현·테스트 → 세이브·전투·퀘스트 진행이 바뀌면 Codex 리뷰.
- **그림:** [`아트_지침.md`](아트_지침.md).

## 5. 한복·한국풍 그림 프롬프트

- `traditional Asian clothes`, `oriental costume` 같은 추상어는 쓰지 않고 복식 구조를 적는다(`tools/prompt_lib.py`의 `HANBOK_F`·`HANBOK_M`·`GAT`·`ANCIENT`).
  - 여성: `authentic Korean hanbok, short fitted jeogori jacket, white dongjeong collar, goreum ribbon tie, high-waisted voluminous chima skirt`
  - 남성: `Joseon dynasty Korean attire, durumagi overcoat / dopo robe, gat traditional horsehair hat, manggeon headband, baji wide trousers`
- 끝에 `no kimono wide sleeves, no obi sash, no Chinese qipao or hanfu cross-collar`를 붙인다.
- 일러스트 공통 문구에는 `gat`를 넣지 않고 `no hats on women`을 넣는다(여성에게 갓이 씌워지는 것 방지).
- 로컬 Klein: CFG 1이라 negative 칸을 무시하므로 배제 문구를 긍정 프롬프트 끝에 넣는다. 4스텝·euler·Flux2Scheduler.

## 6. 공통 제약

- `data/*.json`이 단일 원본이다. 옛 생성기 금지 목록은 [`CLAUDE.md`](../CLAUDE.md) 2절.
- 가리키는 그림·소리 파일이 없으면 알리고 대체안이나 프롬프트를 낸다.
- 커밋은 사용자가 시킬 때만 한다.
