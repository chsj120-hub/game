extends SceneTree
## 싸움 채비(고개 소식·야영), 본업 명성, 권역별 적 등급, 난이도 표시, 전투·제작 특전 (docs/적_등장_규칙.md 7~9)

var main: Control
var gs
var db
var TS
var PS
var CS
var fail := false
var _finished := 0


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[GROWTH] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _new(cls := "cls_eosa", sc := "sc_main_eosa") -> void:
	load("res://scripts/systems/NewGameSetup.gd").new_game(cls, sc)
	gs.rng.seed = 5


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	TS = load("res://scripts/systems/TravelSystem.gd")
	PS = load("res://scripts/systems/PassSystem.gd")
	CS = load("res://scripts/systems/CallingSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	_camp()
	_news()
	_calling()
	_calling_hooks()
	_region_rank()
	_title()
	_perks()
	check(_finished == 7, "일곱 항목이 모두 끝까지 돌았다 (%d)" % _finished)
	print("[GROWTH] ", "실패 있음" if fail else "모두 통과")
	quit(1 if fail else 0)


func _camp() -> void:
	_new()
	var before: Dictionary = gs.hero_combat_stats()
	load("res://scripts/systems/SurvivalSystem.gd").camp("none", "guard")
	gs.fatigue = 0.0
	gs.satiety = 100.0
	var after: Dictionary = gs.hero_combat_stats()
	check(gs.field_statuses.has("BUFF_CAMP_READY"), "야영에서 싸움 채비를 하면 다음 날 상태가 붙는다")
	check(absf(float(after["atk"]) / float(before["atk"]) - 1.08) < 0.03 and float(after["def"]) > float(before["def"]), "공격·방어가 오른다 (공 %.1f→%.1f, 방 %.1f→%.1f)" % [before["atk"], after["atk"], before["def"], after["def"]])
	gs.advance_minutes(2 * 1440)
	check(not gs.field_statuses.has("BUFF_CAMP_READY"), "이틀이 지나면 풀린다")
	check(main.camp_view.act_buttons.has("guard"), "야영 화면에 싸움 채비 단추가 있다")
	_finished += 1


func _news() -> void:
	_new()
	var FS = load("res://scripts/systems/FacilitySystem.gd")
	var id := "pass_yeoju_east"
	gs.current_node = String(PS.row(id)["a"])
	gs.current_region = db.region_of_node(gs.current_node)
	for n in db.nodes_in(gs.current_region):
		if db.node_has(String(n["id"]), "jumak") and not n.get("hidden", false):
			gs.current_node = String(n["id"])
			break
	var acts: Array = FS.actions("jumak").filter(func(a): return a["id"] == "pass_news")
	check(acts.size() == 1 and not acts[0].get("disabled", false), "주막에 [고개 소식 묻기]가 있다")
	load("res://scripts/ui/menus/FacilityMenu.gd")._facility_action(main, "jumak", "pass_news")
	check(PS.is_known(id), "눌러서 물으면 이 고장 고개를 안다")
	check(PS.news_entries().size() == PS.near(gs.current_region).size() and "길목" in String(PS.news_entries()[0]["text"]), "소식 창에 고개마다 한 줄씩 나온다")
	check(FS.actions("jumak").filter(func(a): return a["id"] == "pass_news")[0]["disabled"], "같은 장날에는 다시 못 묻는다")
	gs.current_region = "MAP_17"
	check(PS.news_action().is_empty(), "고개가 없는 제주에는 없다")
	_finished += 1


func _calling() -> void:
	for cls in ["cls_merchant", "cls_eosa", "cls_dosa"]:
		_new(cls, {"cls_merchant": "sc_jeju_mandeok", "cls_eosa": "sc_main_eosa", "cls_dosa": "sc_main_dosa"}[cls])
		var far := ""
		for r in db.table("03_specialties.json", "specialties"):
			if String(r["region"]) != gs.current_region:
				far = String(r["id"])
				break
		var gain := {}
		for job in ["cls_merchant", "cls_eosa", "cls_dosa"]:
			var rep0: int = gs.reputation
			match job:
				"cls_merchant": CS.on_sell(far, int(db.get_row(far)["base_price"]) * 12)
				"cls_eosa": CS.on_gwana_work(1)
				"cls_dosa": CS.on_battle(20)
			gain[job] = gs.reputation - rep0
		check(gain[cls] > 0 and gain.keys().all(func(k): return k == cls or gain[k] == 0), "%s 제 일에서만 본업 명성을 얻는다 %s" % [cls, str(gain)])
		var prov: Dictionary = gs.province_rep.duplicate()
		for i in 60:
			CS.on_sell(far, 100000)
			CS.on_gwana_work(3)
			CS.on_battle(100)
			CS.on_craft("forge", 3)
		check(is_equal_approx(CS.got(), float(CS.cap())), "한 장(5일)에 %d까지만 쌓인다" % CS.cap())
		check(gs.province_rep == prov, "본업 명성은 도 명성에는 더하지 않는다")
		gs.minutes += 5 * 1440
		check(CS.got() == 0.0, "장날이 바뀌면 다시 쌓는다")
	check(CS.cfg()["cap"].size() == 5, "신분 다섯 단계의 상한이 있다")
	_finished += 1


## 실제 판매·봉납·제작 자리에 연결되어 있는가
func _calling_hooks() -> void:
	_new("cls_merchant", "sc_jeju_mandeok")
	var TR = load("res://scripts/systems/TradeSystem.gd")
	for n in db.nodes_in(gs.current_region):
		if db.node_has(String(n["id"]), "market"):
			gs.current_node = String(n["id"])
			break
	var far := ""
	var near := ""
	for r in db.table("03_specialties.json", "specialties"):
		if String(r["region"]) == gs.current_region:
			near = String(r["id"])
		elif int(r["tier"]) == 1 and far == "":
			far = String(r["id"])
	gs.add_item(near, 5)
	gs.add_item(far, 5)
	TR.sell(near, 5)
	check(CS.got() == 0.0, "산지에서 판 특산물은 치지 않는다")
	TR.sell(far, 5)
	check(CS.got() > 5.0, "먼 고장 특산물을 팔면 쌓인다 (%.1f)" % CS.got())
	_new()
	var her: Dictionary = {}
	for h in db.heritage_list():
		if int(h["tier"]) == 1:
			her = h
			break
	for n in db.docs["regions.json"]["nodes"]:
		if db.node_has(String(n["id"]), "gwana"):
			gs.current_node = String(n["id"])
			gs.current_region = db.region_of_node(gs.current_node)
			break
	gs.heritage_state[her["id"]] = "pending"
	gs.add_item(String(her["reward"]))
	check(load("res://scripts/systems/HeritageSystem.gd").resolve(String(her["id"]), "donate") == "" and CS.got() > 5.0, "유산을 봉납하면 어사의 본업으로 쌓인다 (%.1f)" % CS.got())
	_finished += 1


func _region_rank() -> void:
	_new()
	var bands: Dictionary = db.overview["movement"]["encounter"]["region_rank"]
	var ids: Array = db.regions().map(func(r): return String(r["id"]))
	check(ids.all(func(r): return bands.has(r) and int(bands[r][0]) <= 2 and int(bands[r][1]) >= 2), "17개 권역 모두 산 하한(2 이하)과 관도 상한(2 이상)이 있다")
	gs.rank = 5
	check(["MAP_02", "MAP_09", "MAP_17"].all(func(r): return TS.threat_rank("road", r) == 2 and TS.threat_rank("mountain", r) == 5), "신분 5: 세 시작 권역의 관도는 2등급, 산길은 5등급")
	check(TS.threat_rank("road", "MAP_16") == 4 and TS.threat_rank("road", "MAP_10") == 5, "신분 5: 함경 북부 관도는 4등급, 경상 남부 관도는 5등급")
	check(TS.threat_rank("water", "MAP_02") == 5 and TS.threat_rank("", "MAP_02") == 5, "물길과 수배에는 상한이 없다")
	gs.rank = 1
	check(ids.all(func(r): return TS.threat_rank("road", r) == 1), "신분 1은 어느 관도에서나 1등급")
	check(TS.threat_rank("mountain", "MAP_16") == 2 and "산길" in TS.region_threat_text("MAP_16"), "신분 1이 함경 산길에 들면 2등급 적 — 들어설 때 알린다")
	# 3~5등급 일반·정예 적은 어딘가에서는 반드시 만날 수 있어야 한다(권역이 빈 적은 이야기 전투 전용)
	var lost := []
	for e in db.table("12_enemies.json", "enemies"):
		if int(e.get("boss_tier", 0)) > 0 or int(e["tier"]) < 3 or e.get("spawn_conditions", {}).get("regions", ["*"]).is_empty():
			continue
		var met := false
		for rk in range(int(e["tier"]) - 1, 6):
			gs.rank = rk
			for r in e.get("spawn_conditions", {}).get("regions", ["*"]):
				gs.current_region = String(r) if String(r) != "*" else "MAP_16"
				for ter in e["spawn_conditions"].get("terrains", ["road"]):
					gs.minutes = 600 if String(e["spawn_conditions"].get("allowed_time", "ANY")) != "NIGHT_ONLY" else 60
					var pool: Array = TS.early_filter(TS.encounter_pool(String(ter), ""), TS.early_rule(Vector2(-1.0e6, -1.0e6), String(ter)), TS.threat_rank(String(ter)))
					met = met or pool.any(func(x): return x["id"] == e["id"])
		if not met:
			lost.append(e["name"])
	check(lost.is_empty(), "3~5등급 적은 모두 어느 길에선가 만난다 %s" % str(lost))
	var a: Vector2 = db.node_pos("ND_07_CITY_JEONJUJEONRAGAMYEONG")
	var runs: Array = TS.terrain_runs("MAP_07", a, a + Vector2(1400, 0))
	var sum := 0.0
	for r in runs:
		sum += r[0].distance_to(r[1])
	check(absf(sum - 1400.0) < 1.0 and runs.any(func(r): return r[2]) and runs.any(func(r): return not r[2]), "지도 길 미리보기가 산길과 평지로 나뉜다 (%d토막)" % runs.size())
	_finished += 1


func _title() -> void:
	var TV = load("res://scripts/ui/modals/TitleView.gd")
	var seen := {}
	for h in TV.HEROES:
		var c: Dictionary = db.class_row(String(h["cls"]))
		seen[String(h["cls"])] = String(c.get("difficulty", ""))
		check(String(c.get("difficulty", "")) != "" and String(c.get("difficulty_note", "")) != "" and CS.desc(String(h["cls"])) != "", "%s: 난이도 %s · %s" % [h["name"], c.get("difficulty", ""), CS.desc(String(h["cls"]))])
	check(String(seen["cls_merchant"]).begins_with("쉬움") and String(seen["cls_dosa"]) != String(seen["cls_eosa"]), "상인이 가장 쉽고 도사가 가장 어렵게 적혀 있다")
	_finished += 1


## 특전은 같은 자리에서 앞 판을 하다 새 회차를 시작해도 바로 든다
func _perks() -> void:
	for cls in ["cls_merchant", "cls_eosa", "cls_dosa"]:
		_new(cls, {"cls_merchant": "sc_jeju_mandeok", "cls_eosa": "sc_main_eosa", "cls_dosa": "sc_main_dosa"}[cls])
		var s0: Dictionary = gs.hero_combat_stats().duplicate()
		var hp0: float = gs.hp_max()
		var d0 := float(gs.class_passive().get("craft_material_discount", 0.0))
		gs.ng_perks = ["ng_veteran", "ng_workshop"]
		var s1: Dictionary = gs.hero_combat_stats()
		var hp: float = gs.hp_max() - hp0
		check(hp == (5.0 if cls == "cls_merchant" else 20.0) and float(s1["def"]) >= float(s0["def"]) and (cls == "cls_merchant" or float(s1["def"]) > float(s0["def"])), "%s [백전의 몸] 체력 +%d, 방어 %.1f→%.1f" % [cls, int(hp), s0["def"], s1["def"]])
		check(float(gs.class_passive().get("craft_material_discount", 0.0)) > d0, "%s [장인의 손때] 재료 절감 %.2f→%.2f" % [cls, d0, float(gs.class_passive().get("craft_material_discount", 0.0))])
		_new(cls, {"cls_merchant": "sc_jeju_mandeok", "cls_eosa": "sc_main_eosa", "cls_dosa": "sc_main_dosa"}[cls])
		check(is_equal_approx(gs.hp_max(), hp0) and is_equal_approx(float(gs.hero_combat_stats()["def"]), float(s0["def"])), "%s 새 판에는 특전이 남지 않는다" % cls)
	_finished += 1
