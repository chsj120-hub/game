extends SceneTree
## 지나는 거점: 묻지 않고 지나가고, [들르기]를 눌러 두면 들어가며, 대화가 생기면 마친 뒤 가던 길을 잇는다
##   godot --headless --path . -s tests/visit_stop_test.gd

var main
var gs
var fails := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  %s: %s" % ["PASS" if ok else "FAIL", what])
	fails += 0 if ok else 1


func _wait(cond: Callable, sec := 15.0) -> bool:
	var till := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < till:
		if cond.call():
			return true
		await process_frame
	return false


## 걷는 동안 우연한 조우·장면이 끼지 않게 둘 다 막아 둔다
func _quiet() -> void:
	gs.dialogue_queue.clear()
	gs.reveal_queue.clear()
	if main.dlg != null:
		main.dlg.queue_free()
		main.dlg = null


## 첫 거점까지 가는 두 구간만 떼어 낸다(가운데가 거점인 길)
func _legs() -> Array:
	var DB = root.get_node("/root/DataDB")
	var hub := "ND_02_CITY_HANYANGGYEONGJO"
	for a in DB.neighbors(hub):
		for b in DB.neighbors(hub):
			if a["to"] != b["to"] and a["kind"] != "ferry" and b["kind"] != "ferry":
				var one: Dictionary = a.duplicate(true)
				one["from"] = a["to"]
				one["to"] = hub
				one["li"] = 4.0
				var two: Dictionary = b.duplicate(true)
				two["from"] = hub
				two["li"] = 4.0
				return [one, two]
	return []


func _go() -> void:
	_quiet()
	main._close_menu()
	gs.road_event_cd = gs.minutes + 99999
	gs.flags["enc_grace_until"] = gs.minutes + 99999
	var legs := _legs()
	gs.current_node = legs[0]["from"]
	gs.current_region = root.get_node("/root/DataDB").region_of_node(gs.current_node)
	main.city.hide()
	main.traveler.start(legs)


func _run() -> void:
	await process_frame
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 6:
		await process_frame
	gs = root.get_node("/root/GameState")
	root.get_node("/root/Settings").data["tutorial"] = false
	load("res://scripts/systems/NewGameSetup.gd").new_game("cls_merchant")
	main.title_active = false
	main.title_view.hide()
	main.opening_seq.hide()
	main.story_wait = 99999.0
	var hub := "ND_02_CITY_HANYANGGYEONGJO"
	var tr = main.traveler

	_go()
	await process_frame
	_quiet()
	await process_frame
	check(tr.next_stop().get("id", "") == hub, "걷는 동안 다음 거점을 안다")
	check(main.visit_btn.visible and "들르기" in main.visit_btn.text, "[들르기] 단추가 보인다 (%s)" % main.visit_btn.text)
	main.visit_btn.pressed.emit()
	check(tr.visit == hub, "누르면 들르기로 한다")
	main.visit_btn.pressed.emit()
	check(tr.visit == "", "다시 누르면 취소한다")
	main.visit_btn.pressed.emit()
	check(await _wait(func(): return gs.inside_node), "골라 둔 거점에 바로 들어간다")
	check(gs.current_node == hub and not tr.moving, "그 거점에서 멈췄다")

	_go()
	await process_frame
	_quiet()
	while tr.leg_i == 0 and tr.moving:
		gs.dialogue_queue.clear()
		if tr.leg_px > 70.0:
			gs.request_dialogue({"title": "시험", "lines": [{"who": "hero", "text": "지나는 길이다."}]})
			tr.leg_px = 99999.0
		await process_frame
	check(tr.talk_pause and not tr.moving and not gs.inside_node and not main.menu.visible, "지나는 거점에서 생긴 대화 앞에서만 멈춘다")
	check(await _wait(func(): return main.dlg != null, 4.0), "그 대화가 열린다")
	_quiet()
	check(await _wait(func(): return tr.moving, 4.0), "대화를 마치면 가던 길을 잇는다")
	gs.dialogue_queue.clear()
	check(await _wait(func(): return gs.inside_node), "목적지에서는 묻지 않고 들어간다")
	check(gs.current_node != hub and not main.visit_btn.visible, "끝까지 갔고 단추는 사라졌다")
	print("[VISIT] ", "실패 %d" % fails if fails else "모두 통과")
	quit(1 if fails else 0)
