class_name DemoMode
extends RefCounted
## 체험 모드(제주 조천): 연북정 답사 → 미역 급한 주문 → 관덕정 문답 → 편지 자루를 찾는 싸움 → 편지 전하기 → 찾은 유산 보기.
## 시작 화면 [30분 체험]에서 고른다. 길잡이 글은 23_tutorial 의 tut_demo, 이야기는 본편과 같은 ev_her_n014 를 쓴다.
## flags.demo_mode 가 켜져 있는 동안 저장은 따로 쓴다(SaveSystem.save_path · NewGamePlusSystem.meta_path).

const FLAG := "demo_mode"
const END_FLAG := "demo_end"
const TUT := "tut_demo"
const EVENT := "ev_her_n014"
const HOME := "ND_17_TOWN_JOCHEON"
const PAVILION := "her_n014"  # 연북정
const HALL := "her_n003"      # 관덕정
const GEAR := ["eq_w2_brass_flail", "eq_a2_blue_dopo", "eq_s2_deer_hye", "eq_c1_hopae"]
const SUPPLIES := {"hr_ungdam": 3, "food_geonryang": 5}
## 제주목 객주의 급한 주문. MarketEventSystem.ensure_cycle 이 상단 계약과 함께 올린다
const ORDER := {"demo": {"id": "demo", "name": "제주목 객주의 급한 주문", "region": "MAP_17", "node": "ND_17_CITY_JEJUMOKJEJUEUPSEONG",
	"item_id": "sp_jeju_miyeok", "qty": 10, "reward_mult": 2.5, "rep_bonus": 60, "done": false}}


static func on() -> bool:
	return bool(GameState.flags.get(FLAG, false))


static func set_on(v: bool) -> void:
	if v:
		GameState.flags[FLAG] = true
	else:
		GameState.flags.erase(FLAG)


static func begin() -> void:
	var gs := GameState
	gs.new_game("cls_merchant", "sc_jeju_mandeok")
	set_on(true)
	gs.tutorial_id = TUT
	gs.tutorial_step = 0
	var seen: Dictionary = Dictionary(Settings.get_value("tutorial_seen")).duplicate()  # 다음 사람도 처음부터 안내를 듣는다
	for st in TutorialSystem.steps(TUT):
		seen.erase(String(st["id"]))
	Settings.set_value("tutorial_seen", seen)
	gs.rank = 2  # 2등급 장비를 들 수 있는 신분에서 시작한다
	gs.reputation = maxi(gs.reputation, Balance.rank_threshold(2))
	for id in GEAR:
		gs.add_item(id, 1)
		gs.equip(id)
	for id in SUPPLIES:
		gs.add_item(id, SUPPLIES[id])
	for id in [PAVILION, HALL]:
		gs.flags["her_rev:" + id] = true
	gs.rival_state = {}
	MarketEventSystem.ensure_cycle()
	QuickStart.heal()


static func opening() -> Dictionary:
	return {"bg": HOME, "cast": ["hero", "npc:guide:복순"], "title": "조천 포구의 하루", "key": "opening:demo", "lines": OpeningSequence.DISCLAIMER_LINES + [
		{"who": "narration", "text": "정조 임금 때 제주 조천 포구. 뭍으로 가는 배는 모두 여기서 바람을 기다린다."},
		{"who": "npc:guide:복순@cheer", "text": "만덕 언니! 오늘은 물길이 잔잔해요. 장사하기 좋은 날이에요."},
		{"who": "hero", "text": "저 정자에 선 분은 누구니? 아침부터 꼼짝을 않는구나."},
		{"who": "npc:guide:복순@sad", "text": "유배 온 심 선비예요. 어머니 소식이 온다던 배를 기다린대요. 벌써 사흘째 북쪽만 보고 계세요."}]}


## 체험에서는 정해진 이야기 하나만 연다. 관덕정 문답을 마친 뒤 조천에 오면 시작한다
static func check_events() -> void:
	var gs := GameState
	if gs.heritage_state.has(HALL) and gs.current_node == HOME and not gs.events_state.has(EVENT):
		EventSystem.start(EVENT)


## 급한 주문에 쓸 미역을 아직 사지 않았는가
static func buying() -> bool:
	return on() and String(TutorialSystem.current().get("id", "")) == "tut_demo_02"


static func finished() -> bool:
	return on() and String(GameState.events_state.get(EVENT, {}).get("status", "")) == "done" and not GameState.flags.has(END_FLAG)


## 마지막 장면: 오늘 찾은 유산과 지금 가 볼 수 있는 곳, 지어낸 부분을 알린다
static func ending() -> Dictionary:
	var gs := GameState
	gs.flags[END_FLAG] = true
	var lines := [
		{"who": "narration", "text": "해가 기울도록 선비는 정자에 있었다. 그래도 이제 북쪽만 보고 있지는 않았다."},
		{"who": "npc:guide:복순", "text": "언니, 오늘 우리가 찾은 곳들을 적어 두었어요."}]
	for h in DataDB.heritage_list():
		var id := String(h["id"])
		if not gs.heritage_state.has(id):
			continue
		var pd: Dictionary = h.get("public_data", {})
		var where := String(pd.get("address", ""))
		var kind := " (%s)" % pd["official_kind"] if String(pd.get("relation", "")) == "same" else ""
		lines.append({"who": "narration", "text": "【%s】%s\n%s" % [h["name"], kind, "지금 %s에 가면 볼 수 있습니다." % where if where != "" and kind != "" else String(h.get("desc", ""))]})
	lines.append({"who": "narration", "text": "해녀들이 입던 물소중이와 전복을 따던 빗창은 제주 민속자연사박물관이 간직하고 있습니다."})
	lines.append({"who": "narration", "text": "연북정과 관덕정은 지금도 제주에 서 있습니다. 심 선비와 막봉, 고 할망의 이야기는 그곳에서 뭍을 바라보던 사람들을 떠올리며 지어냈습니다."})
	lines.append({"who": "narration", "text": "본편에서는 세 주인공이 팔도를 걸으며 국가유산청 기록과 이어진 유산 %d건과 그곳의 이야기를 만납니다. 체험은 여기까지입니다." % DataDB.heritage_list().filter(func(h): return String(h.get("public_data", {}).get("relation", "")) != "").size()})
	return {"bg": HOME, "cast": ["hero", "npc:guide:복순"], "lines": lines, "title": "북쪽을 그리는 정자", "key": "demo_end",
		"choices": [{"id": "home", "text": "처음 화면으로 돌아간다"}, {"id": "stay", "text": "제주를 조금 더 둘러본다"}]}
