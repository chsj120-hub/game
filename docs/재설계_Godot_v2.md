# 재설계 v2 — Godot 제작 계획 · 구조 정리 · ComfyUI 에셋 제작

> **최신 기준(2026-12-01): [기획서_v3.md](기획서_v3.md)** — 지도 오른쪽 클릭 자유 이동, 강은 다리·나루·여울목에서만, 은닉지 ? 3단계, 봉수 점화 삭제, 도트+일러스트 화풍, 한지 창 3구역 HUD. 아래 설명과 다르면 v3가 우선입니다.

> 대상: PR #1(`pr-1` 브랜치) 「대동여지도 어드벤처: 삼한팔도 유람기」 (2026-11-30 정리)
> 작업 PC: Windows 11 · RTX 5070 Laptop 8GB · ComfyUI 포터블(`C:\AI\ComfyUI_windows_portable`)

---

## 0. 한 줄 요약
기획·데이터·밸런스는 이미 "완성판 규모"로 충분합니다. 부족한 것은 **① 실제로 돌려 본 적 없는 코드**, **② 그림 0장**, **③ 화면 1개(Main.gd)에 몰린 UI 구조**입니다.
그래서 v2의 방향은 **"넓게 → 깊게"가 아니라 "제주 한 권역을 끝까지 완성(버티컬 슬라이스)"** 입니다.

---

## 1. PR #1 현황 진단

| 영역 | 현재 | 판정 |
|---|---|---|
| 기획·수식 | `docs/DESIGN.md` — 충돌 33건 정리, 보상·신분·도 명성·엽전·전투 공식 확정 | ✅ 충분. v2에서 바꾸지 않음 |
| 데이터 | `data/00~24.json` + `regions.json`(17권역·763노드·유산 721종), Python 파이프라인 33초 | ✅ 충분. 콘텐츠 추가는 슬라이스 후 |
| 코드 | GDScript 46개 · 약 9,300줄. 오토로드 5 + 시스템 14 + 미니게임 11 + 전투 3 + UI 6 | ⚠️ **한 번도 실행 안 됨**(문서 스스로 P0로 명시) |
| 씬 | `scenes/Main.tscn` **1개**. 모든 UI를 `Main.gd`(1,097줄)가 코드로 생성 | ⚠️ 에디터에서 배치·수정 불가 → 재구성 필요 |
| 에셋 | 1,810건 중 17건(지형 마스크)만 존재. 폰트 5종 포함 | ❌ 이미지 0장 (게임은 절차적 대체 그림으로 실행되도록 설계됨) |
| 오디오 | 없음 | ❌ |
| 세이브 | `save_version`/이전 기능은 이후 커밋에서 추가됨 | 🔶 실행 검증 필요 |

---

## 2. 재설계 원칙 (무엇을 바꾸고 무엇을 지키나)

**지킨다 (건드리지 않음)**
- 데이터 드리븐 구조: `data_src → tools/*.py → data/*.json → DataDB` 흐름, `overrides` 덮어쓰기 체계
- 모든 공식·밸런스 수치(`00_overview.json`), CTB 전투 규칙, 동료 통합 전투(§8)
- "에셋이 없으면 절차적 그리기로 대체" 원칙(`Assets.gd`) — 그림을 조금씩 넣어도 항상 실행됨

**바꾼다**
1. **범위**: 17권역 동시 개발 → **MAP_17 제주 버티컬 슬라이스**(김만덕 편 1~2장 + 튜토리얼 12단계)를 먼저 "출시 가능한 품질"로
2. **UI 구조**: `Main.gd` 단일 God-object → 화면별 `.tscn` 씬 + 얇은 라우터
3. **에셋 우선순위**: 1,786건 일괄 → **슬라이스에 보이는 것부터** 3단계(Tier)로
4. **검증 우선**: 기능 추가 전에 헤드리스 스모크 테스트부터

---

## 3. Godot 구조 재편안

### 3-1. 지금
```
Main.tscn (Control)
 └ Main.gd  ← 타이틀·메뉴·HUD·시설·상점·배낭·유산·탁본·미니게임 호출·전투 진입 모두 코드로 생성
```

### 3-2. 목표 (단계적으로 쪼갬 — 로직은 systems/ 그대로 재사용)
```
scenes/
  Main.tscn                 ← 화면 전환 라우터만 (SceneRouter.gd, ~150줄)
  screens/
    Title.tscn              ← 직업·시나리오 선택
    Field.tscn              ← 권역 지도 + 행군(TravelController, FieldView) + 패럴랙스
    Dashboard.tscn          ← 하단 HUD(야영·탐색·채집·사냥) + 상태바
    MapModal.tscn           ← M 대동여지도
    Battle.tscn             ← BattleView + CTBEngine
    Dialogue.tscn           ← DialogueView (배경 1920x1080 + 상반신 초상)
  panels/                   ← 재사용 팝업: Shop, Sell, Trade, Bag, Facility, Heritage3Choice, Companion, Settings
  minigames/                ← 11종 각각 .tscn (MinigameBase 상속 유지)
ui/theme/joseon.tres        ← 한지 9-패치·고운 폰트·색 토큰을 Theme 리소스 하나로
tests/smoke.gd              ← 헤드리스: 로드→새 게임→이동→구매→전투→저장/불러오기
```
- 이관 순서: `Battle` → `Dialogue` → `Title` → 팝업들 → `Field/Dashboard` (독립적인 것부터)
- 각 이관마다 `smoke.gd` 통과를 확인. `Main.gd`는 마지막에 라우터만 남김
- Godot 버전: **4.3 이상(권장 4.4/4.5 안정판)**, 렌더러 Compatibility 유지(웹 내보내기 대비)

### 3-3. 에셋 연결 규칙 (변경 없음, 정리만)
- 경로는 `ASSET_MANIFEST.json`의 `path` 그대로. 파일만 넣으면 `Assets.gd`가 자동 사용
- 임포트 프리셋: 지도 Lossless·Mipmap off / 마스크 Nearest·sRGB off / 아이콘 Mipmap on / 패럴랙스 Repeat on

---

## 4. 마일스톤

| 단계 | 목표 | 완료 기준 |
|---|---|---|
| **M0 실행** | Godot 설치 → 프로젝트 임포트 → F5 | 오류 목록 수집·수정, 타이틀→제주 시작까지 무오류 |
| **M1 스모크** | `tests/smoke.gd` + 세이브 왕복 | `godot --headless -s tests/smoke.gd` exit 0 |
| **M2 씬 분리** | 3-2 구조로 이관 | Main.gd ≤ 200줄, 각 화면 에디터에서 열림 |
| **M3 제주 슬라이스 아트** | 에셋 Tier 1 (아래 5장) | 제주에서 대체 그림 0장 |
| **M4 슬라이스 완성** | 김만덕 1~2장 대사 다듬기, 사운드 로더 + BGM 4곡 | 30분 플레이 테스트 가능 Windows 빌드 |
| M5 확장 | Tier 2·3 에셋, 나머지 권역 | 권역 단위 반복 |

---

## 5. ComfyUI 에셋 제작 계획

### 5-1. 이 PC 준비 상태 (점검 완료)
| 항목 | 상태 |
|---|---|
| ComfyUI | ✅ 실행 중 `http://127.0.0.1:8188` (core v0.46.0 → v0.46.4 업데이트 가능) |
| 체크포인트 | ✅ `sd_xl_base_1.0` · `animagine-xl-4.0-opt`(애니풍 — 이 게임 화풍엔 비추천) |
| ControlNet | ✅ `controlnet-union-sdxl-1.0-promax` (지도 해안선·산줄기 고정용) |
| 업스케일 | ✅ `RealESRGAN_x4plus` |
| 배경 제거 | ✅ `comfyui-rmbg` 설치됨 → 스프라이트·마커 투명 배경 후처리에 사용 |
| LoRA | ❌ 없음 → 수묵화 LoRA를 넣으면 일관성↑(선택) |
| 배치 도구 | ✅ `tools/art/comfy_batch.py` — **rtx5070 프리셋 추가 · Windows 한글 출력 수정 · ControlNet 파일명 맞춤** 완료 |
| 시험 생성 | ✅ 착호갑사 초상 2장, 장당 16~22초 (`assets/_drafts/portraits_companion/`) |

### 5-2. 실행 명령 (PowerShell, 프로젝트 폴더에서)
시스템 `python`은 MS Store 대리 실행기라 동작하지 않습니다. ComfyUI 내장 파이썬을 씁니다(배치 도구는 표준 라이브러리만 사용).
```powershell
$PY = "C:\AI\ComfyUI_windows_portable\python_embeded\python.exe"
& $PY tools/art/comfy_batch.py --check                               # 연결·모델 점검
& $PY tools/art/comfy_batch.py scenes --limit 2 --test 4             # 스타일 시험(시드 4개 → assets/_drafts)
& $PY tools/art/comfy_batch.py --set seed=25431103                   # 마음에 드는 시드 고정
& $PY tools/art/comfy_batch.py portraits_companion                   # 본 생성(이미 있으면 건너뜀)
& $PY tools/art/comfy_batch.py maps --ids MAP_17 --use-lineart       # 지도(ControlNet)
```

### 5-3. 제작 우선순위 (Tier)
| Tier | 배치 | 수량 | 예상 시간* | 이유 |
|---|---|---|---|---|
| **1 슬라이스** | `maps`(MAP_17), `parallax`(제주 3장), `battle_bg`(제주), `portraits_hero`(5), `scenes`(15), `markers`(30) | 약 55 | 약 40분 | 첫 화면·이동·대화·전투에서 가장 넓게 보임 |
| **1 슬라이스** | `portraits_companion`·`portraits_enemy`·`portraits_npc` 중 제주 등장분 | 약 15 | 약 5분 | 대화·전투 얼굴 |
| **2 시스템** | `minigames`(24) · `minigames_heritage`(58) · 아이콘 중 `food`·`herb`·`material`·`specialty`(약 300) | 약 380 | 약 2시간 | 장터·요리·채집 루프 |
| **3 전체** | 나머지 아이콘(record 425·book 225·accessory 198 등) · 나머지 지도 16장 · 초상 전체 | 약 1,300 | 약 6~7시간(밤샘 1회) | 볼륨 |
| 별도 | `sprites`(73, 8프레임 보행 시트) | 73 | — | AI 한 번에 일관된 프레임이 안 나옴. **정지 포즈 1장 + Godot 트윈(흔들림·기울기)** 으로 대체 권장 |

\* 이 PC 실측(초상 896×1120 장당 약 18초) 기준. 지도는 ControlNet+4배 확대로 장당 1~2분.

### 5-4. 화풍 일관성 규칙
- 공통 스타일 문구는 `tools/prompt_lib.py` 한 곳에서만 수정 → `tools/gen_asset_manifest.py`로 CSV 재생성
- **배치마다 시드 1개 고정**(`--set seed=`). 시험 결과에서 고른 시드를 아래 표에 기록
- 시험 생성 관찰(착호갑사): 수묵 채색 느낌 좋음 / 일부 시드에서 **가짜 한자 낙관**이 생김 → 해당 시드 제외, 필요 시 negative에 `seal stamp, inscription` 추가 / "half-length"인데 전신이 나옴 → 초상 프롬프트에 `upper body, waist-up` 보강 검토
- 아이콘 1,395장은 같은 구도가 반복되므로 **IP-Adapter(설치됨)로 기준 아이콘 1장을 스타일 참조**하면 세트감이 크게 좋아짐(다음 단계에서 워크플로 추가)

| 배치 | 채택 시드 | 비고 |
|---|---|---|
| portraits_companion | (미정) | 시험: 1861(낙관 생김) / 25431103(양호) |
| scenes | | |
| maps | | |
| icons_* | | |

---

## 6. 바로 다음 할 일
1. ~~Godot 4 설치~~ ✅ **Godot 4.7.2** 설치(`%LOCALAPPDATA%\Programs\Godot`), 임포트 오류 0 · 타이틀 화면 렌더 확인.
   M0에서 고친 것: Variant 타입 추론 오류 5곳(CTBEngine·Main·HeritageSystem·MapModal), 프롬프트 CSV가 번역 파일로 임포트되던 문제(`assets/prompts/.gdignore`, `PROMPTS.csv.import` = keep).
   남은 M0: 직접 플레이(제주 김만덕 편)하며 런타임 오류 수집
2. Tier 1 스타일 시험: `scenes`·`maps(MAP_17)`·`portraits_hero` 각 시드 4개
3. `tests/smoke.gd` 작성 (M1)
