extends SceneTree
## 경쟁자 점검: 이름, 내 터 점수, 장날에 맡지 않은 청부만 가져가는지
##   godot --headless --path . -s tests/rival_test.gd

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
	var RV = load("res://scripts/systems/RivalSystem.gd")
	var SS = load("res://scripts/systems/SideSystems.gd")
	var RES = load("res://scripts/systems/RoadEventSystem.gd")
	var TS = load("res://scripts/systems/TradeSystem.gd")
	main.in_battle = true
	gs.new_game("cls_eosa")
	var reg: String = gs.current_region
	_check(RV.iga("송상") == "송상이" and RV.iga("사당패") == "사당패가", "이/가")
	_check(RV.turf(reg) == 0, "처음 내 터는 0 (%d)" % RV.turf(reg))
	SS.board_commissions_for("gwana")
	var n: int = gs.board_commissions.size()
	_check(n > 3, "게시판 청부")
	gs.flags["rival_cycle"] = -5
	RV.daily(gs.day())
	_check(gs.board_commissions.size() == n, "초반에는 겨루지 않는다")

	gs.rank = 2
	gs.flags["homestead_open"] = true
	gs.board_commissions[0]["accepted"] = true
	var mine := String(gs.board_commissions[0]["id"])
	gs.flags["rival_cycle"] = -5
	RV.daily(gs.day())
	_check(gs.board_commissions.size() == n - 1, "장날에 하나 가져간다")
	RV.daily(gs.day())
	_check(gs.board_commissions.size() == n - 1, "같은 장날에는 한 번만")
	for i in 40:
		gs.flags["rival_cycle"] = -5
		RV.daily(gs.day())
	_check(gs.board_commissions.size() == 1 and String(gs.board_commissions[0]["id"]) == mine, "맡은 일은 빼앗지 않는다")

	# 기한이 지난 청부는 누가 대신했는지 알린다
	gs.board_commissions[0]["expire"] = gs.day()
	SS.daily(gs.day())
	_check(gs.board_commissions.filter(func(c): return String(c["id"]) == mine).is_empty(), "기한 지난 청부는 정리")

	# 터가 단단하면 가져가지 않는다
	var B = root.get_node("Balance")
	var pv: Dictionary = B.province_of_region(reg)
	for nd in db.nodes_in(reg):
		if String(nd.get("type", "")) == "city":
			gs.town_dev[nd["id"]] = 5
	gs.province_rep[pv["id"]] = 999999
	gs.flags["jobs_done"] = {reg: 10}
	_check(RV.turf(reg) >= 60 and RV.turf(reg) <= 100, "터가 단단하다 (%d)" % RV.turf(reg))
	SS.refresh_board_commissions(true)
	n = gs.board_commissions.size()
	for i in 10:
		gs.flags["rival_cycle"] = -5
		RV.daily(gs.day())
	_check(gs.board_commissions.size() == n, "단단한 터에서는 가져가지 않는다")

	# 중간 터: 소문 먼저, 맡으면 지킨다
	gs.town_dev = {}
	gs.town_dev[pv["capital"]] = 1
	var t: int = RV.turf(reg)
	_check(t >= 30 and t < 60, "중간 터 (%d)" % t)
	for i in 60:
		gs.flags["rival_cycle"] = -5
		RV.daily(gs.day())
		if gs.flags.has("rival_eye"):
			break
	_check(gs.flags.has("rival_eye") and gs.board_commissions.size() == n, "소문이 먼저 난다")
	for c in gs.board_commissions:
		if String(c["id"]) == String(gs.flags["rival_eye"]):
			c["accepted"] = true
	gs.flags["rival_cycle"] = -5
	RV.daily(gs.day())
	_check(gs.board_commissions.size() == n, "먼저 맡으면 내 일로 남는다")

	# 만남 장면
	var scenes: Array = RES.doc()["choice_scenes"].filter(func(s): return String(s["id"]).begins_with("rival_"))
	_check(scenes.size() == 8, "만남 장면 %d편" % scenes.size())
	for s in scenes:
		_check(s["dialogue"]["choices"].any(func(c): return not c.has("req") or not c["req"].has("any")), "%s 누구나 고를 답" % s["id"])
	gs.rank = 1
	_check(scenes.all(func(s): return not RES.scene_ok(s)), "신분 1에는 나오지 않는다")
	root.get_node("GameState").market_booms = []
	load("res://scripts/systems/MarketEventSystem.gd").ensure_cycle()
	for b in gs.market_booms:
		_check(RV.boom_reason(b).length() > 10, "시세 까닭")
	_check(RV.court_line("ev_main_x") == "", "본편에는 붙이지 않는다")
	print("rival_test 결과: %d 통과, %d 실패" % [_ok, _ng])
	quit(1 if _ng > 0 else 0)
