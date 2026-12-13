# AI 역할 분담·자동 라우팅 지침 (2026-12-06 사용자 지시)

목적: **Claude 토큰을 아끼려고** 일을 나눈다. Claude는 허브(파일 구조·코드·데이터 변환·검증·테스트·최종 반영)만 맡고,
긴 글쓰기·고증 조사·코드 2차 리뷰·그림 프롬프트는 다른 AI에 넘긴다. 원본 지시문은 맨 아래 부록에 있다.

## 1. 누가 무엇을 하나

| 담당 | 도구 | 맡는 일 | 결과 처리 |
|---|---|---|---|
| **Claude (허브)** | Claude Code | 파일 구조 파악 · GDScript/파이썬 코드 작성·수정 · AI 초안 → 게임 데이터(JSON) 변환·반영 · `run_pipeline`·`validate_data`·Godot 테스트 · 에셋 경로 점검 · 문서(핸드오프) | **최종 파일 쓰기·코드 반영은 Claude만** |
| **Gemini (= Antigravity)** | Antigravity — 사용자가 직접 일을 맡김(2026-12-06 확정) | 퀘스트·시나리오 구조와 분기 · 대사 집필(하오체·해라체·사투리) · 한국사·조선 복식·건축·신분 고증 확인 · 긴 문서 요약 | 결과는 **파일로만** 받는다 → `data_src/story/ai_drafts/` · Claude는 검사 결과만 읽음 |
| **ChatGPT (Codex)** | `codex` CLI (설치·로그인 후) | 상태 머신(퀘스트 진행·전투·저장/불러오기) 바뀐 코드의 2차 리뷰 · 한복 고증 이미지 프롬프트 · ChatGPT 이미지 수정 지시문 | 리뷰 의견 → Claude가 판단해 반영 |
| **로컬 Gemma (Ollama)** | `tools/ollama_dialogue.py` | 빈칸 채우기 같은 대량·기계적 대사, 영어 그림 주제(`tools/art/illust_subjects.py`) | 무료 · 질이 낮아 Gemini/사람 검토 전제 |
| **로컬 FLUX.2 Klein (ComfyUI)** | `tools/art/klein_fill.py` · `hanbok_candidates.py` | 그림 대량 제작(구도·포즈·색) | 후보 갤러리에서 사람이 고름 |

충돌 우선순위(기존 규칙 유지): **사용자 > Gemini 원고 > 로컬 AI(Gemma)**. 고증은 Gemini가 확인하고, 마지막 판단은 사용자가 한다.

**그림 도구 배정(2026-12-10):** 레퍼런스·참고 그림이 필요한 것, 난이도 높은 것, 마음에 안 든 것 → **ChatGPT**. 그 외·대량 → **ComfyUI**. 자세한 건 [`아트_지침.md`](아트_지침.md).

## 2. 토큰 절약 규칙 (Claude가 지킬 것)

1. **긴 글은 Claude 창에서 만들지 않는다.** 1,000줄 넘는 설정 문서, 대량 대사, 여러 장 시나리오는 Gemini에 넘긴다.
2. **AI 결과는 파일로 받는다.** `gemini … > 파일`로 저장하고, Claude는 원문을 통째로 읽지 않는다. 대신 `ai_pack paste`, `ollama_dialogue show`·`accept`, `validate_data`로 **검사 결과만** 본다.
3. **원본 데이터를 직접 붙여 넣지 않는다.** Gemini에는 `@파일` 첨부나 `ai_pack pack`이 만든 프롬프트 파일을 넘긴다. Gemini는 1M 문맥이라 큰 파일도 괜찮다.
4. **한 번에 하나씩.** 장(chapter)·퀘스트 단위로 맡기고, 끝날 때마다 `accept` → `run_pipeline --fast`를 돌린다.
5. **보고는 짧게.** 무엇을 바꿨는지, 테스트 결과, 남은 일만 쓴다.

## 2-1. 연결 상태와 도구

- Gemini CLI: `npm install -g @google/gemini-cli`(0.72.0, 2026-12-06 사용자 터미널에 설치) → 터미널에서 `gemini` 실행 → 폴더 신뢰 → Login with Google. 프로젝트 안내는 [`GEMINI.md`](../GEMINI.md)에 있다.
- **결정(2026-12-06): Gemini 역할은 Antigravity가 맡는다**(CLI 개인 로그인이 막힘). 아래 CLI 도구는 API 키를 넣을 때만 쓴다. 연결 방식: MCP 없이 CLI 직접 호출. 결과를 파일로만 받는다. 도우미는 `tools/gemini_task.py`(`dialogue`·`ask`·`check`).
- **Claude 주의:** Claude의 샌드박스 Bash로는 설치 파일과 로그인 정보가 보이지 않는다. `gemini_task.py`는 샌드박스를 끄고 실행하거나 사용자 터미널 탭에서 실행한다.
- **2026-12-06 확인:** 구글 계정 로그인은 되지만 Google이 "Gemini Code Assist for individuals는 이 클라이언트를 더 지원하지 않음 → Antigravity로 옮기라"고 거절한다. CLI를 쓰려면 Google AI Studio API 키가 필요하다. 사용자가 직접 `GEMINI_API_KEY` 환경 변수를 넣는다(Claude는 키를 입력하지 않는다). 남은 사용량은 CLI로 볼 수 없고 AI Studio 사용량 화면에서 본다. 대안은 Gemini 역할을 **Antigravity**가 맡는 것이다(핸드오프 문서·`ai_drafts/` 파일로 주고받음).
- Codex CLI: 0.175.0 설치됨(2026-12-10). 사용자가 `codex login` 해야 쓸 수 있다.

## 2-2. 안티그래비티 CLI 직접 호출 (2026-12-12 사용자 결정 — 위 표·2-1·3절의 "사용자가 직접 맡김"·Gemini CLI 방식보다 우선)

Claude가 `python tools/agy_task.py`로 안티그래비티의 제미나이를 직접 부른다. 사용자를 거치지 않는다.

**분담:** Claude = 전체 코드·데이터 최종 반영·점검 실행 · ChatGPT = 그림 제작 · Gemini = 대사·퀘스트·시나리오 작성, 자료 검색, 데이터 연결 검토. 테스트·점검은 필요할 때 교차로 시킨다.

**부를지는 Claude가 판단한다.** 호출 한 번에 작은 질문도 약 3만 토큰이 든다. 동시에 Claude 주간 사용량도 아껴야 한다.

| 부른다 | 부르지 않는다 (Claude가 직접) |
|---|---|
| 대량 대사·시나리오·퀘스트 집필 | 대사 몇 줄~수십 줄 수정, 말투·오타 고치기 |
| 여러 자료를 찾아야 하는 고증·조사 | 코드·데이터 개수 세기, 연결·경로 점검(스크립트가 더 정확) |
| 큰 변경 뒤의 교차 검토(한 번에 묶어서) | 테스트 실행(agy 무인 실행은 명령이 거부됨) |

- 여러 건은 **한 번에 묶어서** 맡긴다.
- 답은 `data_src/story/ai_drafts/`·`docs/검토/` 같은 초안 위치에만 저장하고, 검사한 뒤 Claude가 반영한다.
- 먼저 `check`로 한도를 본다. 제미나이 한도가 비면 다른 모델로 바꾸지 않고 사용자에게 알린다.
- `--dangerously-skip-permissions`는 쓰지 않는다.

## 3. 표준 작업 흐름

### A. 새 퀘스트·시나리오·대사
1. **[Claude]** 기존 스키마와 인물 ID를 확인한다(`ai_pack pack <id>`가 자료와 규칙을 한 파일로 묶음).
2. **[Antigravity]** Claude가 `python tools/ai_pack.py pack <id> [--chapter N]`로 프롬프트 파일(`ai_drafts/<id>_prompt.md`)을 만든다. 사용자는 Antigravity에 "이 파일 지시대로 JSON만 써서 `data_src/story/ai_drafts/_gemini_<id>.txt`에 저장"이라고 맡긴다. 끝나면 핸드오프 로그에 한 줄 남긴다.
3. **[Claude]** 결과를 데이터로 바꾸고 검사한다.
   ```
   python tools/ai_pack.py paste <id> --file data_src/story/ai_drafts/_gemini_<id>.txt
   python tools/ollama_dialogue.py accept <id>
   python tools/run_pipeline.py --fast
   ```
   그다음 `validate_data`를 돌린다. 빠진 초상·일러스트 ID를 뽑는다.
4. **[Codex 또는 Claude]** 빠진 그림의 프롬프트를 만든다(4절 규칙). 그림은 Klein으로 만들고 갤러리에서 고른다.

### B. 기능 구현·리팩터링
1. **[Claude]** 관련 모듈을 분석하고, 구현과 테스트를 작성한다.
2. **[Codex]** 상태 머신·세이브·전투가 바뀌면 `codex exec "리뷰: <파일들> 변경점의 버그·엣지 케이스"`로 교차 검증한다.
3. **[Claude]** 리뷰를 반영하고, Godot 테스트 9종을 다시 돌린다.

### C. 고증 확인
Antigravity에 "조선 후기 <주제> 고증: 사실/오류/근거 표로 → `docs/고증/<주제>.md`"를 맡긴다 → Claude는 표의 '오류' 줄만 반영한다.

## 4. 한복·한국풍 이미지 프롬프트 규칙

1. **추상어 금지:** `traditional Asian clothes`, `oriental costume` 같은 말은 쓰지 않는다.
2. **복식 구조를 영어로 고정한다**(`tools/prompt_lib.py`의 `HANBOK_F`·`HANBOK_M`·`GAT`·`ANCIENT`에 이미 반영):
   - 여성: `authentic Korean hanbok, short fitted jeogori jacket, white dongjeong collar, goreum ribbon tie, high-waisted voluminous chima skirt`
   - 남성: `Joseon dynasty Korean attire, durumagi overcoat / dopo robe, gat traditional horsehair hat, manggeon headband, baji wide trousers`
3. **배제 문구:** 끝에 `no kimono wide sleeves, no obi sash, no Chinese qipao or hanfu cross-collar`를 붙인다.
   - **Klein 특이사항:** Klein은 CFG 1이라 negative 칸을 무시한다. 그래서 배제 문구는 **긍정 프롬프트 끝**에 넣는다.
   - 일러스트에 `gat` 문구를 공통으로 넣으면 여성에게도 갓을 씌운다. 그래서 일러스트 공통 문구에는 갓을 넣지 않고 `no hats on women`을 넣는다(2026-12-06 A/B 시험).
4. **두 가지 버전으로 낸다:**
   - **[FLUX Base Prompt]** 로컬 Klein용 간결한 프롬프트. LoRA 트리거 자리는 `<lora:hanbok>`로 표시해 두되, **Klein 4B용 한복 LoRA는 아직 없다**(FLUX.1 LoRA는 구조가 달라 못 쓴다). 지금은 비워 둔다.
   - **[ChatGPT Edit Instruction]** 로컬 생성본을 올려 옷고름·동정·질감·얼굴을 고치는 자연어 지시문.
5. **Klein 설정:** 4스텝, euler, Flux2Scheduler. 4B는 증류 모델이라 스텝을 28~35로 늘려도 나아지지 않았다(2026-12-06 A/B 시험).

## 5. 공통 제약 (기존 CLAUDE.md 규칙과 함께)

- `data/` 직접 수정 금지 → `data_src/` + `run_pipeline`. Gemini·Codex에도 이 규칙을 알린다(쓰기 권한 없이 부르기).
- 시나리오·UI가 가리키는 그림·소리 파일이 없으면 즉시 경고하고, 임시 대체물이나 프롬프트를 제안한다.
- 주요 로직을 고친 뒤에는 변경 요약과 테스트 결과를 보고한다. 커밋은 사용자가 시킬 때만 한다.

---
부록 — 원본 지시문(사용자 제공, 2026-12-06) 요지: Claude=허브(구조·코드·데이터 매핑·빌드·테스트, 최종 쓰기) · Gemini=퀘스트·분기·고증·대사·요약 · Codex=코드 2차 리뷰·한복 이미지 프롬프트·ChatGPT 편집 지시문 · 한복 프롬프트 규칙(추상어 금지, 구조 키워드, 배제 문구, FLUX/ChatGPT 이원화) · 대량 문서는 gemini-cli로 넘겨 토큰 보존.

### D. 대사 검토(Antigravity)
`python tools/export_review.py` → `docs/검토/시나리오_대사_통합본.md`(전체, `[젬마]` 표시) · `docs/검토/젬마_대사만.md` → Antigravity가 `docs/검토/시나리오_검토결과.md`에 수정표 작성 → Claude가 data_src 원고(local_fill·Gemini 원본·손 작업 파일)에 반영.
