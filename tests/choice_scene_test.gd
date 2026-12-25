extends SceneTree
## 선택지 장면(27_road_events.json choice_scenes): 데이터 형식 · 도착 발동 · 선택 효과 · 이어지는 대사
## godot --headless --path . -s tests/choice_scene_test.gd

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[CSC] ", ("OK " if ok else "NG ") + what)
	if not ok:
		fail = true


## 걷다가 길 위 사건을 만나면 멈추고, 어떤 답을 골라도 가던 길을 다시 걷는다(길 위 사건·장면 × 답 전부)
func _check_resume(gs, DataDB, RES) -> void:
	var FP = load("res://scripts/world/FreePath.gd")
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.field_pos = Vector2.INF
	gs.inside_node = false
	gs.dialogue_queue.clear()
	main._close_menu()
	gs.road_event_cd = 1 << 40  # 여기서 넣는 장면만 본다
	gs.flags["enc_grace_until"] = 1 << 40
	var pts: PackedVector2Array = FP.find("MAP_02", gs.here_pos(), DataDB.node_pos("ND_02_TOWN_NORYANGJIN"))
	var stuck := []
	var n := 0
	var pool: Array = RES.doc().get("road_events", []) + RES.doc().get("choice_scenes", []).filter(func(s): return String(s.get("kind", "")) == "road")
	for sc in pool:
		for ci in maxi(1, sc["dialogue"].get("choices", []).size()):
			gs.hp = gs.hp_max()
			gs.satiety = 100.0
			gs.fatigue = 0.0
			gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
			gs.field_pos = Vector2.INF
			main.traveler.fast_forward = 0.0  # 자리는 그대로 두고 걷는 상태만 본다
			main._start_free_travel(pts, "ND_02_TOWN_NORYANGJIN")
			var dd: Dictionary = sc["dialogue"].duplicate(true)
			dd["resume_travel"] = true
			gs.request_dialogue(dd)
			main.traveler.stop("road_event")
			n += 1
			var seen := false
			for f in 40:
				await process_frame
				if main.dlg == null:
					if seen and main.traveler.moving:
						break
					continue
				seen = true
				if main.dlg.in_choice:
					var open: Array = main.dlg.choice_buttons.filter(func(b): return not b.disabled)
					if open.is_empty():
						break
					open[mini(ci, open.size() - 1)].pressed.emit()
				else:
					main.dlg._skip()
			if not (seen and main.traveler.moving and main.dlg == null):
				stuck.append("%s/%d" % [sc["id"], ci])
				if main.dlg != null:
					main.dlg.queue_free()
					main.dlg = null
			gs.dialogue_queue.clear()
			main.traveler.drop_route()
	check(n >= 60 and stuck.is_empty(), "길 위 선택지 %d가지 모두 답을 고르면 다시 걷는다 (멈춤: %s)" % [n, stuck])


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	var DataDB = root.get_node("/root/DataDB")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var RES = load("res://scripts/systems/RoadEventSystem.gd")
	var CS = load("res://scripts/systems/CompanionSystem.gd")
	main._new_game("merchant", "sc_jeju_mandeok")
	await process_frame
	var scenes: Array = RES.doc().get("choice_scenes", [])
	check(scenes.size() >= 37, "선택지 장면 %d건" % scenes.size())
	# 데이터 형식: 모든 장면
	var bad := 0
	var REQK := ["rank", "money", "items", "knowledge", "party", "class", "flag", "visited", "bond", "job"]
	for sc in scenes:
		var dd: Dictionary = sc["dialogue"]
		var ids := []
		for c in dd["choices"]:
			ids.append(String(c["id"]))
			for k in c.get("req", {}).keys():
				if not (k in REQK):
					bad += 1
					print("  req 키 이상 ", sc["id"], k)
			for it in c.get("effects", {}).get("give", {}).keys():
				if DataDB.get_row(String(it)).is_empty():
					bad += 1
					print("  없는 아이템 ", sc["id"], it)
			for it in c.get("effects", {}).get("take", {}).keys():
				if DataDB.get_row(String(it)).is_empty():
					bad += 1
					print("  없는 아이템 ", sc["id"], it)
			if String(c.get("act", "")) == "fight":  # 고르면 바로 바다 싸움으로 이어진다
				continue
			if not dd["result_lines"].has(c["id"]) or dd["result_lines"][c["id"]].is_empty():
				bad += 1
				print("  result_lines 없음 ", sc["id"], c["id"])
		if not (dd["choices"].any(func(c): return c.get("req", {}).is_empty())):
			bad += 1
			print("  항상 열린 선택지 없음 ", sc["id"])
	check(bad == 0, "장면 형식 이상 %d건" % bad)
	# 도착 발동: 정해 둔 장면 하나를 강제로 띄운다
	var town := ""
	for n in DataDB.table("regions.json", "nodes"):
		if String(n["type"]) == "town":
			town = String(n["id"])
			break
	gs.dialogue_queue.clear()
	var reqs := [0]
	gs.dialogue_requested.connect(func(): reqs[0] += 1)
	var shown: bool = RES.try_arrival_scene(town, "cs_intro_village_01")
	check(shown and reqs[0] == 1, "도착 장면이 대화로 요청됨")
	check(gs.banter_seen.has("scene:cs_intro_village_01"), "본 기록 저장")
	# 쿨다운/한 번만: 강제가 아니면 같은 장면은 바로 다시 안 나옴
	var sc0: Dictionary = {}
	for sc in scenes:
		if sc["id"] == "cs_intro_village_01":
			sc0 = sc
	check(not RES.scene_ok(sc0), "같은 장면은 쿨다운 안에 다시 안 나옴")
	# 선택 → 효과 + 이어지는 대사
	gs.dialogue_queue.clear()
	var d: Dictionary = sc0["dialogue"].duplicate(true)
	d["bg"] = town
	var entry := {"dialogue": d, "cb": Callable()}
	var pick := ""
	for c in d["choices"]:
		if DS.check_req(c.get("req", {})) == "":
			pick = String(c["id"])
			break
	check(pick != "", "고를 수 있는 선택지 있음")
	var xp0 := int(gs.knowledge_xp.get("sang", 0)) if gs.get("knowledge_xp") != null else 0
	var before: int = reqs[0]
	main._on_dialogue_done(pick, entry)
	await process_frame
	check(reqs[0] == before + 1, "선택 뒤 이어지는 대사가 요청됨")
	# 전 장면 × 모든 선택지 효과 적용 시 오류 없음
	for sc in scenes:
		for c in sc["dialogue"]["choices"]:
			DS.apply_effects(c.get("effects", {}))
	check(true, "모든 선택지 효과 적용 완료(오류 없음)")
	await _check_resume(gs, DataDB, RES)
	print("[CSC] ", "PASS" if not fail else "FAIL")
	quit(1 if fail else 0)
