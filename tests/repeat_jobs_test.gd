extends SceneTree
## 반복 의뢰 점검: 게시판 청부·현상수배가 이 고장에서 할 수 있는 일만 내는지, 밑지지 않는지, 고을 파견 의뢰가 들른 곳에서 열리고 보낼 때의 사정으로 정산되는지

var fail := false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[REPEAT] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	await process_frame
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var SS = load("res://scripts/systems/SideSystems.gd")
	var TS = load("res://scripts/systems/TradeSystem.gd")
	var TR = load("res://scripts/systems/TravelSystem.gd")
	var OS_ = load("res://scripts/systems/OutpostSystem.gd")
	gs.new_game("cls_merchant")
	gs.rng.seed = 11
	var cfg: Dictionary = db.side_doc["board_commissions"]
	var cities: Array = db.nodes().filter(func(n): return String(n.get("type", "")) == "city")

	# 1. 어느 권역·신분에서든 토벌·수배 대상은 그 권역의 길에서 만날 수 있는 적이다
	var regions := {}
	for c in cities:
		regions[db.region_of_node(String(c["id"]))] = c
	var far := []
	var empty := []
	var texts := {}
	for rk in range(1, 6):
		gs.rank = rk
		for reg in regions:
			gs.current_region = reg
			gs.current_node = String(regions[reg]["id"])
			gs.bounties = []
			SS.refresh_bounties()
			if gs.bounties.size() < 3:
				empty.append("%s/%d" % [reg, rk])
			var ids: Array = gs.bounties.map(func(b): return String(b["enemy"]))
			for i in 4:
				var m: Dictionary = SS._make_commission("gwana", "hunt_bounty", cfg, i)
				ids.append(String(m["target_id"]))
				texts[String(m["desc"])] = true
			for id in ids:
				var seen := false
				for t in ["mountain", "road", "trail"]:
					for mins in [720, 1380]:
						gs.minutes = mins
						if TR.encounter_pool(t, "").any(func(e): return String(e["id"]) == id):
							seen = true
				gs.minutes = 720
				if not seen:
					far.append("%s/%d/%s" % [reg, rk, id])
	check(far.is_empty(), "토벌·수배 대상은 모두 그 권역 길에서 나온다 %s" % str(far.slice(0, 5)))
	check(empty.is_empty(), "수배 셋이 어느 권역·신분에서든 찬다 %s" % str(empty))
	check(texts.size() > 100, "토벌 글이 여러 가지로 나온다 (%d)" % texts.size())

	# 2. 납품 청부: 사서 내도 밑지지 않고, 받는 고을 가게에서 바로 살 수 있는 조달·교역은 없다
	var loss := []
	var here := []
	for rk in range(1, 6):
		gs.rank = rk
		for reg in regions:
			gs.current_region = reg
			gs.current_node = String(regions[reg]["id"])
			for k in ["official_supply", "gather_herb", "hunt_game", "local_trade"]:
				var m: Dictionary = SS._make_commission("x", k, cfg, 0)
				var row: Dictionary = db.get_row(String(m["target_id"]))
				var cost: float = float(row["base_price"]) * 0.72 if k == "local_trade" else float(TS.buy_price(String(row["id"])))
				if cost * int(m["need"]) > float(m["money"]):
					loss.append("%s/%d/%s" % [reg, rk, m["target_id"]])
				if k == "local_trade" and String(row["region"]) == reg:
					here.append(m["target_id"])
			for k in ["cook_brew", "craft_order"]:
				var m3: Dictionary = SS._make_commission("x", k, cfg, 0)
				if SS._make_cost(db.get_row(String(m3["target_id"]))) * int(m3["need"]) > float(m3["money"]):
					loss.append("%s/%d/%s" % [reg, rk, m3["target_id"]])
	# 다녀올 날수: 파는 고을·순찰지까지 왕복이 기한 안이고, 급한 청부는 급한 기한 안이다. 겨울에는 캘 수 있다고 하지 않는다
	var late := []
	var winter := []
	var ways := []
	for reg in regions:
		gs.current_region = reg
		gs.current_node = String(regions[reg]["id"])
		gs.rank = 3
		gs.minutes = 330 * 1440 + 600
		for i in 3:
			if "캘 수" in String(SS._make_commission("x", "gather_herb", cfg, 0)["desc"]):
				winter.append(reg)
		gs.minutes = 600
		for k in ["official_supply", "gather_herb", "local_trade", "escort_patrol"]:
			var made: Dictionary = SS._make_commission("x", k, cfg, 0)
			var goal := String(made["target_id"])
			var way := 99.0
			for p in SS._near_nodes(12.0):
				if String(p[0]["id"]) == goal or (k != "escort_patrol" and SS._node_sells(p[0], db.get_row(goal))):
					way = float(p[1])
					break
			if k == "gather_herb" and ("캘 수" in String(made["desc"]) or "약방에서" in String(made["desc"])):
				way = 0.0
			ways.append(way)
			if way * 2.0 > int(made["expire"]) - gs.day():
				late.append("%s/%s" % [reg, k])
	ways.sort()
	check(late.is_empty() and ways[-1] > 0.0, "왕복이 기한 안이다(가는 데 가운데 %.1f일, 가장 멀리 %.1f일) %s" % [ways[ways.size() / 2], ways[-1], str(late)])
	check(winter.is_empty(), "겨울에는 약초를 캐라고 하지 않는다 %s" % str(winter))
	var day0: int = gs.board_refresh_day
	gs.field_pos = Vector2(500, 500)
	gs.minutes = 40 * 1440
	SS.daily(gs.day())
	check(gs.board_refresh_day == day0, "길 위에서 날이 바뀌어도 게시판을 미리 만들지 않는다")
	gs.field_pos = Vector2.INF
	check(loss.is_empty(), "납품 청부는 밑지지 않는다 %s" % str(loss.slice(0, 5)))
	check(here.is_empty(), "인근 교역은 다른 권역 특산물이다")

	# 3. 토벌은 적힌 적(같은 원종 포함)만 센다
	gs.rank = 3
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.current_region = "MAP_02"
	gs.board_commissions = []
	gs.bounties = []
	SS.refresh_board_commissions(true)
	var hunt: Dictionary = gs.board_commissions.filter(func(c): return c["kind"] == "hunt_bounty")[0]
	SS.accept_commission(String(hunt["id"]))
	var other: Dictionary = db.table("12_enemies.json", "enemies").filter(func(e): return int(e["tier"]) == 5 and TR._base_of(e) != TR._base_of(db.get_row(String(hunt["target_id"]))))[0]
	SS.on_kill(String(other["id"]))
	check(int(hunt["progress"]) == 0, "다른 적을 이겨도 토벌이 차지 않는다")
	check(TR._base_of(db.get_row(String(hunt["target_id"]))) in SS.wanted_ids(), "맡은 토벌의 적은 길에서 더 자주 나온다")
	for i in int(hunt["need"]):
		SS.on_kill(String(hunt["target_id"]))
	check(SS.can_complete_commission(hunt), "적힌 적을 이기면 찬다")

	# 4. 보고는 맡은 권역에서만, 옮겨 간 고장의 게시판은 여덟 종류가 다시 찬다
	gs.current_node = "ND_07_CITY_JEONJUJEONRAGAMYEONG"
	gs.current_region = "MAP_07"
	check(not SS.can_complete_commission(hunt), "다른 권역에서는 보고할 수 없다")
	SS.board_commissions_for("gwana")
	var ids2: Array = gs.board_commissions.map(func(c): return String(c["id"]))
	var uniq := {}
	for i in ids2:
		uniq[i] = true
	check(gs.board_commissions.filter(func(c): return c["region"] == "MAP_07").size() == 9 and uniq.size() == ids2.size(), "새 고장 게시판 9종, 번호 겹침 없음")
	SS.refresh_bounties()
	check(gs.bounties.all(func(b): return b["region"] == "MAP_07") and not SS.bounties_stale(), "수배도 새 고장 것으로 갈린다")
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	SS.refresh_board_commissions(true)
	var kinds := {}
	for c in gs.board_commissions.filter(func(c): return c["region"] == "MAP_02"):
		kinds[c["kind"]] = int(kinds.get(c["kind"], 0)) + 1
	check(kinds.size() == 9 and kinds.values().max() == 1, "맡은 종류는 겹치지 않고 빠진 종류만 채운다 %s" % str(kinds))
	check(SS.complete_commission(String(hunt["id"])) == "", "돌아와서 보고하면 끝난다")

	# 4-2. 위탁 운송: 맡으면 무게가 늘고, 목적지에서 한 번만 정산되고, 기한이 지나면 짐이 돌아간다
	var TV = load("res://scripts/systems/TravelSystem.gd")
	var bad_haul := []
	for rk in [1, 3, 5]:
		gs.rank = rk
		for reg in regions:
			gs.current_region = reg
			gs.current_node = String(regions[reg]["id"])
			var h: Dictionary = SS._make_commission("market", "consign_haul", cfg, 0)
			var legs: Array = TV.find_path(gs.current_node, String(h["target_id"]))
			if legs.is_empty() or db.region_of_node(String(h["target_id"])) == reg or int(h["money"]) < TV.path_fare(legs) + 35 or String(db.get_row(String(h["item"])).get("region", "")) != reg or int(String(h["desc"]).get_slice("길은 ", 1)) < 40 or int(h["load_weight"]) > 15:
				bad_haul.append("%s/%d %s" % [reg, rk, h["title"]])
	check(bad_haul.is_empty(), "운송은 어느 고장에서든 다른 권역으로 나오고 뱃삯보다 많이 번다 %s" % str(bad_haul))
	gs.rank = 1
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.inventory = {}
	gs.board_commissions = [SS._make_commission("market", "consign_haul", cfg, 0), SS._make_commission("market", "consign_haul", cfg, 1)]
	var h1: Dictionary = gs.board_commissions[0]
	var h2: Dictionary = gs.board_commissions[1]
	var w0: float = gs.carry_weight()
	check(SS.accept_commission(String(h1["id"])) == "" and is_equal_approx(gs.carry_weight(), w0 + float(h1["load_weight"])), "짐을 맡으면 무게가 바로 는다")
	h2["load_weight"] = 9999.0
	check(SS.accept_commission(String(h2["id"])) != "" and not h2["accepted"], "들 수 없는 짐은 맡지 못한다")
	h2["load_weight"] = 6.0
	var kept: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.board_commissions = []
	gs.deserialize_state(kept)
	h1 = gs.board_commissions[0]
	h2 = gs.board_commissions[1]
	check(SS.haul_weight() == float(h1["load_weight"]) and h1["target_id"] != "", "불러온 뒤에도 짐과 목적지가 남는다")
	SS.on_visit_node(gs.current_node)
	check(not h1["done"], "다른 고을에서는 정산되지 않는다")
	gs.current_node = String(h1["target_id"])
	gs.current_region = db.region_of_node(gs.current_node)
	var cash: int = gs.money
	SS.on_visit_node(gs.current_node)
	var got1: int = gs.money - cash
	SS.on_visit_node(gs.current_node)
	check(got1 >= int(h1["money"]) and gs.money - cash == got1 and is_equal_approx(gs.carry_weight(), w0), "목적지에 닿으면 한 번만 삯을 받고 짐이 준다 (%d냥)" % got1)
	SS.accept_commission(String(h2["id"]))
	gs.minutes = (int(h2["expire"]) - 1) * 1440 + 600
	while gs.day() < int(h2["expire"]):
		gs.minutes += 1440
	var w_late: float = gs.carry_weight()
	gs.current_node = String(h2["target_id"])
	cash = gs.money
	SS.on_visit_node(gs.current_node)
	check(gs.money == cash and is_equal_approx(w_late, w0), "기한이 지나면 짐이 돌아가고 삯이 없다")
	SS.daily(gs.day())
	check(not (h2 in gs.board_commissions), "기한이 지난 운송은 장부에서 빠진다")

	# 5. 고을 파견 의뢰 39개: 들른 고을에서 열리고 편지 요금이 없다
	gs.home_node = "ND_17_TOWN_JOCHEON"
	gs.outpost_lv = 3
	var closed := []
	for c in cities:
		gs.current_node = String(c["id"])
		gs.current_region = db.region_of_node(gs.current_node)
		var job: Dictionary = OS_.city_job(gs.current_node)
		if job.is_empty() or not (String(job["id"]) in OS_.open_ids()) or int(OS_.quote(String(job["id"]), 7)["letter"]) != 0 or OS_.situation_text(job) == "":
			closed.append(c["id"])
	check(closed.is_empty(), "도시마다 전용 파견 의뢰가 열린다 %s" % str(closed))
	var names := {}
	var home_job: Dictionary = OS_.city_job(gs.home_node)
	for d in 72:
		gs.minutes = d * 5 * 1440 + 600
		names[OS_.situation(home_job)["name"]] = true
	check(names.size() >= 6, "한 해 동안 같은 의뢰의 사정이 바뀐다 (%s)" % ", ".join(names.keys()))

	# 6. 정산은 보낼 때의 사정대로, 저장·불러오기 뒤에도 그대로
	gs.current_node = "ND_09_CITY_GYEONGJUBU"
	gs.current_region = "MAP_09"
	gs.minutes = 600
	gs.money = 100000
	gs.companions = {"cp_a": {"star": 1, "dupes": 0, "captured": false, "tier": 2, "bond": 0}}
	gs.party = []
	gs.barracks = ["cp_a"]
	gs.dispatch = {}
	var gj: Dictionary = OS_.city_job(gs.current_node)
	check(OS_.send("cp_a", String(gj["id"]), 7) == "", "들른 고을의 의뢰로 파견")
	var sit: Dictionary = OS_.situation(gj)
	check(String(gs.dispatch["cp_a"]["node"]) == gs.current_node and String(gs.dispatch["cp_a"]["sit"]) == String(sit["name"]), "보낸 고을과 그때의 사정을 적어 둔다")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.dispatch = {}
	gs.deserialize_state(saved)
	check(gs.dispatch.has("cp_a") and String(gs.dispatch["cp_a"].get("sit", "")) == String(sit["name"]), "불러온 뒤에도 사정이 남는다")
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.current_region = "MAP_02"
	gs.minutes += 7 * 1440
	OS_.settle_due()
	check(not gs.dispatch.has("cp_a"), "다른 고을에 있어도 기한이 되면 정산")
	var hanyang: Dictionary = OS_.city_job("ND_02_CITY_HANYANGGYEONGJO")
	var got := []
	for mult in [1.0, 1.3]:
		gs.dispatch = {"cp_a": {"type": String(hanyang["id"]), "node": gs.current_node, "since": gs.day() - 30, "until": gs.day(), "days": 30, "sit": "시험", "mult": mult}}
		var before: int = gs.money
		OS_.settle_due()
		got.append(gs.money - before)
	check(got[0] > 0 and absf(float(got[1]) / got[0] - 1.3) < 0.05, "보상은 적어 둔 배율로 셈한다 %s" % str(got))
	print("[REPEAT] ", "FAIL" if fail else "PASS")
	quit(1 if fail else 0)
