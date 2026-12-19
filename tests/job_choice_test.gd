extends SceneTree
## 동료 직능 패시브(겹치면 가장 센 하나만) · 영입 상성 · 선택지 req/effects(bond, job) 검사
## godot --headless --path . -s tests/job_choice_test.gd

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[JOB] ", ("OK " if ok else "NG ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	var CS = load("res://scripts/systems/CompanionSystem.gd")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var DataDB = root.get_node("/root/DataDB")
	main._new_game("merchant", "sc_jeju_mandeok")
	await process_frame
	# 데이터: 모든 동료에 직능이 있다
	var comps: Array = DataDB.table("13_companions.json", "companions")
	var missing := 0
	for c in comps:
		if CS.job_of(String(c["id"])).is_empty():
			missing += 1
	check(missing == 0, "모든 동료에 직능(job) 있음 (없음 %d)" % missing)
	# 직능 효과: 흥정꾼 보부상 → buy_discount, 겹치면 하나만
	CS.add_companion("cp_bobusang", false)
	gs.party = ["cp_bobusang"]
	gs.invalidate_buffs() if gs.has_method("invalidate_buffs") else null
	var e1: Dictionary = CS.job_effects()
	check(e1.has("buy_discount") and float(e1["buy_discount"]) > 0.0, "보부상 매입 할인 직능 발동")
	check(float(gs.buff_totals().get("buy_discount", 0.0)) > 0.0, "BuffAggregator 에 직능 합쳐짐")
	# 같은 직능 둘 → 합산 안 됨
	var same := ""
	for c in comps:
		var cid := String(c["id"])
		if cid != "cp_bobusang" and String(CS.job_of(cid).get("id", "")) == "haggle":
			same = cid
			break
	if same != "":
		CS.add_companion(same, false)
		gs.party = ["cp_bobusang", same]
		var e2: Dictionary = CS.job_effects()
		var mx := maxf(CS.job_value("cp_bobusang"), CS.job_value(same))
		check(is_equal_approx(float(e2["buy_discount"]), mx), "같은 직능은 가장 센 하나만 적용")
		check(CS.job_overlaps().size() == 1, "겹침 안내 1명")
	# 영입 상성
	var ex: Array = DataDB.get_row("cp_c28").get("exclusive_with", [])
	check("cp_c48" in ex, "뱃사공 ↔ 뗏목사공 상성 데이터")
	gs.companions["cp_c48"] = {"star": 1}
	check(CS.exclusive_block("cp_c28") != "", "상대를 데려왔으면 영입 막힘")
	gs.companions.erase("cp_c48")
	check(CS.exclusive_block("cp_c28") == "", "상대가 없으면 영입 가능")
	# 선택지 req/effects
	gs.party = ["cp_bobusang"]
	check(DS.check_req({"job": ["haggle"]}) == "", "req.job 충족")
	check(DS.check_req({"job": ["boat"]}) != "", "req.job 미충족")
	check(DS.check_req({"bond": {"cp_bobusang": 999}}) != "", "req.bond 친밀도 부족")
	var b0 := int(CS.bond_of("cp_bobusang"))
	DS.apply_effects({"bond": {"party": 3}})
	check(int(CS.bond_of("cp_bobusang")) > b0, "effects.bond party 친밀도 상승")
	# 영입 상성은 3쌍만(양방향)
	var pairs := 0
	for c in comps:
		for o in c.get("exclusive_with", []):
			pairs += 1
			check(String(c["id"]) in DataDB.get_row(String(o)).get("exclusive_with", []), "상성 양방향 %s↔%s" % [c["id"], o])
	check(pairs == 6, "상성 3쌍(6방향)")
	# 가치관 누적·조건
	check(DS.check_req({"value": {"jabi": 1}}) != "", "req.value 부족")
	DS.apply_effects({"value": {"jabi": 2}})
	check(DS.check_req({"value": {"jabi": 2}}) == "", "effects.value 누적 후 req.value 충족")
	print("[JOB] ", "PASS" if not fail else "FAIL")
	quit(1 if fail else 0)
