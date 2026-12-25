extends SceneTree
## 발견 장면·유람록·길 위 사건(제주)·지도·도장 점검
##   godot --headless --path . -s tests/travelogue_test.gd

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
	var TravelogueSystem = load("res://scripts/systems/TravelogueSystem.gd")
	var RoadEventSystem = load("res://scripts/systems/RoadEventSystem.gd")
	var RevealFlow = load("res://scripts/ui/RevealFlow.gd")
	main.in_battle = true  # 자료 점검 동안 화면이 대화를 꺼내 가지 않게 막는다
	gs.new_game("cls_merchant")
	gs.current_region = "MAP_17"
	# 발견: 대기열 한 번, 다음 실마리는 숨은 곳을 찍지 않고 글로만
	var nid := "ND_17_SHRINE_SAMSEONGHYEOL"
	gs.discover(nid)
	gs.discover(nid)
	_check(gs.reveal_queue.size() == 1, "발견 장면은 한 번만")
	var e: Dictionary = gs.reveal_queue[0]
	_check(String(e["next"]) != "", "다음 실마리가 있다")
	_check(gs.spotted.is_empty(), "실마리는 지도에 찍히지 않는다")
	var lines: Array = TravelogueSystem.discovery_lines(e)
	_check(lines.size() >= 2 and String(lines[0]).contains("구멍"), "발견 글")
	for n in db.nodes():
		if n.get("hidden", false):
			_check(not TravelogueSystem.discovery_lines({"node": n["id"], "next": ""}).is_empty(), "발견 글 없음 %s" % n["id"])
	gs.reveal_queue.clear()
	# 절경과 사적
	_check(db.nodes().filter(func(n): return TravelogueSystem.is_historic(n["id"])).size() == 51, "사적 51곳")
	for pg in TravelogueSystem.pages():  # 사람이 지은 건물이 있으면 사적(소쇄원, 감은사지). 유람록 쪽은 그대로 남는다
		_check(TravelogueSystem.is_historic(String(pg["node"])) == (String(pg["id"]) in ["tl_soswaewon", "tl_daewangam"]), "유람록 쪽의 갈래 %s" % pg["id"])
	# 답사 도록: 쪽마다 그림이 있고, 맨 앞에 도장 지도 한 장
	var CE = load("res://scripts/ui/modals/CodexEntries.gd")
	for ent in CE.travelogue(true):
		_check(not ent["paths"].is_empty() and ResourceLoader.exists(String(ent["paths"][0])), "도록 그림 %s" % ent["name"])
	var SM = load("res://scripts/ui/modals/StampMap.gd")
	_check(SM.marks().size() == 17 and SM.total(SM.marks()) == 0, "처음에는 도장이 없다")
	_check(CE._stamp_map().get("stamp_map", false), "도장 지도 항목")
	# 유람록
	var p: Dictionary = TravelogueSystem.page_at("ND_17_SCENIC_SEONGSANILCHULBONG")
	gs.current_node = String(p["node"])
	gs.inside_node = false
	_check(TravelogueSystem.pending().is_empty(), "밖에서는 쓰지 않는다")
	gs.inside_node = true
	_check(not TravelogueSystem.pending().is_empty(), "들어서면 쓸 쪽이 있다")
	var hp: float = gs.permanent_hp
	gs.fatigue = 40.0
	gs.dialogue_queue.clear()
	TravelogueSystem.play(p)
	_check(gs.dialogue_queue.size() == 1 and gs.dialogue_queue[0]["dialogue"]["choices"].size() == 3, "장면과 선택지 셋")
	gs.dialogue_queue[0]["cb"].call("1")
	_check(TravelogueSystem.recorded_line("tl_seongsan") == String(p["records"][1]), "고른 줄이 남는다")
	_check(gs.permanent_hp == hp + 1 and gs.hwacheop.has("hc_scenic@" + String(p["node"])), "화첩 한 장을 함께 채운다")
	_check(TravelogueSystem.pending().is_empty(), "두 번 쓰지 않는다")
	TravelogueSystem.write("tl_seongsan", 2, false)
	_check(gs.permanent_hp == hp + 1 and gs.reveal_queue.size() == 1, "두 번 받지 않는다")
	# 저장하고 불러오기
	var data = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.new_game("cls_eosa")
	_check(TravelogueSystem.written().is_empty() and gs.reveal_queue.is_empty(), "새 게임은 빈 책")
	gs.deserialize_state(data)
	_check(TravelogueSystem.recorded_line("tl_seongsan") == String(p["records"][1]), "불러온 뒤에도 같은 줄")
	# 길 위 사건: 최근 것 미루기, 이어지는 만남
	gs.current_region = "MAP_17"
	gs.flags["road_recent"] = []
	var seen := {}
	for i in 8:
		gs.dialogue_queue.clear()
		var r: Dictionary = RoadEventSystem.try_road_event("road", "ND_17_TOWN_JOCHEON", true)
		_check(not seen.has(r["id"]), "최근 사건이 되풀이되지 않는다 %s" % r["id"])
		seen[r["id"]] = true
	var second: Dictionary = {}
	for s in db.docs["27_road_events.json"]["choice_scenes"]:
		if s["id"] == "cs_jeju_bulteok_2":
			second = s
	gs.banter_seen["scene:cs_jeju_bulteok"] = gs.day()
	gs.flags["jeju_bulteok_helped"] = true
	_check(not RoadEventSystem.scene_ok(second), "바로 다시 만나지 않는다")
	gs.minutes += 1440 * 5
	_check(RoadEventSystem.scene_ok(second), "며칠 뒤 다시 만난다")
	gs.flags["road_recent"] = []
	_check(RoadEventSystem.try_road_event("road", "ND_17_TOWN_JOCHEON", true)["id"] == "cs_jeju_bulteok_2", "이어지는 만남이 먼저")
	gs.flags.erase("jeju_bulteok_helped")
	_check(not RoadEventSystem.scene_ok(second), "돕지 않았으면 만나지 않는다")
	# 화면: 걷다가 발견하면 멈추고, 창을 닫으면 가던 길을 잇는다
	main.in_battle = false
	main.title_active = false
	main.title_view.hide()
	if main.intro_view:
		main.intro_view.hide()
	gs.dialogue_queue.clear()
	gs.reveal_queue.clear()
	gs.discovered.clear()
	gs.current_node = "ND_17_TOWN_JOCHEON"
	gs.current_region = "MAP_17"
	gs.fatigue = 0.0
	main.traveler.start(load("res://scripts/systems/TravelSystem.gd").find_path("ND_17_TOWN_JOCHEON", "ND_17_FORT_HWABUKJIN"))
	await process_frame
	gs.discover(nid)
	RevealFlow.tick(main)
	_check(RevealFlow.active() and not main.traveler.moving, "발견하면 멈춘다")
	var win = null
	for c in main.overlay.get_children():
		if c.has_method("_build") and c.has_method("_set_shine"):
			win = c
	_check(win != null, "발견 창이 떴다")
	if win != null:
		win._close()
	_check(not RevealFlow.active() and main.traveler.moving, "닫으면 가던 길을 잇는다")
	print("travelogue_test 결과: %d 통과, %d 실패" % [_ok, _ng])
	quit(1 if _ng > 0 else 0)
