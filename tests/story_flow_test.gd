extends SceneTree
## 본편 이야기가 저절로 이어지는 규칙(StoryFlow): 언제 시작하고, 언제 먼저 묻고, 언제 다시 열지 않는가
## 실행: godot --headless --path . -s tests/story_flow_test.gd

const EID := "ev_main_mandeok"
var main: Control
var gs
var db
var ES
var SF
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[STORY] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func wait(s := 0.9) -> void:
	await create_timer(s).timeout


## 떠 있는 대화를 고른 답으로 끝낸다
func answer(choice := "") -> void:
	var d = main.dlg
	if d != null:
		d.finished.emit(choice)
		d.queue_free()
	await process_frame


func stage(chapter: int, i: int) -> Dictionary:
	gs.dialogue_queue.clear()
	gs.events_state[EID] = {"status": "active", "chapter": chapter, "stage": i, "started": gs.day(), "money_mult": 1.0}
	return ES.current_stage(EID)


func go(node: String) -> void:
	main._close_menu()
	gs.inside_node = false
	await process_frame
	await process_frame
	gs.current_node = node
	gs.field_pos = Vector2.INF
	gs.inside_node = true
	gs.reveal_queue.clear()


func button(sub: String) -> Button:
	for b in main.city.side_list.get_children():
		if b is Button and sub in b.text:
			return b
	return null


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	ES = load("res://scripts/systems/EventSystem.gd")
	SF = load("res://scripts/ui/StoryFlow.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("cls_merchant", "sc_jeju_mandeok")
	main.opening_seq.hide()
	gs.dialogue_queue.clear()
	await process_frame
	await answer()
	gs.dialogue_queue.clear()
	gs.rank = 5
	gs.events_state.clear()
	main.traveler.set_process(false)

	# 대화: 들어가면 저절로 시작하고, 끝내면 다음으로 간다
	var s := stage(0, 0)
	await go(String(s["node"]))
	await wait()
	check(main.dlg != null, "본편 대화는 들어가면 저절로 시작한다")
	await answer()
	check(int(ES.state(EID)["stage"]) == 1, "대화를 마치면 다음 단계로 간다")

	# 선택을 미루면 그 방문에는 다시 열리지 않고 단추로 남는다. 다시 들르면 이어진다
	s = stage(0, 1)
	await go(String(s["node"]))
	await wait()
	check(main.dlg != null, "선택 장면도 저절로 시작한다")
	await answer("")
	await wait()
	check(main.dlg == null, "미룬 장면은 그 방문에 다시 열리지 않는다")
	check(button("육지 장사꾼에게 말 걸기") != null, "미룬 장면은 거점 화면 단추로 남는다")
	main._open_facility("jumak")
	await wait()
	check(main.dlg == null, "시설 창을 여는 동안에는 이야기가 끼어들지 않는다")
	main._close_menu()
	await wait()
	button("육지 장사꾼에게 말 걸기").pressed.emit()
	for i in 3:
		await process_frame
	check(main.dlg != null, "단추를 누르면 바로 대화가 시작된다")
	await answer("")
	await go(String(s["node"]))
	await wait()
	check(main.dlg != null, "다시 들르면 저절로 이어진다")
	await answer("fair")
	await wait()
	check(main.dlg != null and int(ES.state(EID)["stage"]) == 2, "같은 곳의 다음 단계는 이어서 시작한다")
	await answer()
	check(int(ES.state(EID).get("chapter", 0)) == 1, "1장이 끝난다")

	# 물건 건네기: 모자라면 까닭만 보이고, 갖추면 먼저 묻는다
	s = stage(1, 0)
	check(String(s["action"]) == "deliver", "2장 첫 단계는 물건 건네기")
	gs.inventory.erase(String(s["item"]))
	await go(String(s["node"]))
	await wait()
	check(main.dlg == null, "물건이 모자라면 시작하지 않는다")
	var b := button("0/%d개 필요" % int(s["qty"]))
	check(b != null and b.disabled, "모자란 물건을 단추에 적어 둔다")
	gs.add_item(String(s["item"]), int(s["qty"]))
	await wait()
	check(main.dlg != null, "물건을 갖추면 건넬지 묻는다")
	await answer("later")
	await wait()
	check(main.dlg == null and gs.count(String(s["item"])) == int(s["qty"]), "나중에를 고르면 물건을 가져가지 않는다")

	# 싸움: 먼저 묻고, 미루면 단추로 남는다
	var found := false
	for ch in 5:
		var stages: Array = db.get_row(EID)["chapters"][ch]["stages"]
		for i in stages.size():
			if String(stages[i]["action"]) == "battle" and not found:
				found = true
				s = stage(ch, i)
	check(found, "본편에 싸움 단계가 있다")
	await go(String(s["node"]))
	await wait()
	check(main.dlg != null and not main.in_battle, "싸움은 바로 붙지 않고 먼저 묻는다")
	await answer("later")
	await wait()
	check(main.dlg == null and not main.in_battle and button("맞서러 나서기") != null, "채비하러 물러나면 단추로 남는다")

	# 신분이 모자라면 시작하지 않고, 오르면 이어진다
	s = stage(4, 0)
	gs.rank = 1
	await go(String(s["node"]))
	await wait()
	check(main.dlg == null and button("신분 Rank") != null and button("신분 Rank").disabled, "신분이 모자라면 까닭만 보인다")
	gs.rank = 5
	await wait()
	check(main.dlg != null, "신분이 오르면 그 자리에서 이어진다")
	await answer()

	# 곁가지 이야기는 저절로 열지 않는다
	gs.events_state.clear()
	gs.dialogue_queue.clear()
	var side := ""
	for e in db.events():
		if String(e.get("type", "")) != "main" and not e.get("stages", []).is_empty() and String(e["stages"][0].get("node", "")) == "ND_17_CITY_JEJUMOKJEJUEUPSEONG":
			side = String(e["id"])
			break
	await go("ND_17_CITY_JEJUMOKJEJUEUPSEONG")
	await process_frame
	gs.events_state.clear()
	gs.events_state[side] = {"status": "active", "stage": 0, "started": gs.day(), "money_mult": 1.0}
	await wait()
	check(side != "" and main.dlg == null, "곁가지 이야기는 저절로 열리지 않는다 (%s)" % side)
	print("[STORY] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
