extends SceneTree
## CLAUDE_FIX_PLAN 2단계(Medium/Low + 렌더링·메모리) 회귀 검사
## godot --headless --path . -s tests/fix_stage2_test.gd   (실패 시 exit 1)

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[FIX2] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var st = root.get_node("/root/Settings")
	var assets = root.get_node("/root/Assets")
	var SS = load("res://scripts/systems/SurvivalSystem.gd")
	var TS = load("res://scripts/systems/TradeSystem.gd")
	var HS = load("res://scripts/systems/HeritageSystem.gd")
	var Side = load("res://scripts/systems/SideSystems.gd")
	var FP = load("res://scripts/world/FreePath.gd")
	st.data["tutorial"] = false
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	main._close_menu()

	# M1: 마지막 1개 음식 — 신선도 반영
	var food := ""
	for f in db.table("04_food_staples.json", "foods"):
		if float(f.get("satiety", 0)) > 0:
			food = String(f["id"])
			break
	if food != "":
		gs.inventory.erase(food)
		gs.add_item(food, 1)
		gs.freshness[food] = 50.0
		gs.satiety = 0.0
		SS.eat(food)
		var sat := float(db.get_row(food)["satiety"])
		check(absf(gs.satiety - minf(100.0, sat * 0.5)) < 0.01, "M1 마지막 1개 신선도 50%% → 포만 %.1f (기대 %.1f)" % [gs.satiety, minf(100.0, sat * 0.5)])

	# M2: 주막 후송 → 들판 좌표 해제
	gs.field_pos = Vector2(10, 10)
	gs.inside_node = false
	SS.rescue_to_inn()
	check(gs.field_pos == Vector2.INF, "M2 후송 후 field_pos = INF")

	# M3: Settings 깊은 복사·정수 캐스팅
	st.data["tutorial_seen"]["x"] = true
	check(not st.DEFAULTS["tutorial_seen"].has("x"), "M3 DEFAULTS 중첩 사전이 공유되지 않음")
	st.data["tutorial_seen"].erase("x")
	st.save_settings()
	st.load_settings()
	check(typeof(st.data["log_lines"]) == TYPE_INT, "M3 log_lines 정수로 불러옴")

	# M4: 탁본·화첩 카운트에서 기록 키 제외
	gs.takbon = {"1": 1, "_complete": 2}
	gs.hwacheop = {"a": 1, "b@n": 1, "_complete": 2}
	check(Side.takbon_count() == 1 and Side.hwacheop_count() == 1, "M4 탁본 %d · 화첩 %d (기록 키 제외)" % [Side.takbon_count(), Side.hwacheop_count()])

	# M8: 유산 재도전 쿨다운은 유산별
	var hers: Array = db.heritages_at(gs.current_node)
	if hers.size() > 0:
		var hid := String(hers[0]["id"]) if hers[0] is Dictionary else String(hers[0])
		gs.investigate_retry = {gs.current_node: gs.minutes + 999}
		var why: String = HS.can_visit(hid)
		check(not ("반나절" in why), "M8 거점 키 쿨다운은 다른 유산을 막지 않음 (%s)" % (why if why != "" else "가능"))

	# P2: FreePath 격자 LRU 상한
	for r in ["MAP_01", "MAP_02", "MAP_03", "MAP_04", "MAP_05", "MAP_17"]:
		FP._grid(r)
	check(FP._grids.size() <= FP.GRID_CACHE_MAX and FP._grids.has("MAP_17"), "P2 격자 캐시 %d개 (상한 %d)" % [FP._grids.size(), FP.GRID_CACHE_MAX])

	# P3: 큰 텍스처 LRU 상한
	for r in db.table("regions.json", "regions"):
		assets.region_map(String(r["id"]))
	check(assets._big_order.size() <= assets.BIG_MAX, "P3 큰 텍스처 캐시 %d장 (상한 %d)" % [assets._big_order.size(), assets.BIG_MAX])

	# P4: 지난 장 주기 키 정리
	gs.market_cycle = {"X:0:a": 3, "sold:X:0:a": 2, "X:%d:a" % TS.market_cycle_id(): 1}
	TS._pruned_cycle = -1
	gs.minutes += 20 * 24 * 60  # 20일 뒤
	TS.prune_market_cycles()
	check(not gs.market_cycle.has("X:0:a") and not gs.market_cycle.has("sold:X:0:a"), "P4 오래된 market_cycle 키 정리 (남은 %d)" % gs.market_cycle.size())

	# P4: 탁본 미니게임 그리기(덮개 텍스처)
	var RM = load("res://scripts/minigames/RubbingMinigame.gd")
	var rm = RM.new()
	rm.params = {"sheet": 1}
	rm.size = Vector2(1920, 720)
	root.add_child(rm)
	await process_frame
	await process_frame
	check(rm._cover_tex != null, "P4 탁본 덮개 텍스처 1장으로 그림")
	rm.queue_free()

	# P4: 거점 화면이 보이면 들판 리드로우 멈춤 설정
	check(main.field.covers.size() == 2, "P4 들판 화면 덮개 연결")
	print("[FIX2] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
