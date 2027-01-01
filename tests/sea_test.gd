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
	# 침몰선·수로 유적은 다른 권역에서도 길을 찾아 드나들지만, 지나가는 지름길로는 쓰지 않는다
	var wrecks: Array = db.nodes().filter(func(n): return String(n["type"]) == "wreck").map(func(n): return String(n["id"]))
	_check(wrecks.size() >= 6, "침몰선·수로 유적 %d곳" % wrecks.size())
	var rank0: int = gs.rank
	gs.rank = 3  # 차귀도로 가는 길목은 관문(차귀진)이라 신분 3이나 통행증이 있어야 지난다
	for w in wrecks:
		var had: bool = gs.discovered.has(w)
		gs.discovered[w] = true
		_check(not TS.find_path("ND_02_CITY_HANYANGGYEONGJO", w).is_empty() and not TS.find_path(w, "ND_02_CITY_HANYANGGYEONGJO").is_empty(), "%s 한양에서 오가는 길" % db.display_name(w))
		if not had:
			gs.discovered.erase(w)
	gs.rank = rank0
	_check(not TS.find_path("ND_08_TOWN_BYEOKPAJIN", "ND_08_FORT_JINDOYONGJANGSANSEONGHAENGGUNGJI").any(func(l): return String(l["to"]) == "ND_08_WRECK_MYEONGRYANGULDOLMOK"), "울돌목을 질러가지는 않는다")
	# 배가 없어도 울돌목까지 실제로 걸어 들어가고, 다른 권역으로 걸어 나온다
	var FPath = load("res://scripts/world/FreePath.gd")
	var myeong := "ND_08_WRECK_MYEONGRYANGULDOLMOK"
	_check(FPath.find("MAP_08", db.node_pos("ND_08_TOWN_HAENAM"), db.node_pos(myeong)).size() >= 2, "울돌목 자유 이동 길")
	for trip in [["ND_08_TOWN_BYEOKPAJIN", myeong], [myeong, "ND_08_TOWN_BYEOKPAJIN"]]:
		gs.current_node = trip[0]
		gs.current_region = "MAP_08"
		gs.fatigue = 0.0
		var route: Array = TS.find_path(trip[0], trip[1])
		main.traveler.start(route)
		var frames := 0
		while main.traveler.moving and frames < 4000:
			gs.flags["enc_grace_until"] = gs.minutes + 100000
			gs.road_event_cd = gs.minutes + 100000  # 길 위 사건도 걸음을 멈춘다
			main.traveler._process(0.1)
			frames += 1
		if gs.current_node != trip[1]:
			print("멈춘 까닭 ", gs.dialogue_queue.map(func(e): return e["dialogue"].get("title", "")), " 프레임 ", frames, " 포만 ", gs.satiety)
		_check(gs.current_node == trip[1], "%s → %s 걸어서 닿는다 (구간 %d, %.0f분, 피로 %.0f)" % [db.display_name(trip[0]), db.display_name(trip[1]), route.size(), TS.eta_minutes(route), gs.fatigue])
	gs.dialogue_queue.clear()
	gs.reveal_queue.clear()
	# 섬 안내는 걸어가라고 하지 않고 나루를 알려 준다
	main.map_modal.focus_node("ND_08_ISLAND_HEUKSANDO")
	_check(main.map_modal.info.text.contains("뱃길") and not main.map_modal.info.text.contains("걸어가면") and main.map_modal.clue_at == "ND_08_TOWN_JINDO", "섬 길 안내")
	main.map_modal.close()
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
	await _shops(main, gs, db, TR)
	main.in_battle = true  # 화면이 대화를 먼저 꺼내 가지 않게
	await _wreck_rumor(gs, db, Sea)
	main.in_battle = false
	await _ride(main, gs, db, TS, Flow)
	await _fights(main, gs, db, Sea, TS)
	print("sea_test 결과: %d 통과, %d 실패" % [_ok, _ng])
	quit(1 if _ng > 0 else 0)


func _at(gs, db, nid: String, inside := true) -> void:
	gs.current_node = nid
	gs.current_region = db.region_of_node(nid)
	gs.inside_node = inside
	gs.field_pos = Vector2.INF


## 배는 바닷가 항구의 나루터에서만, 말은 역참에서만 판다
func _shops(_main, gs, db, TR) -> void:
	var Shelf = load("res://scripts/ui/modals/ShopShelf.gd")
	var Sea = load("res://scripts/systems/SeaSystem.gd")
	gs.rank = 3
	var ports := 0
	for n in db.nodes():
		var nid := String(n["id"])
		var fac: Array = n["facilities"]
		if not ("ferry" in fac or "yeokcham" in fac):
			continue
		_at(gs, db, nid)
		var has := func(f: String): return Shelf.list_at(f).any(func(x): return Sea.is_boat(String(x["id"])))
		var port: bool = "ferry" in fac and Sea.is_port(nid)
		ports += int(port)
		if "ferry" in fac and has.call("ferry") != port:
			_check(false, "%s 나루터의 배" % nid)
		for f in fac:
			if f != "ferry" and has.call(String(f)):
				_check(false, "%s %s 에서 배를 판다" % [nid, f])
	_check(ports >= 40, "배를 파는 항구 %d곳" % ports)
	_at(gs, db, "ND_17_FORT_HWABUKJIN")
	gs.inventory = {}
	gs.money = 3000
	gs.equipped["mount"] = "mt_junma"
	var boats: Array = Shelf.list_at("ferry").filter(func(x): return String(x["id"]) == "mt_hwangpo_boat")
	_check(boats.size() == 1 and TR.buy(boats[0], 1) and String(gs.equipped["mount"]) == "mt_junma", "배를 사도 타던 말은 그대로")
	_check(String(Sea.boat("mt_hwangpo_boat")["port"]) == "ND_17_FORT_HWABUKJIN", "산 나루에 배를 매어 둔다")


## 침몰선 곁을 지나는 뱃길에서만 소문을 듣고, 다 들은 곳은 다시 나오지 않는다
func _wreck_rumor(gs, db, Sea) -> void:
	var her = load("res://scripts/systems/HeritageSystem.gd")
	for n in db.nodes():
		if String(n["type"]) == "wreck":
			gs.discovered.erase(String(n["id"]))
			gs.rumors.erase(String(n["id"]))
			gs.sighted.erase(String(n["id"]))
			for h in db.heritages_at(String(n["id"])):
				_check(her.required_minigame(h) == "mg_salvage", "%s 은(는) 배가 있어야 건진다" % n["name"])
	var taean := "ND_06_WRECK_TAEANMADOCHIMMOLSEON"
	_check(Sea.wreck_on_way("ND_02_TOWN_NAMYANG", "ND_06_TOWN_BORYEONGHYEONCHUNGCHEONGSUYEONGSEONG") == taean, "남양에서 보령으로 가면 태안을 지난다")
	_check(Sea.wreck_on_way("ND_06_TOWN_BORYEONGHYEONCHUNGCHEONGSUYEONGSEONG", "ND_02_TOWN_NAMYANG") == taean, "거꾸로 가도 지난다")
	_check(Sea.wreck_on_way("ND_17_FORT_HWABUKJIN", "ND_08_TOWN_HAENAM") == "", "제주 해남 사이에는 없다")
	_check(Sea.wreck_scene(taean, "ND_06_TOWN_TAEAN"), "침몰선 소문 장면")
	var d: Dictionary = gs.dialogue_queue.back()["dialogue"]
	load("res://scripts/systems/DialogueSystem.gd").apply_choice(d, "ask")
	_check(gs.rumors.has(taean) and Sea.wreck_on_way("ND_02_TOWN_NAMYANG", "ND_06_TOWN_TAEAN") == "", "소문을 들으면 다시 나오지 않는다")
	gs.dialogue_queue.clear()


## 역참 이동: 말 장면이 먼저, 다른 권역으로 넘어가면 영상은 그 뒤에
func _ride(main, gs, db, TS, Flow) -> void:
	if main.dlg != null:  # 앞 시험에서 떠 있던 대화가 있으면 장면이 기다린다
		main.dlg.queue_free()
		main.dlg = null
	gs.reveal_queue.clear()
	gs.dialogue_queue.clear()
	gs.weather = "clear"
	gs.fatigue = 0.0
	gs.money = 5000
	var st: Array = db.nodes_in("MAP_02").filter(func(n): return "yeokcham" in n["facilities"]).map(func(n): return String(n["id"]))
	_at(gs, db, st[0])
	var why := []
	var to := ""
	for s in st:
		if s != gs.current_node:
			gs.discovered[s] = true
			why.append(TS.station_fast_travel(s))
			if why[-1] == "":
				to = s
				break
	_check(to != "" and gs.current_node == to and not gs.reveal_queue.is_empty() and String(gs.reveal_queue[0]["kind"]) == "ride", "역참 이동은 말 장면부터 %s" % [why])
	main._close_all_modals()
	main._close_menu()
	for i in 3:
		await process_frame
	var ride = main.overlay.get_children().filter(func(c): return c.has_method("_rider"))
	_check(Flow.active() and ride.size() == 1, "말 달리는 장면이 뜬다")
	if ride.size() == 1:
		ride[0]._close()
	gs.reveal_queue.clear()
	await process_frame
	_check(not Flow.active(), "말 장면을 닫는다")
	# 다른 권역 역참으로 가면 그 고장 영상은 말 장면 뒤에, 거점 귀환은 육지면 말·섬이면 배
	var OP = load("res://scripts/systems/OutpostSystem.gd")
	var home0: String = gs.home_node
	main.in_battle = true  # 화면이 장면을 먼저 꺼내 가지 않게
	var far := ""
	for n in db.nodes_in("MAP_05"):
		if "yeokcham" in n["facilities"]:
			_at(gs, db, st[0])
			gs.reveal_queue.clear()
			gs.discovered[String(n["id"])] = true
			if TS.station_fast_travel(String(n["id"])) == "":
				far = String(n["id"])
				break
	var kinds: Array = gs.reveal_queue.map(func(e): return String(e["kind"]))
	_check(far != "" and kinds.find("ride") == 0 and kinds.find("clip") > 0, "권역을 넘으면 말 장면 다음에 고장 영상 %s" % [kinds])
	for h in [[st[1], "ride"], ["ND_17_TOWN_JOCHEON", "voyage"]]:
		if db.get_row(h[0]).is_empty() and db.node_pos(h[0]) == Vector2.ZERO:
			_check(false, "거점 노드가 없다 %s" % h[0])
			continue
		_at(gs, db, st[0])
		gs.weather = "clear"
		gs.money = 50000
		gs.home_node = h[0]
		gs.reveal_queue.clear()
		var err: String = OP.return_home()
		kinds = gs.reveal_queue.map(func(e): return String(e["kind"]))
		_check(err == "" and gs.current_node == h[0] and not kinds.is_empty() and kinds[0] == h[1], "거점 귀환 %s: %s 장면부터 %s %s" % [h[0], h[1], kinds, err])
	gs.home_node = home0
	gs.reveal_queue.clear()
	gs.dialogue_queue.clear()
	main.in_battle = false


func _pick(main, d: Dictionary, id: String) -> void:
	main.dlg = null
	main._on_dialogue_done(id, {"dialogue": d})


func _fights(main, gs, db, Sea, TS) -> void:
	var Sp = load("res://scripts/systems/SpecialSystem.gd")
	var port := "ND_08_TOWN_HAENAM"
	gs.party = []
	gs.hp = gs.hp_max()
	gs.flags.erase("sea_fight_day")
	gs.rank = 1
	_check(not Sea.fight_ready(), "신분 1은 바다 싸움이 없다")
	gs.rank = 2
	_check(Sea.fight_ready(), "신분 2부터 만난다")
	# 값을 치르거나 달아나기
	_at(gs, db, port, false)
	gs.reveal_queue.clear()
	gs.dialogue_queue.clear()
	main.in_battle = true  # 화면이 대화를 먼저 꺼내 가지 않게
	_check(Sea.fight_scene(port, ["MAP_08"], false) and not Sea.fight_ready(), "싸움 장면이 뜨고 며칠은 다시 안 나온다")
	var d: Dictionary = gs.dialogue_queue.pop_back()["dialogue"]
	main.in_battle = false
	_check(not d["choices"].any(func(c): return "{" in String(c["text"])), "선택지 값이 채워진다 %s" % [d["choices"].map(func(c): return c["text"])])
	gs.money = 1000
	_pick(main, d, "pay")
	_check(gs.money == 950 and not main.in_battle, "값을 치르면 싸우지 않는다")
	gs.fatigue = 10.0
	var t0: int = gs.minutes
	_pick(main, d, "flee")
	_check(gs.fatigue > 10.0 and gs.minutes > t0, "남의 배로 달아나면 시간과 기운을 잃는다")
	var in_fight: Dictionary = Sp.flee_cost({"terrain": "water", "sea": true})
	_check(gs.minutes - t0 <= int(in_fight["minutes"]) and gs.fatigue - 10.0 <= float(in_fight["fatigue"]) + 0.01, "먼저 달아나는 값이 싸우다 도망치는 값보다 크지 않다")
	d["choices"][1]["free"] = true
	var f0: float = gs.fatigue
	_pick(main, d, "flee")
	_check(gs.fatigue == f0, "내 배로 달아나면 잃는 것이 없다")
	gs.dialogue_queue.clear()
	# 여정 가운데 / 뱃길 끝에서 이김·짐·물러남
	for case in [["victory", true], ["victory", false], ["flee", true], ["flee", false], ["defeat", true], ["defeat", false]]:
		var mid: bool = case[1]
		main._close_all_modals()
		main._close_menu()
		_at(gs, db, port, false)
		gs.hp = gs.hp_max()
		gs.dialogue_queue.clear()
		gs.reveal_queue.clear()
		main.traveler.drop_route()
		if mid:  # 배에서 내려 걸어갈 길이 남아 있다
			main.traveler.legs = TS.find_path(port, "ND_08_FORT_JINDOYONGJANGSANSEONGHAENGGUNGJI").filter(func(l): return String(l["kind"]) != "ferry")
			main.traveler.pos = db.node_pos(port)
		var dd: Dictionary = d.duplicate(true)
		dd["resume_travel"] = true
		_pick(main, dd, "fight")
		_check(main.in_battle and main.battle.instance.get("sea", false) and float(main.battle.engine.enemy_scale) < 1.0, "바다 싸움이 시작된다")
		main._on_battle_finished(case[0], {"money": 10, "reputation": 1, "killed": [], "drops": [], "escape": "flee"})
		var label := "%s · %s" % [case[0], "길이 남음" if mid else "뱃길 끝"]
		_check(not main.in_battle, "%s 싸움이 끝난다" % label)
		if case[0] == "defeat":
			_check(not main.traveler.moving and main.traveler.legs.is_empty() and gs.inside_node and "jumak" in db.get_row(gs.current_node)["facilities"], "%s 주막으로 실려 간다" % label)
		elif mid:
			_check(main.traveler.moving, "%s 가던 길을 잇는다" % label)
		else:
			_check(not main.traveler.moving and main.get_node("/root/GameState").inside_node and not main.menu.visible, "%s 닿은 거점에 바로 들어간다" % label)
	main.traveler.drop_route()
	# 어느 항구에서 져도 살아난 곳에서 한양까지 돌아올 수 있다
	var SV = load("res://scripts/systems/SurvivalSystem.gd")
	var stuck := []
	for p in Sea.doc()["ports"]:
		_at(gs, db, String(p), false)
		gs.money = 100
		SV.rescue_to_inn()
		var at: String = gs.current_node
		gs.rank = 3
		if not ("jumak" in db.get_row(at)["facilities"]) or TS.find_path(at, "ND_02_CITY_HANYANGGYEONGJO").is_empty():
			stuck.append("%s→%s" % [p, at])
	_check(stuck.is_empty(), "져서 갇히는 항구 %s" % [stuck])
	# 자리마다 어떤 무리가 나오는지, 뱃길마다 몇 번이나 만나는지
	gs.rank = 3
	gs.hp = gs.hp_max()
	gs.money = 1000
	var seen := {"wreck": 0, "fight": 0, "other": 0, "none": 0}
	for i in 400:
		gs.dialogue_queue.clear()
		gs.reveal_queue.clear()
		gs.rumors.erase("ND_06_WRECK_TAEANMADOCHIMMOLSEON")
		gs.minutes += 1440 * 12
		_at(gs, db, "ND_06_TOWN_TAEAN", false)
		Sea.after_voyage("ND_02_TOWN_NAMYANG", "ND_06_TOWN_TAEAN", 1)
		var k := "none"
		if not gs.dialogue_queue.is_empty():
			var key := String(gs.dialogue_queue.back()["dialogue"]["key"])
			k = "wreck" if key == "sea_wreck" else ("fight" if key.begins_with("sea_fight") else "other")
		seen[k] += 1
	_check(seen["wreck"] > 40 and seen["fight"] > 5 and seen["fight"] < 60 and seen["none"] > 200, "뱃길 400번 %s" % [seen])
	print("뱃길 400번: ", seen, " · 달아나는 값 ", Sp.flee_text(Sea.FLEE))
	gs.dialogue_queue.clear()
	gs.reveal_queue.clear()