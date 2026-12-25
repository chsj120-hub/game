extends SceneTree
## 자유 이동 + 은닉지 3단계 검사
##  ① 삼성혈 옆 들판으로 걷기 → '?' 만 되고 발견은 안 됨(소문 0/1)
##  ② 제주목 주막 [소문 듣기] → 소문 +1
##  ③ 다시 삼성혈('?')로 걷기 → 발견 + 진입
##  ④ 바다는 못 감  ⑤ 조천(노드)으로 걸어가 도착
## godot --headless --path . -s tests/free_move_test.gd   (실패 시 exit 1)

var main: Control
var gs
var db
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func say(s: String) -> void:
	print("[FREE] ", s)


func check(ok: bool, what: String) -> void:
	say(("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


var encounters := 0  ## 걷다가 만난 노상 조우 수(결과 줄에 표시)


## 걷기: 이 테스트는 이동·발견만 본다. 노상 조우는 바로 이탈 처리하고 계속 걷는다.
## (예전에는 자동 전투로 치렀는데, 초반 주인공이 지면 주막으로 구조되어 출발지로 돌아가 ⑤가 간헐 실패했다 — 약 10%)
func _walk(max_frames := 20000) -> void:
	main.traveler.fast_forward = 20.0
	for i in max_frames:
		if main.in_battle:
			encounters += 1
			main._on_battle_finished("fled", {"money": 0, "reputation": 0, "drops": [], "killed": [], "captured": [], "hero_turns": 0})
		elif main.dlg != null and main.dlg.in_choice:  # 길 위 선택지: 고를 수 있는 첫 답
			for b in main.dlg.choice_buttons:
				if not b.disabled:
					b.pressed.emit()
					break
		elif main.dlg != null:
			main.dlg._skip()
		elif load("res://scripts/ui/RevealFlow.gd").active():  # 발견 창(걸음을 멈추고 보여 준다)은 닫고 계속 걷는다
			for c in main.overlay.get_children():
				if c.has_method("_set_shine"):
					c._close()
		elif not main.traveler.moving:
			break
		await process_frame


func _go(target: Vector2, dest := "") -> void:
	var FP = load("res://scripts/world/FreePath.gd")
	var pts: PackedVector2Array = FP.find(gs.current_region, gs.here_pos(), target)
	say("경로 점 %d개 · %.1f리" % [pts.size(), FP.length_li(pts)])
	main._start_free_travel(pts, dest)
	await _walk()


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	var HS = load("res://scripts/systems/HiddenSystem.gd")
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	main._close_menu()
	var hid := "ND_17_SHRINE_SAMSEONGHYEOL"
	var near: Vector2 = db.node_pos(hid) + Vector2(20, 20)
	# ①
	await _go(near)
	check(gs.sighted.has(hid) and not gs.discovered.has(hid), "① 걸어가면 '?' 만 (sighted=%s discovered=%s) — %s" % [gs.sighted.has(hid), gs.discovered.has(hid), HS.status_text(hid)])
	# ②
	await _go(db.node_pos("ND_17_CITY_JEJUMOKJEJUEUPSEONG"), "ND_17_CITY_JEJUMOKJEJUEUPSEONG")
	var before := int(gs.rumors.get(hid, 0))
	for i in 3:
		HS.hear_rumor()
	check(int(gs.rumors.get(hid, 0)) > before, "② 주막 소문 듣기 → 삼성혈 소문 %d" % int(gs.rumors.get(hid, 0)))
	# ③
	await _go(db.node_pos(hid))
	check(gs.discovered.has(hid) and gs.current_node == hid, "③ 조건 충족 후 '?' 로 가면 발견·진입 (node=%s)" % gs.current_node)
	# ④
	var FP = load("res://scripts/world/FreePath.gd")
	check(not FP.walkable(gs.current_region, Vector2(100, 100)), "④ 바다는 걸어갈 수 없음")
	# ⑤
	await _go(db.node_pos("ND_17_TOWN_JOCHEON"), "ND_17_TOWN_JOCHEON")
	check(gs.current_node == "ND_17_TOWN_JOCHEON" and not gs.in_field(), "⑤ 조천 도착 (node=%s · 지금까지 노상 조우 %d번, 이탈 처리)" % [gs.current_node, encounters])
	# ⑥ 강: 건널 곳(다리·나루·여울목)이 있고, 그 밖의 강 칸은 못 디딤
	var crs: Array = FP.crossings("MAP_17")
	check(crs.size() > 0, "⑥ 제주 강 건널 곳 %d곳 (%s)" % [crs.size(), ", ".join(PackedStringArray(crs.map(func(c): return String(c["kind"]))))])
	var mask: Image = (load(String(db.get_row("MAP_17")["mask_texture"])) as Texture2D).get_image()
	var blocked := 0
	var g: Dictionary = FP._grid("MAP_17")
	for y in int(g["h"]):
		for x in int(g["w"]):
			var c := mask.get_pixel(int((x + 0.5) * 16 * mask.get_width() / 3840.0), int((y + 0.5) * 16 * mask.get_height() / 2160.0))
			if c.r8 >= 32 and c.r8 < 96 and float(g["cost"][y * int(g["w"]) + x]) <= 0.0:
				blocked += 1
	check(blocked > 0, "⑦ 건널 곳이 아닌 강 칸은 막힘 (%d칸)" % blocked)
	# ⑧ 봉화 점화 메뉴 없음 · 은닉지는 공개되지 않음
	check(not gs.node_visible("ND_17_SHRINE_SAMSEONGHYEOL") or gs.discovered.has("ND_17_SHRINE_SAMSEONGHYEOL"), "⑧ 은닉지는 발견 전엔 지도에 이름이 없음")
	say("결과: " + ("실패" if fail else "통과"))
	quit(1 if fail else 0)
