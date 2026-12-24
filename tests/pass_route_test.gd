extends SceneTree
## 고갯길 지름길(docs/적_등장_규칙.md 7): 관도와 고개 고르기, 길목 싸움 한 번, 소식 묻기, 관도 장삿길

const NODE_WAIT := 4000  ## 행군을 기다리는 최대 프레임

var main: Control
var gs
var db
var TS
var PS
var fail := false
var _finished := 0


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PASS] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _new(cls := "cls_eosa", sc := "sc_main_eosa") -> void:
	load("res://scripts/systems/NewGameSetup.gd").new_game(cls, sc)
	gs.rng.seed = 5


## 그 고개의 한쪽 끝에 서게 한다
func _stand(id: String, side := "a") -> void:
	var p: Dictionary = PS.row(id)
	gs.current_node = String(p[side])
	gs.current_region = db.region_of_node(gs.current_node)
	gs.field_pos = Vector2.INF


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	TS = load("res://scripts/systems/TravelSystem.gd")
	PS = load("res://scripts/systems/PassSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	_routes()
	_packs()
	_news()
	_card()
	await _march()
	_road_trade()
	check(_finished == 6, "여섯 항목이 모두 끝까지 돌았다 (%d)" % _finished)
	print("[PASS] ", "실패 있음" if fail else "모두 통과")
	quit(1 if fail else 0)


func _routes() -> void:
	_new()
	var list: Array = PS.cfg()["list"]
	var links: Array = db.docs["regions.json"]["border_links"].filter(func(b): return String(b["terrain"]) == "mountain")
	check(list.size() == links.size() and list.size() == 16, "산길 국경 %d곳마다 고개가 있다" % list.size())
	var leak := []
	var slow := []
	var beside := 0
	for p in list:
		for d in [[p["a"], p["b"]], [p["b"], p["a"]]]:
			var way: Array = TS.find_path(String(d[0]), String(d[1]))
			if way.is_empty() or not PS.in_legs(way).is_empty():
				leak.append(p["id"])
			beside += 1 if way.any(func(l): return PS.has_pass_beside(l)) else 0
			var short: Array = TS.find_path(String(d[0]), String(d[1]), true)
			if not (String(p["id"]) in PS.in_legs(short)) or TS.eta_minutes(short) >= TS.eta_minutes(way):
				slow.append(p["id"])
	check(leak.is_empty(), "기본 길 찾기는 고개를 쓰지 않는다 %s" % str(leak))
	check(slow.is_empty(), "고개로 질러가면 16곳 모두 더 빠르다 %s" % str(slow))
	check(beside == 32, "관도 쪽은 '고개를 두고 돌아온 길'로 알아본다 (%d)" % beside)
	_finished += 1


func _packs() -> void:
	_new()
	var bad := []
	var kinds := {}
	for p in PS.cfg()["list"]:
		var id := String(p["id"])
		var t: int = PS.tier(id)
		for cyc in 12:
			gs.minutes = cyc * 5 * 1440 + 600
			gs.rank = 1
			_stand(id, "a")
			var one: Array = PS.pack(id)
			gs.rank = 5
			gs.minutes += 720  # 밤에도, 반대쪽에서 와도, 신분이 달라도 같은 무리
			_stand(id, "b")
			PS._pack_cache.clear()
			var rows: Array = one.map(func(e): return db.get_row(String(e)))
			var over: int = rows.filter(func(e): return int(e["tier"]) > t).size()
			if PS.pack(id) != one or one.is_empty() or one.size() > 3 or over > 1 or rows.any(func(e): return absi(int(e["tier"]) - t) > 1 or int(e.get("boss_tier", 0)) > 0):
				bad.append([id, cyc, one])
			kinds[str(one)] = true
	check(bad.is_empty(), "길목의 무리는 고개 등급에 매이고 어느 쪽·어느 신분에서도 같다 %s" % str(bad.slice(0, 3)))
	check(kinds.size() > 60, "장날마다 무리가 바뀐다 (%d가지)" % kinds.size())
	# 시작 고장 둘레의 순한 규칙은 고개에 미치지 않는다
	_new()
	var rule: Dictionary = PS.fight_rule("pass_yeoju_east")
	check(is_equal_approx(float(rule["enemy_scale"]), 0.85) and float(rule["loot_chance"]) > 0.0, "고개는 시작 고장 둘레 규칙을 받지 않는다 (%.2f)" % float(rule["enemy_scale"]))
	_finished += 1


func _news() -> void:
	_new()
	var id := "pass_yeoju_east"
	_stand(id)
	check(not PS.is_known(id) and "모름" in "\n".join(PS.card_lines(id)), "소식을 듣기 전에는 길목의 적을 모른다")
	var before: float = PS.fight_rule(id)["enemy_scale"]
	check(PS.ask_news() == "" and PS.is_known(id), "고개 소식을 물으면 이 고장 고개의 적을 안다")
	var names: Array = PS.pack(id).map(func(e): return db.display_name(String(e)))
	var text := "\n".join(PS.card_lines(id))
	check(names.all(func(n): return n in text), "안내에 적힌 적이 실제 무리와 같다 (%s)" % text)
	check(float(PS.fight_rule(id)["enemy_scale"]) < before, "알고 가면 싸움이 조금 쉽다")
	check(PS.ask_news() != "", "같은 장날에 두 번 묻지는 않는다")
	gs.minutes += 5 * 1440
	check(not PS.is_known(id), "장날이 바뀌면 다시 물어야 한다")
	_finished += 1


func _card() -> void:
	_new()
	var id := "pass_yeoju_east"
	_stand(id)
	var mm = main.map_modal
	var got := []
	var cb := func(d, by): got.append([d, by])
	mm.travel_requested.disconnect(main._start_travel)
	mm.travel_requested.connect(cb)
	mm.focus_node(String(PS.row(id)["b"]))
	mm._select(String(PS.row(id)["b"]))
	mm._refresh_card()
	check(mm.pass_text != "" and mm.card_pass_go.visible and "여주–원주 고갯길" in mm.card_pass_body.text, "지도 카드에 [고개로 질러가기]가 뜬다")
	mm._go_pass()
	mm._select(String(PS.row(id)["b"]))
	mm._go()
	check(got.size() == 2 and got[0][1] == true and got[1][1] == false, "두 단추가 서로 다른 길을 고른다 %s" % str(got))
	var near := ""
	for l in db.neighbors(gs.current_node):
		if String(l["kind"]) != "border" and gs.node_visible(String(l["to"])):
			near = String(l["to"])
	mm._select(near)
	mm._refresh_card()
	check(near != "" and mm.pass_text == "" and not mm.card_pass_go.visible, "고개가 없는 길에는 단추가 없다")
	mm.travel_requested.disconnect(cb)
	mm.travel_requested.connect(main._start_travel)
	mm.close()
	_finished += 1


## 고개를 실제로 걸어 본다. 싸움이 나거나 도착할 때까지 프레임을 돌린다
func _walk() -> String:
	for i in NODE_WAIT:
		gs.fatigue = 0.0
		gs.satiety = 100.0
		if main.in_battle:
			return "battle"
		if not main.traveler.moving:
			if main.traveler.leg_i >= main.traveler.legs.size():
				return "arrived"
			main.traveler.resume()  # 길 위 사건으로 멈췄으면 이어 걷는다
		main.traveler._process(0.2)
	return "timeout"


func _march() -> void:
	_new()
	var id := "pass_yeoju_east"
	_stand(id)
	var dest := String(PS.row(id)["b"])
	var want: Array = PS.pack(id).duplicate()
	main._start_travel(dest, true)
	check(await _walk() == "battle", "고갯마루에서 무리를 만난다")
	var met: Array = main.battle.engine.enemies.map(func(e): return String(e.id))
	check(met == want or main.battle.instance["waves"] == [want], "만난 무리가 미리 본 무리와 같다 %s" % str(want))
	check(String(main.battle.instance["pass"]) == id and float(main.battle.instance["loot_chance"]) > 0.0, "고개 싸움에는 산길 덤이 붙는다")
	# 도망치면 떠난 곳으로
	main._on_battle_finished("fled", {"money": 0, "reputation": 0, "killed": [], "drops": []})
	check(gs.current_node == String(PS.row(id)["a"]) and main.traveler.legs.is_empty() and not PS.is_open(id), "도망치면 떠난 곳으로 물러난다")
	# 다시 가서 이기면 그대로 넘고, 같은 길에서 두 번 싸우지 않는다
	main._start_travel(dest, true)
	check(await _walk() == "battle", "다시 가면 같은 무리가 있다")
	var rep: int = gs.reputation
	main._on_battle_finished("victory", {"money": 0, "reputation": 0, "killed": [], "drops": []})
	check(PS.is_open(id), "이기면 다음 장날까지 고개가 트인다")
	check(await _walk() == "arrived" and gs.current_node == dest, "싸움 뒤 이어 걸어 한 번에 넘는다")
	var gained: int = gs.reputation - rep
	check(gained > 0, "처음 넘은 고개는 명성을 준다 (+%d)" % gained)
	main._start_travel(String(PS.row(id)["a"]), true)
	check(await _walk() == "arrived", "트인 고개는 돌아올 때 싸움이 없다")
	check(gs.reputation - rep == gained, "명성은 고개마다 한 번뿐이다")
	_finished += 1


func _road_trade() -> void:
	_new("cls_merchant", "sc_jeju_mandeok")
	var id := "pass_yeoju_east"
	_stand(id)
	var sp := ""
	for r in db.table("03_specialties.json", "specialties"):
		if String(r["region"]) == "MAP_09" and int(r["base_price"]) > 100:
			sp = String(r["id"])
			break
	var TR = load("res://scripts/systems/TradeSystem.gd")
	var plain: int = TR.sell_price(sp)
	PS.on_road_taken()
	var up: int = TR.sell_price(sp)
	check(absf(float(up) / plain - 1.08) < 0.02, "관도로 돌아온 상인은 특산물을 8%% 비싸게 판다 (%d→%d)" % [plain, up])
	gs.minutes += 2 * 1440
	check(PS.road_trade_bonus() == 0.0, "이틀 뒤에는 사라진다")
	_finished += 1
