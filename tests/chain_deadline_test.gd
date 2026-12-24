extends SceneTree
## 기한이 지나 끝난 이야기도 연작 다음 편이 열리는지 검사
## godot --headless --path . -s tests/chain_deadline_test.gd

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[CHAIN] ", ("OK " if ok else "NG ") + what)
	if not ok:
		fail = true


func _expire(gs, ES, eid: String) -> void:
	gs.events_state[eid] = {"status": "active", "stage": 0, "started": gs.day() - 100, "money_mult": 1.0}
	ES.daily(gs.day())


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	var DataDB = root.get_node("/root/DataDB")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var CE = load("res://scripts/systems/ConditionEval.gd")
	main._new_game("merchant", "sc_jeju_mandeok")
	await process_frame

	# 간소 마무리: 연작 표시는 서고 갈래 표시는 안 선다
	gs.flags.erase("fl_m1a_done")
	_expire(gs, ES, "ev_her_n231")
	check(String(gs.events_state["ev_her_n231"].get("status", "")) == "done", "주춧돌 값이 기한으로 끝남")
	check(bool(gs.flags.get("fl_m1a_done", false)), "기한 마무리에도 완료 표시")
	for f in ["fl_m1a_back", "fl_m1a_river", "fl_m1a_craft", "fl_m1a_inn"]:
		check(not gs.flags.has(f), "갈래 표시 없음 " + f)
	var need: Dictionary = {"req_flag": DataDB.get_row("ev_her_023")["trigger"]["req_flag"]}
	check(CE.check(need) == "", "개성 이야기의 앞 조건 충족")

	# 관아 수습(low_reward 없음)도 같다
	gs.flags.clear()
	var court := ""
	for e in DataDB.events():
		if String(e["id"]) == "ev_her_228":
			court = "ev_her_228"
	if court != "":
		_expire(gs, ES, court)
		check(bool(gs.flags.get("fl_jn_ep1_done", false)), "관아 수습에도 완료 표시")

	# 모든 연작 조건은 어느 앞 편의 기한 마무리로도 세워진다
	gs.flags.clear()
	var needed := {}
	for e in DataDB.events():
		var f := String(e.get("trigger", {}).get("req_flag", ""))
		if f != "":
			needed[f] = true
	for e in DataDB.events():
		if String(e.get("type", "")) != "main":
			ES._grant_chain_flags(e)
	var lost := []
	for f in needed:
		if not gs.flags.has(f):
			lost.append(f)
	check(lost.is_empty(), "연작 조건 %d개 모두 세워짐 (빠짐 %s)" % [needed.size(), str(lost.slice(0, 8))])

	print("[CHAIN] ", "FAIL" if fail else "PASS")
	quit(1 if fail else 0)
