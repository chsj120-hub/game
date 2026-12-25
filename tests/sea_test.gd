extends SceneTree
## 바다 점검: 뱃삯 웃돈·내 배·정박료·뱃길 장면·바다 사건·울릉도 뱃길
##   godot --headless --path . -s tests/sea_test.gd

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
	var Sea = load("res://scripts/systems/SeaSystem.gd")
	var TS = load("res://scripts/systems/TravelSystem.gd")
	var RES = load("res://scripts/systems/RoadEventSystem.gd")
	var Flow = load("res://scripts/ui/RevealFlow.gd")
	main.in_battle = true
	gs.new_game("cls_eosa")
	gs.weather = "clear"
	gs.knowledge["sang"] = 0
	gs.party = []
	gs.inventory = {}
	gs.money = 3000
	var leg := {"kind": "ferry", "from": "ND_17_FORT_HWABUKJIN", "to": "ND_08_TOWN_HAENAM", "fare": 100, "days": 2, "wind": true}
	# 뱃삯
	_check(int(Sea.fare_quote(leg)["fare"]) == 100, "혼자 가벼우면 기본 뱃삯")
	gs.party = ["cp_c01", "cp_c02"]
	_check(int(Sea.fare_quote(leg)["fare"]) <= 140 and Sea.fare_quote(leg)["lines"].size() >= 2, "일행 웃돈과 내역")
	gs.party = []
	gs.add_item("mat_iron", 400)
	_check(gs.weight_ratio() > 0.8 and int(Sea.fare_quote(leg)["fare"]) == 140, "무거운 짐 웃돈 40%%")
	_check(int(Sea.fare_quote({"fare": 0})["fare"]) == 0, "0냥 뱃길은 그대로 0냥")
	gs.class_id = "cls_merchant"
	gs.events_state["ev_main_mandeok"] = {"chapter": 0}
	gs.home_node = ""
	_check(int(Sea.fare_quote(leg)["fare"]) == 100, "김만덕 1장에는 웃돈이 없다")
	gs.events_state.erase("ev_main_mandeok")
	gs.class_id = "cls_eosa"
	gs.inventory = {}
	# 얻어 타기
	gs.money = 0
	_check(TS.ferry(leg) != "", "돈이 없으면 못 탄다")
	var work: Dictionary = leg.duplicate()
	work["work"] = true
	var d0: int = gs.minutes
	_check(TS.ferry(work) == "" and gs.minutes - d0 == 3 * 1440, "짐을 나르면 하루 더 걸려 공짜")
	# 내 배
	gs.money = 3000
	gs.current_node = "ND_17_FORT_HWABUKJIN"
	gs.current_region = "MAP_17"
	gs.inside_node = true
	gs.add_item("mt_hwangpo_boat", 1)
	_check(String(Sea.boat("mt_hwangpo_boat")["port"]) == "ND_17_FORT_HWABUKJIN", "배는 가까운 항구에 매인다")
	_check(not gs.equip("mt_hwangpo_boat", "mount"), "배는 타고 다니는 칸에 못 낀다")
	var to: Array = Sea.routes("mt_hwangpo_boat").map(func(r): return r["to"])
	_check("ND_08_TOWN_HAENAM" in to and not ("ND_10_CITY_DONGRAEHYEON" in to), "황포돛배는 가까운 항구까지 %s" % [to])
	gs.add_item("mt_joun_ship", 1)
	_check(Sea.routes("mt_joun_ship").size() > to.size(), "조운선은 더 멀리")
	gs.minutes += 1440 * 100
	_check(Sea.upkeep_due("mt_hwangpo_boat") == 60, "정박료는 한 달 치까지만")
	gs.weather = "storm"
	_check(Sea.sail("mt_hwangpo_boat", "ND_08_TOWN_HAENAM") != "", "풍랑에는 못 나간다")
	gs.weather = "clear"
	var m0: int = gs.money
	_check(Sea.sail("mt_hwangpo_boat", "ND_08_TOWN_HAENAM") == "" and gs.money == m0 - 60, "밀린 정박료만 낸다")
	_check(String(Sea.boat("mt_hwangpo_boat")["port"]) == "ND_08_TOWN_HAENAM", "배가 함께 간다")
	_check(Sea.sail("mt_joun_ship", "ND_08_TOWN_JINDO") == "" or gs.current_node == "ND_17_FORT_HWABUKJIN", "다른 배는 남는다")
	gs.current_node = "ND_08_TOWN_JINDO"
	_check(Sea.sail("mt_hwangpo_boat", "ND_08_TOWN_HAENAM") != "", "다른 항구의 배는 못 몬다")
	_check(Sea.call_boat("mt_hwangpo_boat") == "" and Sea.sail("mt_hwangpo_boat", "ND_08_TOWN_HAENAM") != "", "부른 배는 며칠 뒤에 온다")
	gs.weather = "clear"
	gs.minutes += 1440 * 2
	_check(Sea.sail("mt_hwangpo_boat", "ND_08_TOWN_HAENAM") == "", "온 배는 몰 수 있다")
	# 저장·불러오기
	gs.equipped["mount"] = "mt_hwangpo_boat"
	var data = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.deserialize_state(data)
	_check(String(gs.equipped.get("mount", "")) == "", "옛 저장에서 타고 있던 배는 내린다")
	_check(String(Sea.boat("mt_hwangpo_boat")["port"]) == "ND_08_TOWN_HAENAM", "불러와도 배 자리는 그대로")
	# 바다·나루 사건
	for k in ["sea", "river"]:
		gs.dialogue_queue.clear()
		_check(RES.try_water_scene(k, "ND_17_FORT_HWABUKJIN", ["MAP_17"]) and gs.dialogue_queue.size() == 1, "%s 사건" % k)
	# 울릉도: 걸어서는 못 가고 배로만
	var isle := "ND_04_ISLAND_ULLEUNGDOKDO"
	gs.discovered[isle] = true
	_check(TS.find_path("ND_04_TOWN_ULJIN", isle, false, true).is_empty(), "울릉도는 걸어서 못 간다")
	_check(not TS.find_path("ND_04_TOWN_ULJIN", isle).is_empty(), "울진에서 울릉도로 배가 간다")
	# 추자도·흑산도·백령도: 배로만 가고, 섬 물건은 그 섬에서만 판다
	var TR = load("res://scripts/systems/TradeSystem.gd")
	var isles := {"ND_08_ISLAND_CHUJADO": ["ND_08_TOWN_HAENAM", "sp_chuja_myeolchijeot", "ev_island_chuja"],
		"ND_08_ISLAND_HEUKSANDO": ["ND_08_TOWN_JINDO", "sp_heuksan_hongeo", "ev_island_heuksan"],
		"ND_12_ISLAND_BAENGNYEONGDO": ["ND_12_TOWN_JANGYEON", "sp_baengnyeong_jayeom", "ev_island_baengnyeong"]}
	for nid in isles:
		var port: String = isles[nid][0]
		var good: String = isles[nid][1]
		_check(TS.find_path(port, nid).is_empty(), "%s 듣기 전에는 못 간다" % nid)
		gs.discovered[nid] = true
		_check(TS.find_path(port, nid, false, true).is_empty() and TS.find_path(port, nid).size() == 1, "%s 배로만 간다" % nid)
		gs.current_node = nid
		gs.current_region = db.region_of_node(nid)
		_check(TR.shop_list().any(func(x): return String(x["id"]) == good), "%s 섬 물건" % good)
		for n in db.nodes_in(gs.current_region):
			if String(n["id"]) != nid and ("market" in n["facilities"] or "market5" in n["facilities"]):
				gs.current_node = String(n["id"])
				_check(not TR.shop_list().any(func(x): return String(x["id"]) == good), "%s 는 %s 에 없다" % [good, n["name"]])
		_check(db.get_row(isles[nid][2])["stages"].any(func(s): return String(s["node"]) == nid), "%s 이야기" % nid)
	_check(TS.find_path("ND_08_TOWN_HAENAM", "ND_17_FORT_HWABUKJIN").size() == 1, "해남에서 제주는 여전히 바로 간다")
	# 화면: 뱃길 목록과 뱃길 장면
	main.in_battle = false
	main.title_active = false
	main.title_view.hide()
	if main.intro_view:
		main.intro_view.hide()
	gs.dialogue_queue.clear()
	gs.reveal_queue.clear()
	gs.current_node = "ND_17_FORT_HWABUKJIN"
	gs.current_region = "MAP_17"
	gs.weather = "clear"
	gs.money = 1000
	main._open_ferry()
	_check(main.menu.visible and main.menu_list.find_children("*", "Button", true, false).size() >= 2, "뱃길 목록이 열린다")
	main._close_menu()
	main.traveler.start(TS.find_path("ND_17_FORT_HWABUKJIN", "ND_08_TOWN_HAENAM"))
	_check(gs.current_node == "ND_08_TOWN_HAENAM", "해남에 닿는다")
	await process_frame
	await process_frame
	_check(Flow.active(), "뱃길 장면이 뜬다")
	for c in main.overlay.get_children():
		if c.has_method("_waves"):
			c._close()
	_check(not Flow.active(), "뱃길 장면을 닫는다")
	print("sea_test 결과: %d 통과, %d 실패" % [_ok, _ng])
	quit(1 if _ng > 0 else 0)
