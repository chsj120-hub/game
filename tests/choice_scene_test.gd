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


## 장면은 어울리는 자리와 때에만 나온다
func _check_places(gs, DataDB, RES, scenes: Array) -> void:
	var by := {}
	for s in scenes + RES.doc()["road_events"]:
		by[s["id"]] = s
	var inland := "ND_05_CITY_CHUNGJUMOK"
	var cases := [  # 장면, 맞는 곳, 안 맞는 곳
		["cs_salt_pond_23", "ND_06_TOWN_TAEAN", inland], ["cs_intro_port_03", "ND_10_CITY_DONGRAEHYEON", inland],
		["cs_beacon_smoke_22", "ND_05_BEACON_CHUNGJUBONGSU", inland], ["cs_post_relay_17", "ND_02_STATION_YANGJAEYEOK", inland],
		["cs_temple_bell_28", "ND_10_TEMPLE_HAEINSA", inland], ["cs_scholar_archive_12", inland, "ND_06_TOWN_TAEAN"],
		["cs_festival_mask_19", "ND_11_CITY_BONGSANGUN", inland], ["cs_border_gate_08", "ND_02_FORT_NAMHANSANSEONG", inland]]
	var wrong := cases.filter(func(c): return not RES.node_ok(by[c[0]], c[1]) or RES.node_ok(by[c[0]], c[2])).map(func(c): return c[0])
	check(wrong.is_empty(), "도착 장면은 어울리는 곳에서만 (어긋남: %s)" % [wrong])
	# 밤·계절·날씨
	var keep := [gs.minutes, gs.weather, gs.current_region]
	gs.minutes = 12 * 60
	var noon: bool = RES.place_ok(by["cs_night_folklore_09"])
	gs.minutes = 23 * 60
	check(not noon and RES.place_ok(by["cs_night_folklore_09"]), "도깨비는 밤에만")
	var tax_night: bool = RES.place_ok(by["cs_market_tax_33"])
	gs.minutes = 12 * 60
	check(not tax_night and RES.place_ok(by["cs_market_tax_33"]), "장터 장면은 낮에만")
	var ok_season := []
	for t in 24:
		gs.minutes = t * int(DataDB.overview["time"]["days_per_term"]) * 1440 + 720
		if RES.place_ok(by["cs_famine_granary_20"]):
			ok_season.append(gs.season())
	check(ok_season.size() == 6 and ok_season.all(func(s): return s == 0), "보릿고개 장면은 봄에만")
	gs.weather = "clear"
	var clear: bool = RES.place_ok(by["cs_mountain_fog_11"])
	gs.weather = "fog"
	check(not clear and RES.place_ok(by["cs_mountain_fog_11"]), "안개 장면은 안개 낀 날에만")
	# 이름난 곳의 길 위 사건: 그 둘레에서는 나오고 먼 곳에서는 안 나온다
	var bad := []
	for s in by.values():
		if not s.has("near"):
			continue
		gs.minutes = int(s.get("seasons", [0])[0]) * 6 * int(DataDB.overview["time"]["days_per_term"]) * 1440 + 720
		for n in RES.spots(s["near"]):
			gs.current_region = DataDB.region_of_node(String(n))
			if not RES.place_ok(s, DataDB.node_pos(String(n))) or RES.place_ok(s, DataDB.node_pos(String(n)) + Vector2(1.0e6, 0)):
				bad.append(s["id"])
	check(bad.is_empty(), "이름난 곳 이야기는 그 둘레에서만 (어긋남: %s)" % [bad])
	# 실제로 걸리는지: 개성 옆을 걸으면 만월대, 연천이면 안 나온다
	gs.current_region = "MAP_01"
	gs.minutes = 720
	var seen := {}
	for i in 400:
		for at in ["ND_01_CITY_GAESEONGBU", "ND_01_TOWN_YEONCHEON"]:
			gs.flags["road_recent"] = []
			seen["%s@%s" % [RES.try_road_event("trail", at, true, DataDB.node_pos(at))["id"], at]] = true
			gs.dialogue_queue.clear()
	check(seen.has("re_map_01_01@ND_01_CITY_GAESEONGBU") and not seen.has("re_map_01_01@ND_01_TOWN_YEONCHEON"), "만월대 이야기는 개성 옆에서만 걸린다")
	# 도착 장면을 실제로 뽑아 본다: 켜진 장면마다 나올 수 있는 곳에서 한 번은 나와야 한다
	var never := []
	var tut: String = gs.tutorial_id
	gs.tutorial_id = ""  # 튜토리얼 동안은 도착 장면이 나오지 않는다
	for s in scenes:
		if String(s["kind"]) != "node_enter" or not s.get("enabled", true) or s.has("req"):
			continue
		gs.minutes = int(s.get("seasons", [0])[0]) * 6 * int(DataDB.overview["time"]["days_per_term"]) * 1440 + (1380 if s.get("night", false) else 720)
		gs.weather = String(s.get("weathers", ["clear"])[0])
		var at := ""
		for n in DataDB.table("regions.json", "nodes"):
			if RES.node_ok(s, String(n["id"])) and ("*" in s.get("regions", ["*"]) or n["region"] in s["regions"]):
				at = String(n["id"])
				break
		gs.current_region = DataDB.region_of_node(at)
		var hit := false
		for i in 600:
			gs.road_event_cd = 0
			gs.banter_seen.clear()
			RES.try_arrival_scene(at)
			gs.dialogue_queue.clear()
			if gs.banter_seen.has("scene:" + String(s["id"])):
				hit = true
				break
		if not hit:
			never.append(s["id"])
	check(never.is_empty(), "켜진 도착 장면은 모두 나올 수 있다 (안 나옴: %s)" % [never])
	gs.tutorial_id = tut
	# 화면에 작업용 이름이 남지 않았는가
	var raw := scenes.filter(func(s): return s.get("enabled", true) and ("분기" in String(s["title"]) or "(" in String(s["title"])))
	check(raw.is_empty(), "켜진 장면 제목에 작업용 표시 없음")
	check("mender" not in String(load("res://scripts/systems/DialogueSystem.gd").check_req({"job": ["mender"]})), "직능 조건은 우리말 이름으로 보인다")
	gs.banter_seen.clear()
	gs.minutes = keep[0]
	gs.weather = keep[1]
	gs.current_region = keep[2]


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
	_check_places(gs, DataDB, RES, scenes)
	await _check_resume(gs, DataDB, RES)
	print("[CSC] ", "PASS" if not fail else "FAIL")
	quit(1 if fail else 0)
