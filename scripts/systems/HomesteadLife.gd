class_name HomesteadLife
extends RefCounted
## 거점 건물의 살림: 그간 소식 한 줄 · 동료 안부 대화 · 장 마무리 보고.
## 글은 임시 문구다(Antigravity 가 docs 에 정식 문구를 주면 Claude 가 여기 상수를 바꾼다).

const GUIDES := {"cls_merchant": "복순", "cls_eosa": "만복", "cls_dosa": "솔이"}
const REPORT_STASH_BONUS := 5     ## 보고 한 번마다 보관함 칸 +5
const REPORT_REP := 5

const NEWS_IDLE := [
	"마당을 쓸어 두었습니다. 오가는 길손들이 이 집 소문을 많이 합니다.",
	"곳간 문을 한 번 살폈어요. 맡겨 둔 물건은 모두 그대로입니다.",
	"요즘은 길 위에서 돌아오는 분들 이야기로 하루가 갑니다.",
	"아궁이 불씨를 지켜 두었습니다. 언제든 쉬어 가세요.",
	"절기가 바뀌면 마을 풍속도 바뀌는군요. 구경 가 보시지요.",
]
const CHAT_LOW := [
	"{name}: 이렇게 쉬어 가는 것도 나쁘지 않군요. 아직은 서로 낯설지만요.",
	"{name}: 길 이야기를 더 듣고 싶습니다. 오늘은 무엇을 보셨습니까?",
]
const CHAT_MID := [
	"{name}: 함께 걸은 길이 벌써 꽤 되었네요. 이 집에 오면 마음이 놓입니다.",
	"{name}: 솔직히 말하면, 처음엔 따라나서길 잘한 건지 몰랐습니다. 지금은 다릅니다.",
]
const CHAT_HIGH := [
	"{name}: 이 집도, 이 길동무도 제겐 이미 집안입니다. 다음 길도 같이 가지요.",
	"{name}: 말하지 않아도 아시겠지요. 끝까지 곁에 있겠습니다.",
]
const REPORTS := {
	2: "두 번째 길을 마치고 돌아오셨군요. 이 집 앞마당까지 소문이 먼저 왔습니다.",
	3: "벌써 세 번째 길입니다. 길손들이 이 집을 '그 사람이 머무는 곳'이라 부릅니다.",
	4: "네 번째 길을 마치셨네요. 이제 이 집은 마을 사람들에게도 든든한 기둥입니다.",
	5: "다섯 번째 길까지 오셨습니다. 마지막 길이 머지않았다는 걸 모두가 압니다.",
}


static func guide_name() -> String:
	return String(GUIDES.get(GameState.class_id, "안내인"))


## 지금 보여 줄 소식 한 줄(거점 건물 화면 설명 아래에 붙는다)
static func news_line() -> String:
	var gs := GameState
	var g := guide_name()
	if report_due() > 0:
		return "%s: 어서 오세요! %d장 이야기를 들려주세요. [★ 거점 보고]에서 기다리고 있었습니다." % [g, report_due()]
	var soon := 0
	for cid in gs.dispatch.keys():
		if OutpostSystem.days_left(String(cid)) <= 1:
			soon += 1
	if soon > 0:
		return "%s: 파견 나간 분 %d명이 곧 돌아옵니다. 마당에 자리를 마련해 두었어요." % [g, soon]
	if not gs.dispatch.is_empty():
		return "%s: 파견 나간 분들이 길에서 열심히 지내고 있다는 전갈이 왔습니다." % g
	if gs.showcase.size() >= 3:
		return "%s: 진열실 답사록을 보러 오는 길손이 늘었습니다. 소문이 퍼지고 있어요." % g
	return "%s: %s" % [g, String(NEWS_IDLE[gs.day() % NEWS_IDLE.size()])]


## ---- 동료 안부 (하루 한 번씩, 동료마다)
static func chat_candidates() -> Array:
	var out := []
	for cid in GameState.companions.keys():
		out.append(String(cid))
	return out


static func chatted_today(cid: String) -> bool:
	return int(GameState.flags.get("home_chat:" + cid, -1)) == GameState.day()


static func chat_open_count() -> int:
	var n := 0
	for cid in chat_candidates():
		if not chatted_today(String(cid)):
			n += 1
	return n


static func chat_tier(cid: String) -> int:
	var b := CompanionSystem.bond_of(cid)
	return 0 if b < 30 else (1 if b < 60 else 2)


## 한 명과 안부를 나눈다. 반환: 오류 문구("" 이면 성공). 대사는 알림(로그)에 남는다.
static func chat(cid: String) -> String:
	var gs := GameState
	if not gs.companions.has(cid):
		return "동료가 아닙니다"
	if chatted_today(cid):
		return "오늘은 이미 안부를 나눴습니다"
	var pools := [CHAT_LOW, CHAT_MID, CHAT_HIGH]
	var pool: Array = pools[chat_tier(cid)]
	var nm := DataDB.display_name(cid)
	var line := String(pool[(gs.day() + cid.length()) % pool.size()]).replace("{name}", nm)
	gs.flags["home_chat:" + cid] = gs.day()
	var before := CompanionSystem.bond_of(cid)
	CompanionSystem.add_bond(cid, 2, "거점 안부")
	gs.note("【거점 안부】 %s (친밀도 %d → %d)" % [line, before, CompanionSystem.bond_of(cid)])
	return ""


## ---- 장 마무리 보고 (2~5장)
static func on_chapter_done(eid: String, new_chapter: int) -> void:
	var gs := GameState
	if not eid.begins_with("ev_main_") or not OutpostSystem.has_home():
		return
	if new_chapter < 2 or new_chapter > 5:
		return
	if int(gs.flags.get("report_done", 1)) >= new_chapter:
		return
	gs.flags["report_due"] = new_chapter
	gs.note("【거점 보고】 %d장을 마쳤습니다. 거점(%s)에 돌아가 소식을 전하면 작은 보답이 있습니다." % [new_chapter, OutpostSystem.home_name()])


static func report_due() -> int:
	return int(GameState.flags.get("report_due", 0))


static func stash_bonus() -> int:
	return maxi(0, int(GameState.flags.get("report_done", 1)) - 1) * REPORT_STASH_BONUS


## 보고하고 보답을 받는다. 반환: 오류 문구
static func report() -> String:
	var gs := GameState
	var ch := report_due()
	if ch <= 0:
		return "전할 보고가 없습니다"
	if not OutpostSystem.at_home():
		return "거점 건물에서만 보고할 수 있습니다"
	gs.flags["report_done"] = maxi(int(gs.flags.get("report_done", 1)), ch)
	gs.flags.erase("report_due")
	gs.add_reputation(REPORT_REP, gs.current_region)
	gs.note("【거점 보고】 %s: %s" % [guide_name(), String(REPORTS.get(ch, "수고하셨습니다."))])
	gs.note("보답: 명성 +%d · 보관함 칸 +%d (모두 %d칸)" % [REPORT_REP, REPORT_STASH_BONUS, OutpostSystem.stash_capacity()])
	gs.stats_changed.emit()
	return ""
