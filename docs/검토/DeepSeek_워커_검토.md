# DeepSeek 보조 워커 운영안 검토 (2026-12-10, Claude)

## 결론
**조건부 적합.** 새로 만드는 독립 파이썬 스크립트에는 쓸 만하고, 게임 핵심 코드에는 맞지 않는다.
다만 절감 폭은 크지 않을 수 있으니 **MCP 서버부터 만들지 말고, CLI 스크립트 하나로 2~3번 시험**한 뒤 결정하는 것을 권한다.

## 먼저 바로잡을 것
- 지금 등록된 MCP는 `comfy-mcp`, `suno`뿐이다. **`gemini-cli`, `codex-cli` MCP는 없다.**
- Gemini 역할은 Antigravity가 맡고(Gemini CLI 개인 로그인이 막힘), Codex CLI는 아직 설치하지 않았다.

## 1. 어디에 붙이고 어디는 피하나
규모: GDScript 59개 약 18,000줄 · 파이썬 도구 60개 약 21,000줄 · 테스트 약 3,800줄.

| 구분 | 대상 | 이유 |
|---|---|---|
| 좋음 | `tools/` 의 **새** 독립 스크립트(변환·보고서·내보내기), `tools/art/` 보조 도구 | 입력·출력이 분명하고 실행해 보면 맞는지 바로 안다 |
| 보통 | `tests/` 새 테스트 케이스 | 기존 테스트 파일 하나를 예시로 같이 줘야 한다. autoload 이름을 지어내기 쉽다 |
| 피함 | `scripts/ui/Main.gd`, `scripts/autoload/GameState.gd`, `scripts/battle/` | 크고 서로 얽혀 있고 세이브 호환이 걸려 있다. 문맥을 다 보내야 해서 아낄 게 없다 |
| 피함 | `tools/run_pipeline.py`, `tools/phase_*.py`, `tools/validate_data.py` 수정 | 28단계 순서에 의존한다. 틀리면 데이터 전체가 틀어진다 |
| 금지 | `data/`, 대사·고증 데이터 | 직접 수정 금지 규칙, 글은 Gemini 담당 |

## 2. '30줄 이상 위임' 기준 평가
**너무 낮다.** 위임에도 Claude 토큰이 든다: 요청서 작성(출력) + 결과 읽기(입력) + 고치기.
특히 **Claude가 결과를 보고 파일에 다시 타이핑하면 출력 토큰은 하나도 안 아껴진다.** 워커가 파일로 직접 저장하고, Claude는 읽고 검사만 해야 한다.

권장 기준(모두 만족할 때만):
1. 새 파일이고 예상 **150줄 이상**
2. 요청서를 20줄 안으로 쓸 수 있고, 같이 보낼 참고 파일이 1~2개
3. 명령 하나로 성공/실패를 확인할 수 있음
4. 결과가 틀리면 재요청은 1번만, 그다음은 Claude가 직접

(대략적인 추정: 200줄 스크립트는 직접 쓰면 출력 3~4천 토큰, 위임하면 요청서 수백 토큰 + 검수용 입력. 30~50줄은 요청서가 결과만큼 길어져 손해.)

또 하나: 이 프로젝트에서 Claude 토큰은 코드 작성보다 **긴 로그·파일 읽기·브라우저 조작**에 많이 든다. 워커는 코드 출력만 줄인다.

## 3. CLAUDE.md 에 넣을 규칙 제안
```markdown
## DeepSeek 보조 워커
- 호출: `python tools/deepseek_task.py <요청.md> --out <초안파일> [--ref <참고파일>]` (키: 환경변수 DEEPSEEK_API_KEY, 사용자가 직접 설정)
- 위임: 새 독립 스크립트·테스트로 150줄 이상이고, 명령 하나로 검증 가능할 때만.
- 금지: scripts/ 핵심 파일 수정, run_pipeline·phase_*·validate_data 수정, data/·대사·고증.
- 결과는 `_drafts/deepseek/` 에 파일로 받는다. Claude는 내용을 다시 타이핑하지 않고, 검토 후 복사·부분 수정한다.
- 반영 전 확인: 실행 성공, validate_data(데이터를 건드리면), 관련 Godot 테스트.
- GDScript 는 Godot 4.7 문법만(3.x API 금지). 파일 줄바꿈(CRLF)은 기존 파일을 따른다.
- 보내지 않는 것: API 키, .env, 개인정보, 저장소 전체. 요청에 필요한 파일만 보낸다(외부 서버로 전송됨).
- 실패 2회면 중단하고 Claude 가 직접 처리, 핸드오프 로그에 남긴다.
```
`AGENTS.md`(Antigravity용)에는 같은 규칙을 넣을 필요 없다.

## 왜 MCP보다 CLI 스크립트인가
- MCP 도구는 안 쓸 때도 도구 설명이 문맥을 차지한다.
- 결과를 파일로 바로 저장하기 쉽다.
- 이미 `tools/gemini_task.py` 와 같은 방식이다(2026-12-06 사용자 선택: CLI 직접 호출).

## 모델·가격 (2차 자료, 공식 페이지에서 재확인 필요)
- `deepseek-flash`: 100만 토큰당 입력 약 $0.15 / 출력 $0.60 (비혼잡 시간, 혼잡 시간 2배)
- `deepseek-v4-pro`: 약 $0.66 / $1.98 (같은 조건)
- 기본은 flash, 두 번 실패할 만한 어려운 초안만 pro.
- 출처: https://www.mercatus-ai.com/blog/deepseek-api-pricing · https://remoteai.io/articles/deepseek-api-pricing · https://www.morphllm.com/deepseek-api
