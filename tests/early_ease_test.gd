extends SceneTree
## 소문 의뢰(조건·내려놓기·칸 수·신분별 가중치·게시판)와 초반 길 위 싸움 완화(docs/적_등장_규칙.md 6)

var main: Control
var gs
var db
var RQ
var TS
var fail := false
var _finished := 0  ## 끝까지 돈 항목 수 — 스크립트 오류로 끊긴 항목은 여기서 잡힌다


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[EARLY] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _new(cls := "cls_eosa", sc := "sc_main_eosa") -> void:
	load("res://scripts/systems/NewGameSetup.gd").new_game(cls, sc)
	gs.rng.seed = 5


func _knowledge(v: int) -> void:
	for k in gs.KNOWLEDGE_KEYS:
		gs.knowledge[k] = v


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	RQ = load("res://scripts/systems/RouteQueue.gd")
	TS = load("res://scripts/systems/TravelSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	_rumor_conditions()
	_rumor_drop()
	_rumor_weights()
	_rumor_board()
	_encounters()
	_scale()
	check(_finished == 6, "여섯 항목이 모두 끝까지 돌았다 (%d)" % _finished)
	print("[EARLY] ", "실패 있음" if fail else "모두 통과")
	quit(1 if fail else 0)


## 전 권역에서 소문을 들어 본다. 들은 의뢰 행을 돌려준다
func _hear(times: int) -> Array:
	var out := []
	for r in db.regions():
		gs.current_region = String(r["id"])
		for i in times:
			gs.unlocked_quests = {}
			var qid: String = RQ.try_rumor_quest("inn")
			if qid != "":
				out.append(db.get_row(qid))
	return out


func _rumor_conditions() -> void:
	for rk in [1, 3, 5]:
		_new()
		gs.rank = rk
		_knowledge(maxi(1, rk - 1))
		var rows := _hear(6)
		var bad := rows.filter(func(q): return RQ.condition_reason(q) != "")
		check(rows.size() > 20 and bad.is_empty(), "신분%d·지식%d: 들은 소문 %d건 모두 바로 시작할 수 있다" % [rk, maxi(1, rk - 1), rows.size()])
	var slots := []
	for rk in range(1, 6):
		gs.rank = rk
		slots.append(RQ.max_rumor_active())
	check(slots == [3, 3, 4, 4, 5], "소문 칸 수가 신분 따라 %s" % str(slots))
	_finished += 1


func _rumor_drop() -> void:
	_new()
	gs.rank = 2
	_knowledge(9)
	gs.current_region = "MAP_02"
	var qid := ""
	while qid == "":
		qid = RQ.try_rumor_quest("inn")
	gs.current_region = "MAP_16"  # 멀리 와서도 내려놓을 수 있어야 한다
	check(RQ.heard_rumors().size() == 1, "다른 권역에서도 들은 소문이 보인다")
	main.journal_modal.open_journal("r:" + qid)
	var btn := _find_button(main.journal_modal.detail_box, "소문 내려놓기")
	check(btn != null, "저널 '들은 소문'에 [소문 내려놓기] 단추")
	main.journal_modal.close()
	main.codex_quest_modal.open_quests("hint") if main.codex_quest_modal.has_method("open_quests") else main.codex_quest_modal._rumor_cards()
	var btn2 := _find_button(main.codex_quest_modal, "소문 내려놓기")
	check(btn2 != null, "장부 [단서]에도 [소문 내려놓기] 단추")
	if btn2:
		btn2.pressed.emit()
	check(RQ.active_rumor_count() == 0 and not gs.unlocked_quests.has(qid), "누르면 소문 자리가 빈다")
	main.codex_quest_modal.close()
	gs.current_region = "MAP_02"
	var again := 0
	for i in 60:
		gs.unlocked_quests = {}
		if RQ.try_rumor_quest("inn") == qid:
			again += 1
	check(again == 0, "내려놓은 소문은 며칠 동안 다시 들리지 않는다")
	gs.minutes += 11 * 1440
	for i in 150:
		gs.unlocked_quests = {}
		if RQ.try_rumor_quest("inn") == qid:
			again += 1
	check(again > 0, "열흘이 지나면 다시 들을 수 있다")
	gs.unlocked_quests = {qid: true}
	gs.active_quests = {}
	check(RQ.start_quest(db.get_row(qid)) and not RQ.drop_rumor(qid), "맡은 의뢰는 내려놓기로 지워지지 않는다")
	_finished += 1


func _find_button(n: Node, text: String) -> Button:
	if n is Button and n.text == text and not n.is_queued_for_deletion():
		return n
	for c in n.get_children():
		if c.is_queued_for_deletion():
			continue
		var b := _find_button(c, text)
		if b:
			return b
	return null


func _rumor_weights() -> void:
	check(RQ.chain_end_tier(db.get_row("q_adapt_16_iron_axe_mistake")) == 5, "2등급에서 시작해 5등급으로 끝나는 연계는 5등급으로 잰다")
	check(RQ.chain_end_tier(db.get_row("q_lore_n226")) == 5 and RQ.chain_end_tier(db.get_row("q_folk_dallaegang")) == 4, "마지막 편·4등급으로 끝나는 연계")
	var low := 0.0
	var high := 0.0
	for rk in [2, 5]:
		_new()
		gs.rank = rk
		_knowledge(9)
		var rows := _hear(12)
		var big := rows.filter(func(q): return RQ.chain_end_tier(q) >= 4).size()
		if rk == 2:
			low = float(big) / rows.size()
		else:
			high = float(big) / rows.size()
	check(low < 0.2 and high > 0.55, "마지막 편 4·5등급 소문 비율: 신분2 %d%% → 신분5 %d%%" % [roundi(low * 100), roundi(high * 100)])
	_finished += 1


func _rumor_board() -> void:
	_new()
	gs.rank = 5
	_knowledge(9)
	var miss := []
	var n := 0
	for q in db.story_quests():
		if not bool(q.get("avail", {}).get("rumor_required", false)) or RQ.condition_reason(q) != "":
			continue
		gs.unlocked_quests = {String(q["id"]): true}
		gs.active_quests = {}
		gs.current_node = String(q["route"][0])
		gs.current_region = db.region_of_node(gs.current_node)
		n += 1
		var bg := String(q.get("board_group", ""))
		if not RQ.board_quests(gs.current_node, bg if bg != "" else "jumak").any(func(b): return String(b["id"]) == String(q["id"])):
			miss.append(String(q["id"]))
	check(n > 100 and miss.is_empty(), "들은 소문 %d건이 모두 의뢰 게시판에 뜬다 %s" % [n, str(miss.slice(0, 5))])
	# 그 게시판을 둔 (숨지 않은) 고장이 권역 안에 실제로 있는가
	var nowhere := []
	for q in db.story_quests():
		if not bool(q.get("avail", {}).get("rumor_required", false)):
			continue
		var bg := String(q.get("board_group", ""))
		var want: Array = {"": ["jumak", "gwana", "market", "market5"], "market": ["market", "market5"]}.get(bg, [bg])
		if not db.nodes_in(String(q["avail"]["region"])).any(func(nd): return not nd.get("hidden", false) and nd.get("facilities", []).any(func(f): return f in want)):
			nowhere.append(String(q["id"]))
	check(nowhere.is_empty(), "소문마다 맡을 게시판이 그 권역에 있다 %s" % str(nowhere))
	_finished += 1


## 한 상황에서 여러 번 굴려 {fights, max_n, over(한 싸움의 윗등급 최대 수), elite_over, elite_pack, elite} 를 센다
func _sample(terrain: String, pos: Vector2, times: int) -> Dictionary:
	var o := {"fights": 0, "max_n": 0, "over": 0, "elite": 0, "elite_over": 0, "elite_pack": 0, "over_fights": 0}
	for i in times:
		var w: Array = TS.roll_encounter(terrain, "", pos)
		if w.is_empty():
			continue
		o["fights"] += 1
		o["max_n"] = maxi(o["max_n"], w[0].size())
		var over := 0
		for id in w[0]:
			var e: Dictionary = db.get_row(String(id))
			var up: bool = int(e["tier"]) > gs.rank
			over += 1 if up else 0
			if String(e.get("enemy_tier", "NORMAL")) == "ELITE":
				o["elite"] += 1
				o["elite_over"] += 1 if up else 0
				o["elite_pack"] += 1 if w[0].size() > 1 else 0
		o["over"] = maxi(o["over"], over)
		o["over_fights"] += 1 if over > 0 else 0
	return o


func _encounters() -> void:
	for h in [["cls_eosa", "sc_main_eosa"], ["cls_merchant", "sc_jeju_mandeok"], ["cls_dosa", "sc_main_dosa"], ["cls_eosa", ""]]:
		_new(h[0], h[1])
		gs.minutes = 12 * 60
		var home: Vector2 = db.node_pos(gs.current_node)
		var z := _sample("mountain", home, 150)
		check(z["fights"] > 0 and z["max_n"] <= 2 and z["over"] == 0 and z["elite"] == 0, "%s 시작 고장 둘레: 신분 이하 적 두 마리까지, 정예 없음 %s" % [gs.hero_name, str(z)])
	# 시작 고장에서 먼 곳
	_new()
	gs.current_region = "MAP_09"
	for t in [12 * 60, 23 * 60]:
		gs.minutes = t
		var far := _sample("mountain", Vector2(100, 100), 300)
		check(far["over"] == 1 and far["over_fights"] < far["fights"] * 0.4 and far["over_fights"] > 0 and far["elite_over"] == 0 and far["elite_pack"] == 0, "신분1 먼 산길(%d시): 윗등급은 한 마리까지, 정예는 혼자 %s" % [t / 60, str(far)])
		var way := _sample("road", Vector2(100, 100), 300)
		check(way["over_fights"] < far["over_fights"] and way["elite_over"] == 0, "관도는 산길보다 윗등급이 드물다 (%d < %d)" % [way["over_fights"], far["over_fights"]])
	# 제주 낮 오솔길은 나오는 적이 윗등급 하나뿐이다
	_new("cls_merchant", "sc_jeju_mandeok")
	gs.minutes = 12 * 60
	check(TS.encounter_pool("trail", "").all(func(e): return int(e["tier"]) > 1), "제주 낮 오솔길 후보는 윗등급뿐")
	check(_sample("trail", db.node_pos(gs.current_node), 30)["fights"] == 0, "그런 길도 시작 고장 둘레에서는 싸움이 없다")
	check(_sample("trail", Vector2(100, 3000), 60)["max_n"] == 1, "둘레 밖에서는 한 마리만 나온다")
	_terrain_ranks()
	var SS = load("res://scripts/systems/SideSystems.gd")
	for rk in [3, 4]:  # 신분 3·4: 산길에서 실제로 만날 수 있는 적만 수배에 붙는다
		_new()
		gs.rank = rk
		var seen_over := 0
		var bad := 0
		for i in 30:
			var e2: Dictionary = db.get_row(String(SS._job_hunt_bounty()["target_id"]))
			gs.bounties = []
			SS.refresh_bounties()
			for e3 in [e2] + gs.bounties.map(func(b): return db.get_row(String(b["enemy"]))):
				if int(e3["tier"]) > rk:
					seen_over += 1
					bad += 1 if rk == 3 and String(e3.get("enemy_tier", "NORMAL")) == "ELITE" else 0
		check(seen_over > 0 and bad == 0, "신분%d 수배에는 산길에서 만날 수 있는 윗등급도 붙는다 (%d)" % [rk, seen_over])
	for rk in [1, 2]:
		_new()
		gs.rank = rk
		var top := 0
		var hunt_over := 0
		for i in 30:
			gs.bounties = []
			SS.refresh_bounties()
			for b in gs.bounties:
				top = maxi(top, int(db.get_row(String(b["enemy"]))["tier"]))
			top = maxi(top, int(SS._job_hunt_bounty()["target_tier"]))
			for w in SS.hunt_waves():
				var e: Dictionary = db.get_row(String(w[0]))
				hunt_over += 1 if int(e["tier"]) > rk else 0
		check(top == rk, "신분%d 현상수배·토벌 청부는 %d등급까지" % [rk, top])
		check(hunt_over == 0, "신분%d 시작 고장 둘레 사냥에는 윗등급 짐승이 없다" % rk)
	var z2 := _sample("mountain", db.node_pos(gs.current_node), 150)
	check(z2["over"] == 0 and z2["max_n"] <= 2 and z2["elite_pack"] == 0, "신분2도 시작 고장 둘레에서는 신분 이하 두 마리까지 %s" % str(z2))
	_finished += 1


## 신분 3~5: 관도는 덜 위험하고, 고른 산길은 더 위험한 대신 덤이 있다
func _terrain_ranks() -> void:
	var far := Vector2(100, 100)
	for rk in [3, 4]:
		_new()
		gs.rank = rk
		gs.current_region = "MAP_02"  # 산길과 관도 양쪽에 5등급 정예가 사는 권역
		gs.minutes = 12 * 60
		var road := _sample("road", far, 300)
		var hill := _sample("mountain", far, 300)
		check(road["elite_over"] == 0 and road["elite_pack"] == 0 and road["over_fights"] < hill["over_fights"], "신분%d: 관도는 윗등급 정예가 없고 산길보다 순하다 (%d < %d)" % [rk, road["over_fights"], hill["over_fights"]])
		check((hill["elite_over"] > 0) == (rk == 4) and hill["elite_pack"] == 0, "신분%d 산길 윗등급 정예: %d번, 언제나 혼자" % [rk, hill["elite_over"]])
		check(TS.early_enemy_scale(far, "hunt") == 1.0, "신분%d 사냥은 약해지지 않는다" % rk)
	for w in [[4, 1.3], [5, 1.45]]:
		gs.rank = w[0]
		check(is_equal_approx(TS.early_enemy_scale(far, "mountain"), w[1]) and TS.early_enemy_scale(far, "road") <= 1.0, "신분%d 산길 적은 %.2f배, 관도는 세지지 않는다" % w)
		check(float(TS.tier_rule(w[0], "mountain").get("enemy_scale", 1.0)) == 1.0, "%d등급 고갯길·산 오르기는 그대로" % w[0])
	_new()
	gs.rank = 5
	gs.current_region = "MAP_10"  # 관도 적 등급의 상한이 5인 권역(다른 권역 관도는 2~4등급에 묶인다 → growth_path_test)
	check(TS.early_rule(far, "road").is_empty() and _sample("mountain", far, 200)["max_n"] == 3, "신분 5는 평소 편성 그대로")
	for rk in range(1, 6):
		gs.rank = rk
		check(float(TS.early_rule(far, "mountain").get("loot_chance", 0)) > 0.0 and float(TS.early_rule(far, "road").get("loot_chance", 0)) == 0.0, "신분%d: 덤은 산길에만" % rk)
	_new()
	var home: Vector2 = db.node_pos(gs.current_node)
	check(TS.early_enemy_scale(home, "mountain") == 0.8 and float(TS.early_rule(home, "mountain")["loot_chance"]) == 0.0, "시작 고장 둘레의 산은 가장 순하고 덤이 없다")
	# 권역을 넘는 길: 기본은 관도, 고개로 질러가는 길은 따로 고른다(tests/pass_route_test.gd)
	var on_foot := []
	for b in db.docs["regions.json"]["border_links"]:
		if String(b["terrain"]) == "mountain":
			var way: Array = TS.find_path(String(b["a"]), String(b["b"]))
			if way.size() == 1:
				on_foot.append(String(way[0]["terrain"]))
	check(on_foot.size() > 0 and on_foot.all(func(t): return t == "road"), "권역을 넘는 산길 국경도 기본은 관도로 돌아간다 (%d곳)" % on_foot.size())
	check(TS.route_note(0.4) == "관도·평지(적이 드묾)", "산을 안 지나는 길만 적이 드물다고 한다")
	# 덤으로 얻는 재료는 물리친 적 등급(적어도 2등급)까지
	var SS = load("res://scripts/systems/SideSystems.gd")
	var worst := 0
	var got := 0
	for i in 40:
		var id: String = SS.mountain_spoil([{"tier": 1}, {"tier": 3}])
		got += 1 if id != "" else 0
		worst = maxi(worst, int(db.get_row(id).get("tier", 1)))
	check(got == 40 and worst == 3 and int(db.get_row(SS.mountain_spoil([{"tier": 1}])).get("tier", 1)) == 2, "산길 덤은 물리친 적 등급까지")
	# 지도 안내: 산을 지나면 시간이 더 걸리고 그 거리를 알려 준다
	var reg := "MAP_09"
	var a := Vector2.INF
	for y in range(200, 2000, 40):
		for x in range(200, 3600, 40):
			if a == Vector2.INF and range(10).all(func(k): return TS.is_mountain(reg, Vector2(x + k * 20, y))):
				a = Vector2(x, y)
	gs.current_region = reg
	var differ := 0
	for i in 300:
		main.traveler.pos = Vector2((i * 131) % 3840, (i * 89) % 2160)
		main.traveler._sample_mask("road")
		differ += 1 if (main.traveler.terrain_now == "mountain") != TS.is_mountain(reg, main.traveler.pos) else 0
	check(differ == 0, "지도 안내와 실제 행군이 같은 지형을 읽는다 (다른 곳 %d)" % differ)
	main.traveler.terrain_now = "road"
	var hill_look: Dictionary =TS.route_outlook(reg, PackedVector2Array([a, a + Vector2(180, 0)]))
	check(is_equal_approx(float(hill_look["li"]), 9.0) and float(hill_look["mountain_li"]) >= 7.5,"산길 9리를 산길로 센다 %s" % str(hill_look))
	check(int(hill_look["minutes"]) > int(9.0 * 20.0 * 66.0 / load("res://scripts/systems/SurvivalSystem.gd").speed_now("road")) * 1.3, "산길은 관도보다 오래 걸린다고 알려 준다")


func _scale() -> void:
	_new()
	var plain := _enemy_of({"id": "ev_test", "name": "이야기 싸움", "waves": [["en_bandit"]]})
	main._on_encounter([["en_bandit"]], gs.current_node)
	var road = main.battle.engine.enemies[0]
	check(is_equal_approx(road.max_hp, plain[0] * 0.8) and is_equal_approx(road.base_atk, plain[1] * 0.8), "길 위 싸움의 적은 체력·공격 80%% (%.0f→%.0f)" % [plain[0], road.max_hp])
	# 고른 산길(먼 곳)의 싸움: 배율이 다르고, 이기면 그 고장 재료 덤이 붙을 수 있다
	main.traveler.pos = Vector2(100, 100)
	main.traveler.terrain_now = "mountain"
	main._on_encounter([["en_bandit"]], gs.current_node)
	var hill = main.battle.engine.enemies[0]
	check(is_equal_approx(hill.max_hp, plain[0] * 0.85) and float(main.battle.instance["loot_chance"]) == 0.6, "산길 싸움의 적은 85%% · 덤 60%% (%.0f)" % hill.max_hp)
	main.traveler.terrain_now = "road"
	main._on_encounter([["en_bandit"]], gs.current_node)
	check(float(main.battle.instance["loot_chance"]) == 0.0, "관도 싸움에는 덤이 없다")
	var again := _enemy_of({"id": "ev_test2", "name": "이야기 싸움", "waves": [["en_bandit"]]})
	check(again == plain, "바로 뒤의 이야기 싸움은 그대로")
	# 1·2등급 이야기 싸움은 데이터에 적힌 만큼 적이 약하다(막혀서 그만두지 않게)
	var stages: Array = load("res://scripts/systems/EventSystem.gd").definition("ev_her_104")["stages"]
	for i in stages.size():
		if String(stages[i]["action"]) == "battle":
			gs.events_state["ev_her_104"] = {"status": "active", "stage": i, "started": gs.day()}
			load("res://scripts/ui/menus/QuestMenu.gd")._event_after_dialogue(main, "", "ev_her_104")
			var weak: float = main.battle.engine.enemies[0].max_hp
			var full: float = _enemy_of({"id": "ev_test3", "name": "그대로", "waves": stages[i]["waves"]})[0]
			check(float(stages[i]["enemy_scale"]) < 1.0 and is_equal_approx(weak, full * float(stages[i]["enemy_scale"])), "초반 이야기 싸움은 적이 약해져 나온다 (%.0f → %.0f)" % [full, weak])
	gs.events_state.erase("ev_her_104")
	# 4·5등급 이야기는 적이 세지고 명성·엽전도 더 준다. 본편은 그대로
	for st in load("res://scripts/systems/EventSystem.gd").definition("ev_her_136")["stages"]:
		if String(st["action"]) == "battle":
			check(float(st["enemy_scale"]) > 1.0, "4등급 이야기 싸움은 적이 세다")
	var bal = root.get_node("Balance")
	var ec: Dictionary = db.overview["economy"]
	for t in [3, 4, 5]:
		var mult: float = {3: 1.0, 4: 1.5, 5: 2.0}[t]
		for key in ["rep", "money"]:
			var plain_r: float = bal.curve(ec["quest_" + key], t) * float(ec["quest_type_mult"]["event"][key])
			check(absf(bal.quest_reward(t, "event", key) - plain_r * mult) <= 1.0, "%d등급 이야기 보상(%s)은 %.1f배" % [t, key, mult])
		check(absf(bal.quest_reward(t, "main", "money") - bal.curve(ec["quest_money"], t) * float(ec["quest_type_mult"]["main"]["money"])) <= 1.0, "본편 %d등급 보상은 그대로" % t)
	var boss := ""
	for e in db.table("12_enemies.json", "enemies"):
		if int(e.get("boss_tier", 0)) > 0:
			boss = String(e["id"])
			break
	check(_enemy_of({"id": "x", "name": "보스", "waves": [[boss]], "enemy_scale": 0.8}) == _enemy_of({"id": "x", "name": "보스", "waves": [[boss]]}), "보스는 배율을 받지 않는다")
	_finished += 1


func _enemy_of(inst: Dictionary) -> Array:
	main._begin_battle(inst, "")
	var e = main.battle.engine.enemies[0]
	return [e.max_hp, e.base_atk]
