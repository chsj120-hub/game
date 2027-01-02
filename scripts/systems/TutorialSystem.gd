class_name TutorialSystem
extends RefCounted
## 23 시트 튜토리얼: 시나리오가 지정한 묶음(tutorial)의 단계를 순서대로 안내한다.
## 단계 조건(cond)이 충족되면 자동으로 다음 단계로 넘어간다. ack 단계는 [다음] 버튼으로 넘긴다.
## 진행도는 GameState.tutorial_step(세이브 포함), 표시 여부는 Settings.tutorial.


static func steps(tid: String) -> Array:
	return DataDB.tutorial_steps(tid)


static func active() -> bool:
	return GameState.tutorial_id != "" and GameState.tutorial_step < steps(GameState.tutorial_id).size()


static func current() -> Dictionary:
	if not active():
		return {}
	return steps(GameState.tutorial_id)[GameState.tutorial_step]


## 조건 충족 여부
static func met(cond: Dictionary) -> bool:
	var gs := GameState
	match String(cond.get("type", "ack")):
		"ack":
			return false
		"counter":
			return int(gs.counters.get(String(cond["key"]), 0)) >= int(cond.get("n", 1))
		"visited":
			return gs.visited_nodes.size() >= int(cond.get("n", 1))
		"equipped":
			var worn := 0
			for sl in ["weapon", "armor", "shoes"]:
				if String(gs.equipped.get(sl, "")) != "":
					worn += 1
			return worn >= int(cond.get("n", 1))
		"at_node":
			return gs.current_node == String(cond["node"])
		"has_item":
			return gs.count(String(cond["item"])) >= int(cond.get("n", 1))
		"has_companion":
			return (gs.party.size() + gs.barracks.size()) >= int(cond.get("n", 1))
		"heritage":
			return gs.heritage_state.has(String(cond["id"]))
		"event_progress":
			var st: Dictionary = gs.events_state.get(String(cond["event"]), {})
			var done := int(st.get("stage", 0))
			if int(st.get("chapter", 0)) > 0 or String(st.get("status", "")) in ["done", "resolved_by_court"]:
				done = 999
			return done >= int(cond.get("n", 1))
	return false


## 현재 단계 조건을 확인해 넘길 수 있는 만큼 넘긴다. 넘겼으면 true
## 단계 안내를 이미 본 적 있는가(설정에 저장 — 새 게임에서도 처음 한 번만)
static func seen(st: Dictionary) -> bool:
	return Dictionary(Settings.get_value("tutorial_seen")).has(String(st.get("id", "")))


static func mark_seen() -> void:
	var st := current()
	if st.is_empty():
		return
	var d: Dictionary = Dictionary(Settings.get_value("tutorial_seen")).duplicate()
	d[String(st.get("id", ""))] = true
	Settings.set_value("tutorial_seen", d)


static func check() -> bool:
	var moved := false
	# 이미 읽은 [다음] 안내 단계는 다시 멈추지 않고 넘어감
	while active() and String(current().get("cond", {}).get("type", "")) == "ack" and seen(current()):
		advance()
		moved = true
	while active() and met(current().get("cond", {})):
		advance()
		moved = true
	return moved


static func advance() -> void:
	var gs := GameState
	var st := current()
	if st.is_empty():
		return
	gs.tutorial_step += 1
	gs.note("【안내 완료】 %s" % st.get("title", ""))
	if not active():
		gs.note("튜토리얼을 모두 마쳤습니다. [≡ 메뉴 → 도움말]에서 언제든 다시 볼 수 있습니다.")


static func skip_all() -> void:
	GameState.tutorial_step = steps(GameState.tutorial_id).size()
	GameState.note("튜토리얼을 건너뛰었습니다. [≡ 메뉴 → 도움말]에서 설명을 볼 수 있습니다.")


static func restart() -> void:
	if GameState.tutorial_id == "":
		GameState.tutorial_id = "tut_jeju"
	GameState.tutorial_step = 0
	Settings.set_value("tutorial_seen", {})  # 처음부터 다시 보기 = 읽음 표시도 초기화


## 길과 바다의 돌발 사건을 아직 막아 둘 때인가: 길잡이가 이끄는 동안과 체험
static func quiet_roads() -> bool:
	return DemoMode.on() or active()


## 지금 안내가 살피라고 한 유산인가(숨은 곳이어도 보이고, 틀려도 바로 다시 한다)
static func points_at(her_id: String) -> bool:
	var c: Dictionary = current().get("cond", {})
	return String(c.get("type", "")) == "heritage" and String(c.get("id", "")) == her_id


## 그곳에 들렀을 때 안내 인물이 일러 주는 한마디(at = 시설 id 또는 "field"). 해 본 일은 다시 말하지 않는다. 없으면 ""
static func tip(at: String) -> String:
	if GameState.tutorial_id == "" or DemoMode.on() or not bool(Settings.get_value("tutorial")):
		return ""
	for t in DataDB.table("23_tutorial.json", "tips"):
		if String(t["tutorial"]) != GameState.tutorial_id or not at in Array(t["at"]):
			continue
		if String(t.get("node", GameState.current_node)) != GameState.current_node or (t.get("relic", false) and HeritageSystem.pending().is_empty()):
			continue
		if not met(t["until"]):
			return String(t["text"])
	return ""


static func progress_text() -> String:
	if not active():
		return ""
	return "%d / %d" % [GameState.tutorial_step + 1, steps(GameState.tutorial_id).size()]
