extends SceneTree
## 나루 뱃삯 + 정조 을묘원행 배다리 검사 (김만덕 편)
##  ① 한양 → 노량나루를 걸어서 건너면 뱃삯을 내고 배를 기다림
##  ② 을묘원행 이벤트가 진행 중이면 노량 배다리로 뱃삯 없이 건넘
##  ③ 이벤트는 김만덕 편이 아니면 시작되지 않음(시나리오 조건)
## godot --headless --path . -s tests/baedari_test.gd   (실패 시 exit 1)

var main: Control
var gs
var db
var fail := false
const HANYANG := "ND_02_CITY_HANYANGGYEONGJO"
const NORYANG := "ND_02_TOWN_NORYANGJIN"


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func say(s: String) -> void:
	print("[BAE] ", s)


func check(ok: bool, what: String) -> void:
	say(("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _walk_to(nid: String) -> void:
	var FP = load("res://scripts/world/FreePath.gd")
	var pts: PackedVector2Array = FP.find(gs.current_region, gs.here_pos(), db.node_pos(nid))
	# 이 시험은 뱃삯만 본다: 길 위 사건·싸움은 엽전을 바꾸고, 지면 출발지로 돌아가므로 걷는 동안 끈다
	gs.road_event_cd = 1 << 40
	gs.flags["enc_grace_until"] = 1 << 40
	main._start_free_travel(pts, nid)
	main.traveler.fast_forward = 20.0
	for i in 20000:
		if main.in_battle:
			for b in ["필드로 돌아가기", "건너뛰기", "자동 전투"]:
				var x = _find(main.battle, b)
				if x:
					x.pressed.emit()
					break
		elif main.dlg != null and main.dlg.in_choice:  # 선택지는 건너뛸 수 없다: 고를 수 있는 첫 답을 누른다
			for b in main.dlg.choice_buttons:
				if not b.disabled:
					b.pressed.emit()
					break
		elif main.dlg != null:
			main.dlg._skip()
		elif not main.traveler.moving:
			break
		await process_frame


func _find(n: Node, sub: String) -> Button:
	if n is Button and sub in n.text and n.is_visible_in_tree() and not n.disabled:
		return n
	for c in n.get_children():
		var r := _find(c, sub)
		if r:
			return r
	return null


func _place(nid: String) -> void:
	gs.current_region = "MAP_02"
	gs.current_node = nid
	gs.field_pos = Vector2.INF
	gs.inside_node = false


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	var ES = load("res://scripts/systems/EventSystem.gd")
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	main._close_menu()
	# ①
	_place(HANYANG)
	var m0 := int(gs.money)
	var t0 := int(gs.minutes)
	await _walk_to(NORYANG)
	check(gs.current_node == NORYANG, "① 노량진 도착 (node=%s)" % gs.current_node)
	check(int(gs.money) == m0 - 5, "① 뱃삯 5냥 (%d → %d)" % [m0, int(gs.money)])
	# ②
	ES.start("ev_eulmyo_wonhaeng")
	check(ES.is_active("ev_eulmyo_wonhaeng"), "② 을묘원행 진행 중")
	var m1 := int(gs.money)
	await _walk_to(HANYANG)
	check(gs.current_node == HANYANG, "② 한양 도착")
	check(int(gs.money) == m1, "② 배다리로 무료 (%d → %d)" % [m1, int(gs.money)])
	# ③
	gs.events_state.erase("ev_eulmyo_wonhaeng")
	gs.scenario_id = ""
	ES.check_triggers()
	check(not gs.events_state.has("ev_eulmyo_wonhaeng"), "③ 김만덕 편이 아니면 시작 안 함")
	say("결과: " + ("실패" if fail else "통과"))
	quit(1 if fail else 0)
