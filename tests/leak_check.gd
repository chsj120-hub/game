extends SceneTree
## 메모리 누수 점검: 같은 화면을 여러 번 열고 닫고, 전투를 여러 번 시작·종료한 뒤 노드·객체·리소스 수가 계속 늘어나는지 본다.
## 결과: [LEAK] 줄에 단계별 증가량. 증가량이 ROUND_TOL 보다 크면 실패.
const ROUNDS := 12
const TOL_NODES := 12      ## 한 번의 사이클 안에서 허용하는 노드 증가(캐시·토스트 등)
var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _snap() -> Dictionary:
	return {"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "orphan": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "res": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))}


func _cycle(name: String, f: Callable) -> void:
	for i in 3:  # 워밍업(캐시 채우기)
		await f.call()
	for i in 3:
		await process_frame
	var a := _snap()
	for i in ROUNDS:
		await f.call()
	for i in 5:
		await process_frame
	var b := _snap()
	var dn: int = b["nodes"] - a["nodes"]
	var dor: int = b["orphan"] - a["orphan"]
	var dob: int = b["objects"] - a["objects"]
	var ok := dn <= TOL_NODES and dor <= 3
	if not ok:
		fail = true
	print("[LEAK] ", ("✓ " if ok else "✗ "), name, "  노드 %+d · 고아노드 %+d · 객체 %+d · 리소스 %+d  (%d회)" % [dn, dor, dob, b["res"] - a["res"], ROUNDS])


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	main._new_game("cls_merchant")
	await create_timer(0.5).timeout
	gs.money = 100000
	var home := ""
	for nd in root.get_node("/root/DataDB").nodes_in("MAP_02"):
		if "gaekju" in nd.get("facilities", []):
			home = String(nd["id"])
			break
	gs.current_node = home
	var base := _snap()
	print("[LEAK] 시작: 노드 %d · 고아 %d · 객체 %d · 리소스 %d" % [base["nodes"], base["orphan"], base["objects"], base["res"]])
	var screens := {"배낭": "_open_bag", "장비": "_open_equip", "도감": "_open_codex", "퀘스트": "_open_quests", "동료 막사": "_open_party", "지식": "_open_knowledge",
		"시설 목록": "_open_facilities", "무역": "_open_trade", "야영": "_open_camp", "행적 장부": "_open_events"}
	for k in screens.keys():
		var fn: String = screens[k]
		await _cycle(k, func():
			main.call(fn)
			await process_frame
			main._close_all_modals()
			await process_frame)
	await _cycle("거점 파견소 메뉴", func():
		main._open_outpost("gaekju")
		await process_frame
		main._close_all_modals()
		await process_frame)
	await _cycle("전투 시작·종료", func():
		main._begin_battle({"id": "WAVE_001", "name": "t", "waves": [["en_tiger"]], "dlg_bg": gs.current_node}, "")
		await create_timer(0.3).timeout
		main.battle.hide()
		main.battle.queue_redraw()
		await process_frame)
	var fin := _snap()
	print("[LEAK] 종료: 노드 %d(%+d) · 고아 %d(%+d) · 객체 %d(%+d) · 리소스 %d(%+d)" % [fin["nodes"], fin["nodes"] - base["nodes"], fin["orphan"], fin["orphan"] - base["orphan"],
		fin["objects"], fin["objects"] - base["objects"], fin["res"], fin["res"] - base["res"]])
	print("[LEAK] ", "FAIL" if fail else "PASS")
	quit(1 if fail else 0)
