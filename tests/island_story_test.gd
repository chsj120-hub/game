extends SceneTree
## 섬 이야기 세 편을 실제 길로 끝까지: 항구에서 듣기 → 뱃길 단추 → 섬에 닿기 → 단계 → 선택 → 보상
## 섬을 미리 밝혀 두지 않는다. 이야기를 들은 것만으로 배가 떠야 한다.
##   godot --headless --path . -s tests/island_story_test.gd

var _ok := 0
var _ng := 0


func _check(c: bool, name: String) -> void:
	if c:
		_ok += 1
	else:
		_ng += 1
		print("FAIL: ", name)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var gs = root.get_node("GameState")
	var db = root.get_node("DataDB")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var TR = load("res://scripts/systems/TradeSystem.gd")
	var Flow = load("res://scripts/ui/RevealFlow.gd")
	main.title_active = false
	main.title_view.hide()
	var goods := {"ev_island_chuja": "sp_chuja_myeolchijeot", "ev_island_heuksan": "sp_heuksan_hongeo", "ev_island_baengnyeong": "sp_baengnyeong_jayeom"}
	for eid in goods:
		var stages: Array = db.get_row(eid)["stages"]
		var isle := String(stages[1]["node"])
		for ch in stages[-1]["choices"]:
			var tag := "%s/%s" % [eid, ch["id"]]
			gs.new_game("cls_eosa")
			gs.tutorial_id = ""
			main.in_battle = true  # 대화 창이 저절로 뜨지 않게 하고, 줄에서 하나씩 꺼내 답한다
			gs.weather = "clear"
			gs.money = 3000
			for k in ["sang", "sa", "gong"]:
				gs.knowledge[k] = 3
			gs.current_node = String(stages[0]["node"])
			gs.current_region = db.region_of_node(gs.current_node)
			_check(not gs.node_visible(isle), "%s 섬은 아직 모른다" % tag)
			gs.events_state.clear()
			ES.on_node(gs.current_node)
			_check(ES.is_offered(eid) and ES.actionable_here().any(func(a): return a["eid"] == eid), "%s 항구에서 제안" % tag)
			gs.dialogue_queue.clear()
			main._event_stage(eid)
			_answer(gs, "accept")
			_answer(gs, "")
			_check(String(ES.current_stage(eid).get("node", "")) == isle, "%s 다음은 섬" % tag)
			# 뱃길 목록의 진짜 단추를 누른다
			main.in_battle = false
			gs.dialogue_queue.clear()
			gs.reveal_queue.clear()
			main._open_ferry()
			var btn: Button = null
			for b in main.menu_list.find_children("*", "Button", true, false):
				if not b.disabled and b.text.begins_with(db.display_name(isle) + " 행"):
					btn = b
			_check(btn != null, "%s 뱃길 단추" % tag)
			if btn == null:
				continue
			btn.pressed.emit()
			await process_frame
			_check(gs.current_node == isle, "%s 섬에 닿는다 (%s)" % [tag, gs.current_node])
			_check(gs.node_visible(isle), "%s 닿으면 지도에 남는다" % tag)
			main.in_battle = true
			for t in 6:
				await process_frame
				for c in main.overlay.get_children():
					if c.has_method("_waves") or String(c.get_script().resource_path if c.get_script() else "").ends_with("DiscoveryReveal.gd"):
						c._close()
			_check(not Flow.active(), "%s 뱃길 장면이 닫힌다" % tag)
			gs.dialogue_queue.clear()
			# 섬에서의 단계
			main._event_stage(eid)
			_answer(gs, "")
			var s: Dictionary = ES.current_stage(eid)
			gs.dialogue_queue.clear()
			main.in_battle = false
			main._event_stage(eid)
			main.in_battle = true
			_answer(gs, "")
			if String(s["action"]) == "battle":
				_check(main.battle.visible and String(main.battle.instance.get("event", "")) == eid, "%s 싸움이 열린다" % tag)
				main._on_battle_finished("victory", {"money": 0, "reputation": 0, "killed": [], "drops": []})
				main.in_battle = true
			else:
				await process_frame
				_check(int(gs.events_state[eid]["stage"]) == 2, "%s 놀이를 마쳐야 넘어간다" % tag)
				ES.resolve_stage(eid, {"ok": true})
			gs.dialogue_queue.clear()
			_check(String(ES.current_stage(eid).get("action", "")) == "choice", "%s 마지막은 선택" % tag)
			var n0: int = gs.count(goods[eid])
			main._event_stage(eid)
			_answer(gs, String(ch["id"]))
			_check(gs.count(goods[eid]) == n0 + int(ch["effects"]["give"][goods[eid]]), "%s 섬 물건을 받는다" % tag)
			_check(bool(gs.flags.get(String(ch["effects"]["flag"][0]), false)), "%s 표시" % tag)
			_check(String(ES.state(eid).get("status", "")) == "done", "%s 끝" % tag)
			# 돌아오는 배
			_check(db.neighbors(isle).any(func(l): return String(l["to"]) == String(stages[0]["node"]) and String(l["kind"]) == "ferry"), "%s 돌아오는 배" % tag)
	# 섬 물건은 한양에도 없다
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.current_region = "MAP_02"
	gs.rank = 5
	for good in goods.values():
		_check(not TR.shop_list().any(func(x): return String(x["id"]) == good), "%s 는 한양에 없다" % good)
	print("island_story_test 결과: %d 통과, %d 실패" % [_ok, _ng])
	quit(1 if _ng > 0 else 0)


## 줄 맨 앞 대화에 답한다
func _answer(gs, choice: String) -> void:
	if gs.dialogue_queue.is_empty():
		_check(false, "대화가 없다")
		return
	var e: Dictionary = gs.dialogue_queue.pop_front()
	if e.get("cb") is Callable and e["cb"].is_valid():
		e["cb"].call(choice)
