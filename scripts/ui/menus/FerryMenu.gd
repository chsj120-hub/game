class_name FerryMenu
extends RefCounted
## 나루터 뱃길 목록: 삯배(뱃삯 내역·걸어갈 때와 견주기·장사 귀띔) · 짐 나르고 얻어 타기 · 내 배


static func open(host) -> void:
	var gs := GameState
	var e := []
	MainMenuModal._home_entry(host, e)
	for leg in DataDB.neighbors(gs.current_node):
		if String(leg["kind"]) != "ferry":
			continue
		var to := String(leg["to"])
		if not SeaSystem.known(to):
			continue
		var ride: Dictionary = leg.duplicate()
		ride["from"] = gs.current_node
		var q := SeaSystem.fare_quote(leg)
		var days := maxi(1, int(leg.get("days", 1)) - CompanionSystem.ferry_days_reduction())
		var hint := PackedStringArray()
		if q["lines"].size() > 1:
			hint.append(" · ".join(PackedStringArray(q["lines"])))
		var walk := TravelSystem.find_path(gs.current_node, to, false, true)
		if walk.is_empty():
			hint.append("걸어서는 못 가는 곳")
		else:
			hint.append("걸으면 약 %d일" % maxi(1, int(round(TravelSystem.eta_minutes(walk) / TravelSystem.WALK_MINUTES_PER_DAY))))
		var tip := SeaSystem.trade_tip(to)
		if tip != "":
			hint.append(tip)
		if leg.get("wind", false):
			hint.append("풍랑 땐 쉼")
		e.append({"text": "%s 행 (%d일 · %d냥)" % [DataDB.display_name(to), days, int(q["fare"])], "hint": " · ".join(hint), "cb": _ride.bind(host, ride)})
		if gs.money < int(q["fare"]):
			var work: Dictionary = ride.duplicate()
			work["work"] = true
			e.append({"text": "   짐 나르고 얻어 타기 (%d일 · 0냥)" % (days + 1), "cb": _ride.bind(host, work)})
	for id in SeaSystem.owned():
		_boat_entry(host, e, String(id))
	host.open_menu("나루터 뱃길", e)


static func _ride(host, leg: Dictionary) -> void:
	host._close_menu()
	host.traveler.start([leg])


static func _boat_entry(host, e: Array, id: String) -> void:
	var gs := GameState
	var b := SeaSystem.boat(id)
	var nm := DataDB.display_name(id)
	if String(b["port"]) != gs.current_node:
		if not SeaSystem.is_port(gs.current_node):
			return
		var q := SeaSystem.call_quote(id)
		e.append({"text": "내 배 %s 부르기 (%d냥 · %d일 뒤 도착)" % [nm, int(q["cost"]), int(q["days"])], "hint": "지금 %s에 매여 있음" % DataDB.display_name(String(b["port"])),
			"disabled": gs.money < int(q["cost"]), "keep": true, "cb": func():
				var err := SeaSystem.call_boat(id)
				if err != "":
					gs.note(err)
				open(host)})
		return
	var wait := int(b["ready"]) - gs.day()
	var due := SeaSystem.upkeep_due(id)
	e.append({"text": "내 배 — %s 몰고 가기" % nm, "disabled": wait > 0, "keep": true, "cb": _sail_menu.bind(host, id),
		"hint": "%d일 뒤 도착" % wait if wait > 0 else ("뱃삯 없음 · 밀린 정박료 %d냥" % due if due > 0 else "뱃삯 없음")})


static func _sail_menu(host, id: String) -> void:
	var e := []
	for r in SeaSystem.routes(id):
		e.append({"text": "%s (%d일)" % [DataDB.display_name(String(r["to"])), int(r["days"])], "hint": SeaSystem.trade_tip(String(r["to"])), "cb": _sail.bind(host, id, String(r["to"]))})
	e.append({"text": "← 뱃길 목록", "cb": open.bind(host), "keep": true})
	host.open_menu("%s — 어느 항구로 갈까" % DataDB.display_name(id), e)


static func _sail(host, id: String, to: String) -> void:
	var gs := GameState
	var from := gs.current_node
	var t0: int = gs.day()
	var err := SeaSystem.sail(id, to)
	if err != "":
		gs.note(err)
		return
	TravelSystem.arrive(to, false)
	SeaSystem.after_voyage(from, to, maxi(1, gs.day() - t0), id)
	host.traveler.drop_route()  # 전에 걷다 만 길이 바다에서 만난 일 뒤에 되살아나지 않게
	host.traveler.pos = DataDB.node_pos(to)
	host._on_arrived(to, true)
