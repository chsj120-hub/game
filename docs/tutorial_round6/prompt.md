너는 한국 모험 게임 "대동여지도 어드벤처: 삼한팔도 유람기"(Godot, 프로젝트 폴더 = 현재 폴더)의 시나리오·대사 작가다. 코드와 data/ 는 절대 수정하지 말고, 결과 파일만 docs/tutorial_round6/out/ 안에 새로 만들어라.

[과제] 주인공 3명(김만덕=상인 cls_merchant 서귀포 시작, 박문수=어사 cls_eosa 수원 화성 시작, 전우치=도사 cls_dosa 경주부 시작)의 "튜토리얼 겸 1장 도입"을 새로 짠다. 지금은 안내 문장만 있고 이야기가 약하다. 직업과 상관없이 모든 주인공이 ①여행이 왜 시작되는가(도입 서사) ②메인 퀘스트의 첫 걸음 ③장비 장착 ④시설 열기·거래 ⑤조리서 구매→제작 ⑥지도·이동 ⑦NPC에게 말을 걸어 이야기(퀘스트) 받기 ⑧소문으로 알게 된 유적 답사 ⑨첫 전투 ⑩보부상 위탁 ⑪여정 기록(저장) ⑫[퀘스트→단서] 장부와 도감 보기 를 "미션처럼" 자연스럽게 겪도록 하는 것이 목표다. 안내 문구가 아니라 인물의 대사와 사건으로 풀어라(NPC가 시키는 심부름, 부탁, 사건 순서).

[먼저 읽을 것] docs/주인공별_튜토리얼_1장_설계안.md(기존 설계), docs/대사_작성_지침.md(대사 규칙·화자 표기·어조), data/23_tutorial.json(현재 단계 구조 — steps 배열), docs/기획서_v3.md 중 해당 부분, docs/작업_핸드오프.md 최근 기록(2026-12-20 줄들: 숨김 개편·NPC에게 말 걸기·행장 차리기 반영).
[게임 규칙 — 반드시 지켜라]
- 이야기·퀘스트는 시설 안 NPC에게 [대화하기]로 말을 걸어야 시작된다. 장소·내용은 맡기 전에 미리 알려 주지 않는다(대화·소문으로 알게 하고 [퀘스트→단서]에 기록된다).
- 유적(유산)은 소문이나 대화로 알게 된 뒤에 답사한다. 화첩은 유산을 답사한 곳에서만.
- 처음엔 목검·천릭·짚신이 배낭에 있고 장착하지 않은 상태다(단계 "행장 차리기").
- 제작법은 서점·주막 등에서 조리서를 사서 읽어야 등록된다(주막 국밥 조리서 120냥).
- 튜토리얼 단계 cond 종류: ack(다음 버튼), counter{key,n}(키: open_facilities·open_map·buy·sell·craft·unpack·heritage·battle_win·trade_accept·trade_done·save·event_stage·gather·camp), visited{n}, at_node{node}, has_item{item,n}, event_progress{event,n}, equipped{n}. 새 cond 종류가 꼭 필요하면 "새 조건 요청" 목록에 따로 써라.
- 대사 화자 표기: 단계 text 는 "복순: \"...\"" 처럼 이름+따옴표 대사. 대화 장면 줄 who 는 narration / hero@표정 / npc:역할:이름@표정. 한복·조선 시대 고증, 일본·중국풍 금지. 어려운 낱말은 쉬운 말로(용어는 data/24_story.json glossary 의 26어 참고).
- 시작 도시는 서귀포(만덕)·수원 화성(문수)·경주부(우치). 길잡이 NPC: 복순(만덕)·만복(문수)·솔이(우치). 존재하는 노드 id 와 시설만 써라(data/regions.json, data/09_world 등에서 확인).

[산출물 — 파일 3개, 각각 data/23_tutorial.json 의 steps 항목과 같은 JSON 배열 형식으로(id, title, text, hint, cond, tutorial) + 마지막에 각 단계의 NPC 대화 장면 초안(lines: who/text)을 "scenes" 로 덧붙인 JSON 객체 {"steps":[...],"scenes":{...},"new_cond_requests":[...],"notes":"..."}]
1) docs/tutorial_round6/out/tut_jeju.json (김만덕, 12~16단계)
2) docs/tutorial_round6/out/tut_eosa.json (박문수)
3) docs/tutorial_round6/out/tut_dosa.json (전우치)
세 편은 도입 서사·인물·사건이 서로 달라야 하고(같은 문장 틀 반복 금지), 직업 특성(상인=거래, 어사=장부·기찰, 도사=부적·지맥)이 첫 미션에 드러나야 한다. 각 편 끝에 "1장으로 이어지는 첫 메인 퀘스트 한 줄 요약"을 notes 에 적어라.
끝으로 docs/tutorial_round6/out/README.md 에 3편 단계 표(번호·제목·무엇을 배우나·cond)를 적어라.
