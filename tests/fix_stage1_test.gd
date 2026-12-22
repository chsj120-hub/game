extends SceneTree
## CLAUDE_FIX_PLAN 1단계(H1~H10) 회귀 검사
## godot --headless --path . -s tests/fix_stage1_test.gd   (실패 시 exit 1)

var main: Control
var gs
var db
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[FIX1] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	var TS = load("res://scripts/systems/TradeSystem.gd")
	var CS = load("res://scripts/systems/CraftingSystem.gd")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var FP = load("res://scripts/world/FreePath.gd")
	root.get_node("/root/Settings").data["tutorial"] = false

	# H8: 시작 화면에서는 HUD·M 단축키 막힘
	await process_frame
	check(main.title_active and main._is_modal_blocked(), "H8 시작 화면 = 막힘")
	main._on_command("hunt")
	check(not main.in_battle, "H8 시작 화면에서 [사냥] 무시")

	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	main._close_menu()
	await process_frame
	check(not main.title_active, "H8 새 게임 후 해제")

	# H1: 5일장 연타 — 실시간 재고
	var lst: Array = TS.shop_list()
	var item: Dictionary = {}
	for s in lst:
		if String(s["lock"]) == "" and int(s["stock"]) < 30:
			item = s
			break
	if not item.is_empty():
		gs.money = 999999
		var left0: int = TS.stock_left(String(item["id"]))
		var bought := 0
		for i in left0 + 5:  # 같은 스냅샷(entry)으로 물량보다 더 누름
			if TS.buy(item):
				bought += 1
		check(bought == left0 and TS.stock_left(String(item["id"])) == 0, "H1 %s 물량 %d → 산 개수 %d (초과 구매 없음)" % [item["name"], left0, bought])
	else:
		check(false, "H1 시험할 상품 없음")

	# H3: 장착 중인 장비를 다 팔면 장착 해제
	var wid := String(gs.equipped.get("weapon", ""))
	gs.remove_item(wid, gs.count(wid))
	check(not gs.equipped.values().has(wid), "H3 장착 무기(%s) 소진 → 장착 해제" % wid)

	# H4: 엽전이 모자라면 수선 재료를 쓰지 않음
	var card := {"id": "@repair", "name": "행장 수선", "kind": "repair", "output": "", "materials": db.life_gear_repair.get("materials", []), "facility": "", "min_rank": 1}
	for m in card["materials"]:
		gs.add_item(String(m.get("id", m.get("item", ""))), int(m.get("qty", 1)) * 3)
	var inv0: Dictionary = gs.inventory.duplicate()
	gs.money = 0
	var r: String = CS.craft(card)
	check(r == "엽전 부족" and gs.inventory == inv0, "H4 엽전 0 → '%s', 재료 그대로" % r)

	# H5: 포획 사전 검사(보스·체력·AP)
	var CE = load("res://scripts/battle/CTBEngine.gd")
	var CB = load("res://scripts/battle/Combatant.gd")
	if CE and CB:
		var eng = CE.new()
		var hero = CB.new() if CB.can_instantiate() else null
		check(eng.has_method("can_capture"), "H5 can_capture 있음")
	# H6/H7: 새 게임 → 휘발 상태 초기화, 우회로 다시 놓기
	gs.field_pos = Vector2(100, 100)
	gs.sighted["x"] = true
	db.add_runtime_link("ND_01_TOWN_GYODONG", "ND_01_CITY_GANGHWAYUSUBU", {"li": 0.0, "terrain": "water", "kind": "ferry", "fare": 0, "days": 1, "wind": false})
	var has_rt := func(): return db.graph.get("ND_01_TOWN_GYODONG", []).any(func(e): return e.get("runtime", false))
	check(has_rt.call(), "H7 우회로 놓임")
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	check(gs.field_pos == Vector2.INF and gs.sighted.is_empty() and not has_rt.call(), "H6/H7 새 게임: 들판 좌표·'?'·우회로 초기화")
	gs.events_state["ev_ganghwa_1866"] = {"status": "active", "stage": 0}
	ES.rebuild_runtime_links()
	check(has_rt.call(), "H7 진행 중 봉쇄 이벤트 → 우회로 다시 놓음")
	gs.events_state.erase("ev_ganghwa_1866")

	# H9: 뱃삯이 없으면 강물 위가 아니라 물가로 돌아옴
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.field_pos = Vector2.INF
	gs.inside_node = false
	gs.money = 0
	var pts: PackedVector2Array = FP.find("MAP_02", gs.here_pos(), db.node_pos("ND_02_TOWN_NORYANGJIN"))  # 실제 지형 경로(사전 격자 — 가는 한강도 막힘)
	var crosses := ""
	for i in range(1, pts.size()):
		for k in 41:
			var f: String = FP.ferry_at("MAP_02", pts[i - 1].lerp(pts[i], k / 40.0))
			if f != "":
				crosses = f
	check(crosses == "ND_02_TOWN_NORYANGJIN", "H9 한양→노량진 지형 경로가 노량나루 물 위를 지남 (%s)" % crosses)
	print("[FIX1] H9 경로 점 ", pts.size())
	main._start_free_travel(pts, "ND_02_TOWN_NORYANGJIN")
	print("[FIX1] H9 moving=", main.traveler.moving, " pos=", main.traveler.pos)
	main.traveler.fast_forward = 20.0
	for i in 4000:
		gs.money = 0  # 걷다 만난 전투 보상으로 뱃삯이 생기지 않게(테스트 고정)
		if main.in_battle:
			var b = _find(main.battle, "자동 전투")
			if b: b.pressed.emit()
		elif not main.traveler.moving:
			break
		await process_frame
	var stop_pos: Vector2 = main.traveler.pos
	check(gs.current_node != "ND_02_TOWN_NORYANGJIN" and FP.ferry_at("MAP_02", stop_pos) == "" and FP.walkable("MAP_02", stop_pos), "H9 뱃삯 0냥 → 건너지 못하고 물가(%s)에 멈춤" % str(stop_pos.round()))
	# H9b: 프레임이 끊겨 한 번에 경로 전체(모퉁이 여러 개)를 지나가도 나루를 놓치지 않음
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.field_pos = Vector2.INF
	gs.inside_node = false
	main._start_free_travel(pts, "ND_02_TOWN_NORYANGJIN")
	main.traveler.fast_forward = 20.0
	main.traveler._process_free(10.0)
	check(gs.current_node != "ND_02_TOWN_NORYANGJIN" and FP.ferry_at("MAP_02", main.traveler.pos) == "", "H9b 한 프레임에 경로 전체 이동 → 나루에서 멈춤(%s)" % str(main.traveler.pos.round()))

	# H10: 거점이 바뀌면 거점 화면 갱신
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	main._close_menu()
	main._enter_node()
	await process_frame
	await process_frame
	var t0: String = main.city.title.text
	gs.current_node = "ND_17_CITY_JEJUMOKJEJUEUPSEONG"  # 시작지(조천)가 아닌 곳으로 옮긴다
	gs.inside_node = true
	await process_frame
	await process_frame
	check(main.city.title.text != t0 and main.city.title.text == db.display_name("ND_17_CITY_JEJUMOKJEJUEUPSEONG"), "H10 거점 화면 갱신: %s → %s" % [t0, main.city.title.text])
	check(main.city.get_child(main.city.get_child_count() - 1).get_global_rect().end.y <= 720.5, "H10 왼쪽 패널이 위 화면(720) 안")
	print("[FIX1] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)


func _find(n: Node, sub: String) -> Button:
	if n is Button and sub in n.text and n.is_visible_in_tree() and not n.disabled:
		return n
	for c in n.get_children():
		var r := _find(c, sub)
		if r:
			return r
	return null
