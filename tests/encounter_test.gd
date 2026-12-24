extends SceneTree
## 적 등장 규칙: 정예 간격과 연속 금지

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("[ENC] %s %s" % ["✓" if ok else "✗", what])
	if not ok:
		fails += 1


func _run() -> void:
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var travel = load("res://scripts/systems/TravelSystem.gd")
	load("res://scripts/systems/NewGameSetup.gd").new_game("cls_eosa", "")
	gs.rank = 3
	db.overview["movement"]["encounter"].erase("early")  # 신분·지형별 덮어쓰기(early_ease_test.gd)를 떼고 바탕 규칙(정예 간격·역속성)만 본다
	gs.current_region = "MAP_02"
	gs.rng.seed = 7
	var gaps := []
	var run := 0
	var back_to_back := false
	var counter_twice := false
	var prev_elite := false
	var prev_counter := false
	for i in 400:
		var waves: Array = travel.roll_encounter("mountain", "")
		if waves.is_empty():
			continue
		var elites := 0
		for id in waves[0]:
			if String(db.get_row(String(id)).get("enemy_tier", "NORMAL")) == "ELITE":
				elites += 1
		var counter: bool = gs.encounter_log.get("counter", false)
		if counter and prev_counter:
			counter_twice = true
		prev_counter = counter
		if elites > 0:
			if prev_elite:
				back_to_back = true
			gaps.append(run)
			run = 0
			_check(elites == 1, "정예는 한 전투에 1마리") if elites != 1 else null
		else:
			run += 1
		prev_elite = elites > 0
	print("[ENC] 정예 %d회 · 간격 %s~%s" % [gaps.size(), gaps.min(), gaps.max()])
	_check(gaps.size() > 20, "정예가 주기적으로 나온다")
	_check(not gaps.is_empty() and gaps.min() >= 6 and gaps.max() <= 9, "정예 간격 6~8전 (역속성 때문에 한 번 밀리면 9)")
	_check(not back_to_back, "정예 연속 없음")
	_check(not counter_twice, "역속성 연속 없음")
	print("[ENC] 결과: %s" % ("통과" if fails == 0 else "실패"))
	quit(1 if fails > 0 else 0)
