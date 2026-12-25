extends SceneTree
## 이야기로 열리는 길과 큰 산 답사 점검
##   godot --headless --path . -s tests/mountain_test.gd

var _ok := 0
var _ng := 0
var main


func _check(c: bool, name: String) -> void:
	if c:
		_ok += 1
	else:
		_ng += 1
		print("FAIL: ", name)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var gs = root.get_node("GameState")
	var db = root.get_node("DataDB")
	var SP = load("res://scripts/systems/StoryPaths.gd")
	var MT = load("res://scripts/systems/MountainSystem.gd")
	var TS = load("res://scripts/systems/TravelSystem.gd")
	var TL = load("res://scripts/systems/TravelogueSystem.gd")
	var ES = load("res://scripts/systems/EventSystem.gd")
	main.in_battle = true
	gs.new_game("cls_eosa")

	# 이야기로 열리는 길
	SP.check()
	_check(gs.flags.get("paths_open", []).is_empty(), "처음에는 닫혀 있다")
	var before: Array = TS.find_path("ND_01_CITY_GAESEONGBU", "ND_12_CITY_HAEJUMOK")
	gs.flags["path_songsang"] = true
	gs.flags["path_haenyeo"] = true
	gs.flags["path_hunter"] = true
	gs.flags["choice_temple_healed"] = true
	gs.visited_nodes["ND_08_TEMPLE_HWAEOMSA"] = 1
	SP.check()
	_check(gs.flags["paths_open"].size() == 4, "네 길이 열린다")
	for p in SP.list():
		var legs: Array = db.neighbors(String(p["a"])).filter(func(l): return String(l.get("story", "")) == String(p["id"]))
		_check(legs.size() == 1, "%s 간선" % p["title"])
		var path: Array = TS.find_path(String(p["a"]), String(p["b"]))
		_check(path.size() == 1, "%s 으로 바로 간다 (%d구간)" % [p["title"], path.size()])
	_check(before.size() > 1, "열리기 전에는 돌아간다")
	db.clear_runtime_links()
	ES.rebuild_runtime_links()
	_check(TS.find_path("ND_01_CITY_GAESEONGBU", "ND_12_CITY_HAEJUMOK").size() == 1, "불러온 뒤에도 남는다")
	gs.new_game("cls_eosa")
	_check(TS.find_path("ND_01_CITY_GAESEONGBU", "ND_12_CITY_HAEJUMOK").size() > 1, "새 게임에는 이어지지 않는다")

	# 한라산
	gs.current_node = "ND_17_TEMPLE_GWANEUMSA"
	gs.current_region = "MAP_17"
	gs.weather = "clear"
	var m: Dictionary = MT.at(gs.current_node)
	_check(not m.is_empty() and MT.menu_action().size() == 1, "관음사에서 오른다")
	_check(MT.lock(m, "summit") != "" and MT.lock(m, "ridge") == "", "정상 길은 이야기를 마친 뒤")
	gs.food_buff = {}
	gs.equipped.erase("shoes")
	gs.party = []
	gs.knowledge["nong"] = 0
	var bare := _odds(MT, m, "ridge")
	_check(bare > 0.78 and bare < 0.92, "채비 없이 능선 길 %.0f%%" % (bare * 100))
	gs.events_state["ev_her_105"] = {"status": "done"}
	var low := _odds(MT, m, "summit")
	gs.food_buff = {"id": "x", "battles": 9}
	gs.equipped["shoes"] = "eq_s1_mituri"
	gs.knowledge["nong"] = 2
	var full := _odds(MT, m, "summit")
	print("정상 길 갈림길만: 이야기 도움만 %.0f%% · 채비 갖춤 %.0f%%" % [low * 100, full * 100])
	_check(low > 0.6 and low < 0.85 and full > 0.93, "정상 길 난이도")

	# 끝까지 한 번 올라 본다(늘 좋은 길을 고른다)
	var summit := false
	for tries in 12:
		gs.flags["climbs"] = {}
		gs.fatigue = 0.0
		gs.dialogue_queue.clear()
		gs.food_buff = {"id": "x", "battles": 9}
		MT.start(self, "mt_halla", "summit")
		for step in 12:
			if gs.dialogue_queue.is_empty():
				break
			var e: Dictionary = gs.dialogue_queue.pop_front()
			var d: Dictionary = e["dialogue"]
			if String(d.get("key", "")) == "travelogue:tl_halla":
				e["cb"].call("0")
				summit = true
				break
			e["cb"].call(_best(d) if d.has("choices") else "")
		if summit:
			break
	_check(summit, "정상에 닿는다")
	_check(_fights > 0, "정상 길에는 싸움이 하나 있다")
	_check(TL.written().has("tl_halla"), "유람록 한 쪽")
	_check("한라산에 오른 이" in gs.flags.get("region_titles", []), "칭호")
	_check(MT.lock(m, "summit") != "", "며칠 쉬어야 다시 오른다")
	_check(TL.page_at("ND_17_STUPA_HANRASANBAEKROKDAMMAAEMYEONGMUN").is_empty(), "걸어가기만 해서는 정상 쪽이 써지지 않는다")
	# 진짜 전투 화면으로 이어지고, 이기면 다음 갈림길·지면 하산
	for res in ["victory", "defeat"]:
		main.in_battle = true
		gs.dialogue_queue.clear()
		MT._run = {"mt": "mt_halla", "route": "summit", "i": 2, "miss": 0, "fought": false}
		MT._fork(main, [])
		gs.dialogue_queue.pop_front()["cb"].call("")
		_check(main.in_battle and main.battle.visible and main.battle.instance.get("climb", false), "산속 싸움 시작")
		main._on_battle_finished(res, {"money": 0, "reputation": 0, "killed": [], "drops": []})
		main.in_battle = true
		if res == "victory":
			_check(gs.dialogue_queue.size() == 1 and gs.dialogue_queue[0]["dialogue"].has("choices"), "이기면 마지막 갈림길")
		else:
			_check(MT._run.is_empty(), "지면 하산")
	gs.dialogue_queue.clear()
	gs.current_node = "ND_17_TEMPLE_GWANEUMSA"
	gs.current_region = "MAP_17"
	# 메뉴가 열리는지
	main.in_battle = false
	main.title_active = false
	gs.flags["climbs"] = {}
	gs.fatigue = 0.0
	# 실제 길: 시설 행동 목록 → 행동 실행 → 목록에서 길 고르기 → 대화가 저절로 뜬다
	var FS = load("res://scripts/systems/FacilitySystem.gd")
	for nid in m["starts"]:
		gs.current_node = nid
		_check(FS.actions("temple").any(func(a): return String(a.get("id", "")) == "climb"), "%s 행동 목록" % nid)
	# 다른 산: 어귀마다 오르기 단추가 있고, 끝까지 오르면 그 산의 쪽이 써진다
	main.in_battle = true
	_check(MT.doc()["mountains"].size() == 5, "큰 산 다섯")
	for other in MT.doc()["mountains"]:
		if String(other["id"]) == "mt_halla":
			continue
		for nid in other["starts"]:
			gs.current_node = nid
			gs.current_region = db.region_of_node(nid)
			_check(FS.facilities_here().any(func(f): return FS.actions(String(f)).any(func(a): return String(a.get("id", "")) == "climb")), "%s 오르기 단추" % nid)
			for f in FS.facilities_here():
				if not FS.actions(String(f)).any(func(a): return String(a.get("id", "")) == "climb"):
					continue
				main.in_battle = false
				load("res://scripts/ui/menus/FacilityMenu.gd")._facility_action(main, String(f), "climb")
				await process_frame
				_check(main.menu.visible and main.menu.find_children("*", "Button", true, false).any(func(b): return b.is_visible_in_tree() and b.text.contains("능선 길")), "%s 에서 %s → 길 고르기 창" % [nid, f])
				main._close_menu()
				main.in_battle = true
		_check(MT.lock(other, "summit") != "" and MT.lock(other, "ridge") == "", "%s 정상 길 잠금" % other["name"])
		gs.events_state[String(other["stories"][0])] = {"status": "done"}
		_check(MT.lock(other, "summit") == "", "%s 정상 길 열림" % other["name"])
		var ok := false
		for tries in 25:
			gs.flags["climbs"] = {}
			gs.fatigue = 0.0
			gs.dialogue_queue.clear()
			gs.food_buff = {"id": "x", "battles": 9}
			MT.start(self, String(other["id"]), "summit")
			for step in 12:
				if gs.dialogue_queue.is_empty():
					break
				var e: Dictionary = gs.dialogue_queue.pop_front()
				var d: Dictionary = e["dialogue"]
				if String(d.get("key", "")) == "travelogue:" + String(other["page"]):
					e["cb"].call("1")
					ok = true
					break
				e["cb"].call(_best(d) if d.has("choices") else "")
			if ok:
				break
		_check(ok and TL.written().has(String(other["page"])), "%s 정상과 유람록" % other["name"])
	gs.dialogue_queue.clear()
	gs.flags["climbs"] = {}
	gs.fatigue = 0.0
	gs.current_node = String(m["starts"][-1])
	gs.current_region = "MAP_17"
	main.in_battle = false
	load("res://scripts/ui/menus/FacilityMenu.gd")._facility_action(main, "temple", "climb")
	await process_frame
	var pick: Button = null
	for b in main.menu.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with("정상 길"):
			pick = b
	_check(pick != null, "누를 수 있는 정상 길 단추")
	if pick != null:
		pick.pressed.emit()
		# 앞에서 쓴 유람록 창이 떠 있으면 닫힐 때까지 대화가 기다렸다가 저절로 이어진다
		for k in 60:
			await process_frame
			for c in main.overlay.get_children():
				if c.get_script() != null and String(c.get_script().resource_path).ends_with("DiscoveryReveal.gd"):
					c._close()
			if main.dlg != null:
				break
		_check(main.dlg != null and not main.menu.visible, "고르면 첫 갈림길 대화가 뜬다")
	MT.open(main, "temple")
	await process_frame
	_check(main.menu.visible if "menu" in main else true, "오르기 메뉴")
	print("mountain_test 결과: %d 통과, %d 실패" % [_ok, _ng])
	quit(1 if _ng > 0 else 0)


var _fights := 0


## 싸움은 이긴 것으로 치고 잇는다
func _begin_battle(_inst: Dictionary, _qid: String) -> void:
	_fights += 1
	load("res://scripts/systems/MountainSystem.gd").after_fight(self, true)


## 가장 쉬운 길("… 90%)")을 고른다
func _best(d: Dictionary) -> String:
	var best := "0"
	var top := -1
	for c in d["choices"]:
		var t := String(c["text"])
		var pct := int(t.get_slice("· ", t.get_slice_count("· ") - 1))
		if String(c["id"]).is_valid_int() and pct > top:
			top = pct
			best = String(c["id"])
	return best


## 갈림길마다 쉬운 쪽을 골랐을 때 끝까지 갈 확률
func _odds(MT, m: Dictionary, route: String) -> float:
	var none := 1.0
	var one := 0.0
	for f in m["routes"][route]["forks"]:
		var p := 0.0
		for c in f["choices"]:
			p = maxf(p, MT.chance(m, route, String(c["ease"])))
		one = one * p + none * (1.0 - p)
		none *= p
	return none + one
