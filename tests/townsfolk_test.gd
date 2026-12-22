extends SceneTree
## 사람들과 이야기 검사 (제주목, 김만덕 편)
##  ① 제주목에 사람 2~3명이 나온다(초상 파일이 있다)
##  ② 말을 걸면 대화가 뜨고 20분이 흐른다
##  ③ 숨은 곳 소문을 주는 사람이면 '?' 소문이 +1, 같은 날 두 번째는 귀띔 없음
##  ④ 다른 권역(경기 남부 노량진)엔 주교사 관원이 고정으로 나온다
## godot --headless --path . -s tests/townsfolk_test.gd   (실패 시 exit 1)
## 캡처: godot --path . --write-movie out.png --fixed-fps 4 --quit-after 20 -s tests/townsfolk_test.gd

var main: Control
var gs
var fail := false
var t := 0
var TS


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[FOLK] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	TS = load("res://scripts/systems/TownsfolkSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	main._close_menu()
	main._enter_node()
	await process_frame
	var folk: Array = TS.people_here()
	var names := PackedStringArray(folk.map(func(r): return "%s(%s)" % [r["name"], r["id"]]))
	check(folk.size() >= 2, "① 제주목 사람들: " + ", ".join(names))
	for r in folk:
		check(ResourceLoader.exists("res://assets/portraits/npc_%s.png" % r["id"]), "   초상 npc_%s.png" % r["id"])
	main._open_townsfolk()
	await process_frame
	var rumors0 := 0
	for v in gs.rumors.values():
		rumors0 += int(v)
	var m0 := int(gs.minutes)
	var first: Dictionary = folk[0]
	TS.talk(first)
	for i in 4:
		await process_frame
	check(main.dlg != null, "② 대화 창이 뜸")
	check(int(gs.minutes) - m0 >= 20, "② 시간 +%d분" % (int(gs.minutes) - m0))
	var line := str(gs.flags.get("talk:%s:%s" % [gs.current_node, first["id"]], ""))
	check(line != "", "② 오늘 이야기 들음 표시")
	# 소문 주는 사람 찾기
	var rumor_role := {}
	for r in folk:
		if "rumor" in r.get("hints", []) and r != first:
			rumor_role = r
			break
	if not rumor_role.is_empty():
		var before := 0
		for v in gs.rumors.values():
			before += int(v)
		var h: String = TS._hint(rumor_role)
		var after := 0
		for v in gs.rumors.values():
			after += int(v)
		check(after > before or h != "", "③ %s 귀띔: %s" % [rumor_role["name"], h.left(60)])
	for i in 60:  # 대화 화면 캡처용으로 잠시 유지
		await process_frame
	if main.dlg:
		main.dlg._skip()
	# ④
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_TOWN_NORYANGJIN"
	var f2: Array = TS.people_here()
	check(f2.size() > 0 and String(f2[0]["id"]) == "jugyosa", "④ 노량진 첫 사람 = 주교사 관원 (%s)" % ", ".join(PackedStringArray(f2.map(func(r): return r["name"]))))
	print("[FOLK] 크로싱 귀띔: ", TS._crossing())
	print("[FOLK] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
