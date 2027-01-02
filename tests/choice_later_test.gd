extends SceneTree
## 고른 답의 뒷이야기(20_events: 단계 later{who,nodes,days} + 선택지 later) — EventSystem.play_later
## godot --headless --path . -s tests/choice_later_test.gd

var fail := false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[LATER] ", ("✓ " if ok else "✗ FAIL ") + what)
	if not ok:
		fail = true


func _run() -> void:
	await process_frame
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var NG = load("res://scripts/systems/NewGameSetup.gd")
	NG.new_game("cls_merchant", "sc_jeju_mandeok")
	root.get_node("/root/Settings").data["tutorial"] = false
	gs.tutorial_id = ""
	gs.dialogue_queue.clear()
	gs.minutes = 60 * 1440
	var day: int = gs.day()
	var n := 0
	var bad := []
	for e in db.table("20_events.json", "events"):
		for i in e["stages"].size():
			var s: Dictionary = e["stages"][i]
			if not s.has("later"):
				continue
			var eid := String(e["id"])
			var key := "choice:%s:%d" % [eid, i]
			var days := int(s["later"]["days"])
			for c in s["choices"]:
				for node in s["later"]["nodes"]:
					n += 1
					var id := "%s/%s@%s" % [eid, c["id"], node]
					gs.events_state.clear()
					gs.banter_seen.clear()
					gs.dialogue_queue.clear()
					gs.current_node = node
					gs.flags[key] = c["id"]
					gs.events_state[eid] = {"status": "done", "stage": e["stages"].size(), "done_day": day - days + 1}
					if ES.play_later():
						bad.append(id + " 너무 이르다")
					gs.events_state[eid]["done_day"] = day - days
					gs.dialogue_queue.append({"dialogue": {}})
					if ES.play_later() or not gs.banter_seen.is_empty():
						bad.append(id + " 다른 대화를 밀어냄")
					gs.dialogue_queue.clear()
					if not ES.play_later() or gs.dialogue_queue.size() != 1 or String(gs.dialogue_queue[0]["dialogue"]["lines"][0]["text"]) != String(c["later"]):
						bad.append(id + " 맞는 말이 아님")
					gs.dialogue_queue.clear()
					if ES.play_later():
						bad.append(id + " 두 번 나옴")
			# 기한이 지나 고르지 못했으면 나오지 않는다
			gs.flags.erase(key)
			gs.banter_seen.clear()
			if ES.play_later():
				bad.append(eid + " 고르지 않았는데 나옴")
	check(n >= 85 and bad.is_empty(), "뒷이야기 %d번: 날이 차면 한 번만, 고른 답에 맞는 말이 나온다 (어긋남: %s)" % [n, bad])
	# 실제로 마을에 들어섰을 때
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main._new_game("cls_merchant", "sc_jeju_mandeok")
	gs.tutorial_id = ""
	gs.minutes = 60 * 1440
	gs.events_state.clear()
	gs.dialogue_queue.clear()
	gs.current_node = "ND_17_TOWN_JOCHEON"
	gs.flags["choice:ev_jeju_folklore_side:1"] = "sa_way"
	gs.events_state["ev_jeju_folklore_side"] = {"status": "done", "stage": 2, "done_day": gs.day() - 30}
	main._enter_node()
	check(gs.banter_seen.has("later:ev_jeju_folklore_side"), "마을에 들어서면 뒷이야기가 대기열에 오른다")
	# 저장하고 불러와도 다시 나오지 않는다
	var data: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.banter_seen = {}
	gs.deserialize_state(data)
	gs.dialogue_queue.clear()
	check(gs.banter_seen.has("later:ev_jeju_folklore_side") and not ES.play_later(), "불러온 뒤에도 한 번만 나온다")
	print("[LATER] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
