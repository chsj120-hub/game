extends SceneTree
## 2026-12-24 밸런스 손질 검증
##  1) 앞 의뢰를 다른 길로 건너뛴 연쇄가 막히지 않는가 · 앞 의뢰가 남은 소문은 들려주지 않는가
##  2) 만들 수 있는 장비를 되팔아 남길 수 없는가(가장 유리한 할인으로도) · 품삯·강화비·고급 재료 값
##  3) 이야기 제안에 등급·싸움·권장 신분이 나오는가
##  4) 숨은 곳: 소문은 방향 글만, 지도 '?' 는 가까이 걸어갔을 때만, [지도에서 보기]가 자리를 드러내지 않는가

var main: Control
var gs
var db
var fail := false
var _done := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[BALANCE_FIX] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _new() -> void:
	load("res://scripts/systems/NewGameSetup.gd").new_game("cls_eosa", "sc_main_eosa")


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	root.get_node("/root/Settings").data["tutorial"] = false
	_chain()
	_rumor_slots()
	_economy()
	_brief()
	_hidden()
	check(_done, "모든 항목이 끝까지 돌았다")  # 중간에 스크립트 오류로 끊기면 여기서 잡힌다
	print("[BALANCE_FIX] ", "실패 있음" if fail else "모두 통과")
	quit(1 if fail else 0)


func _chain() -> void:
	_new()
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	gs.rank = 5
	for k in gs.KNOWLEDGE_KEYS:
		gs.knowledge[k] = 9
	gs.heritage_state["her_070"] = "donate"
	gs.heritage_state["her_n145"] = "donate"  # q_lore_n145 를 하지 않고 다른 길로 답사 → 그 의뢰는 사라진다
	var q: Dictionary = db.get_row("q_lore_n151")
	gs.current_region = String(q["avail"]["region"])
	gs.unlocked_quests["q_lore_n151"] = true
	check(RQ.lock_reason(q) == "", "앞 유산을 다른 길로 답사해도 q_lore_n151 이 열린다")
	gs.heritage_state.erase("her_n145")
	check(RQ.lock_reason(q) != "", "앞 유산을 아직 안 봤으면 그대로 잠긴다")
	# 하회탈(her_n131) 쪽: 앞은 봉정사 극락전(q_lore_n126), 도산서원 명소로도 열린다
	var h: Dictionary = db.get_row("q_lore_n131")
	gs.unlocked_quests["q_lore_n131"] = true
	check(RQ.lock_reason(h) != "", "봉정사 극락전을 안 봤으면 하회탈 의뢰는 잠긴다")
	gs.heritage_state["her_n126"] = "donate"
	check(not ("q_lore_n126" in gs.completed_quests) and RQ.lock_reason(h) == "", "봉정사 극락전을 다른 길로 답사해도 하회탈 의뢰가 열린다")


func _rumor_slots() -> void:
	_new()
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	var CE = load("res://scripts/systems/ConditionEval.gd")
	gs.rank = 5
	for k in gs.KNOWLEDGE_KEYS:
		gs.knowledge[k] = 9
	var bad := []
	var n := 0
	for r in db.regions():
		for i in 25:
			gs.unlocked_quests = {}
			gs.current_region = String(r["id"])
			var qid: String = RQ.try_rumor_quest("inn")
			if qid == "":
				continue
			n += 1
			var pre := String(db.get_row(qid).get("avail", {}).get("prereq_quest", ""))
			if not CE.prereq_met(pre) and not (qid in bad):
				bad.append(qid)
	check(n > 50 and bad.is_empty(), "들은 소문 %d건 가운데 앞 의뢰에 막힌 것 없음 %s" % [n, str(bad)])


func _economy() -> void:
	_new()
	var TS = load("res://scripts/systems/TradeSystem.gd")
	var CS = load("res://scripts/systems/CraftingSystem.gd")
	var cities := []
	var gongbang := ""
	for nd in db.nodes():
		if String(nd.get("type", "")) == "city":
			cities.append(nd)
		if gongbang == "" and db.node_has_archetype(String(nd["id"]), "master_gongbang"):
			gongbang = String(nd["id"])
	gs.rank = 5
	var gear := []
	for e in db.table("02_equipment.json", "items"):
		if String(e.get("acquire", {}).get("type", "")) == "forge":
			gear.append([String(e["id"]), e["acquire"]["materials"], "forge"])
	for m in db.table("16_mojak_gear.json", "mojak"):
		gear.append([String(m["id"]), m["materials"], "mojak"])
	for cls in ["cls_eosa", "cls_merchant"]:
		load("res://scripts/systems/NewGameSetup.gd").new_game(cls, "sc_main_eosa" if cls == "cls_eosa" else "sc_jeju_mandeok")
		gs.rank = 5
		for k in ["sang", "gong"]:
			gs.knowledge[k] = 10  # 사고팔기·재료 할인을 끝까지 올린 경우
		var spots := []
		for c in cities:
			gs.current_node = String(c["id"])
			gs.current_region = String(c["region"])
			spots.append([gs.current_node, gs.current_region])
		gs.current_node = gongbang
		var mult: float = CS.material_mult()
		var win := []
		for g in gear:
			var fee: int = CS.labor_fee({"kind": g[2], "output": g[0]})
			var sell := 0
			for s in spots:
				gs.current_node = s[0]
				gs.current_region = s[1]
				sell = maxi(sell, TS.sell_price(g[0]))
			var cost := fee
			for m in g[1]:
				var best := 1 << 30
				for x in gs.material_candidates(m)["items"]:
					for s in [spots[0], spots[spots.size() / 2]]:
						gs.current_node = s[0]
						gs.current_region = s[1]
						best = mini(best, TS.buy_price(String(x)))
				cost += best * maxi(1, int(ceil(float(m["qty"]) * mult)))
			if sell > cost:
				win.append("%s 원가 %d 되팔기 %d" % [db.display_name(g[0]), cost, sell])
		check(win.is_empty(), "%s: 장비 %d종, 명장 공방에서 만들어 가장 비싼 곳에 팔아도 남지 않는다 %s" % [cls, gear.size(), str(win.slice(0, 6))])
	# 품삯: 모자라면 재료를 쓰기 전에 막고, 되면 정확히 그만큼 줄어든다
	_new()
	gs.rank = 5
	var card := {}
	for nd in db.nodes():
		if db.node_has(String(nd["id"]), "forge"):
			gs.current_node = String(nd["id"])
			break
	for e in db.table("02_equipment.json", "items"):
		if String(e.get("acquire", {}).get("type", "")) == "forge" and int(e["tier"]) == 3 and String(e["acquire"].get("facility", "forge")) == "forge":
			card = {"id": e["id"], "name": e["name"], "output": e["id"], "book": "", "min_rank": 1, "facility": "forge", "kind": "forge", "materials": e["acquire"]["materials"]}
			break
	for m in card["materials"]:
		gs.add_item(String(gs.material_candidates(m)["items"][0]), int(m["qty"]))
	var fee2: int = CS.labor_fee(card)
	var bag := str(gs.inventory)
	gs.money = fee2 - 1
	var err: String = CS.craft(card)
	check(fee2 > 0 and err.begins_with("품삯") and str(gs.inventory) == bag, "품삯 %d냥이 모자라면 재료를 쓰지 않고 막는다 (%s)" % [fee2, err])
	gs.money = fee2 + 7
	err = CS.craft(card)
	check(err == "" and gs.money == 7, "품삯을 내면 만들어지고 딱 그만큼 줄어든다")
	var made := ""
	for i in gs.inventory.keys():
		if String(i).begins_with(String(card["output"]) + "#"):
			made = String(i)
	check(made != "" and TS.resale_cap(made) > 0 and TS.resale_cap(made) == TS.resale_cap(String(card["output"])) and TS.sell_price(made) <= TS.resale_cap(made), "번호가 붙은 제작 장비(%s)도 되팔기 상한이 걸린다 (%d냥)" % [made, TS.sell_price(made)])
	var mj := String(db.table("16_mojak_gear.json", "mojak")[0]["id"])
	check(TS.resale_cap(mj) > 0 and TS.sell_price(mj) <= TS.resale_cap(mj) and TS.sell_price(mj + "#7") == TS.sell_price(mj), "모작도 되팔기 상한이 걸린다 (%d냥)" % TS.sell_price(mj))
	var free: Dictionary = card.duplicate()
	free["from_combo"] = true
	check(CS.labor_fee(free) == 0 and CS.labor_fee({"kind": "food", "output": "fr_galbijjim"}) == 0, "새 조합·음식은 품삯이 없다")
	# 고급 재료는 사는 값만 오른다
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.current_region = "MAP_02"
	var t3 := ""
	for h in db.table("10_herbs.json", "herbs"):
		if int(h.get("tier", 1)) == 3 and h.has("price"):
			t3 = String(h["id"])
			break
	var ratio := float(TS.buy_price(t3)) / float(TS.sell_price(t3))
	check(ratio > 2.2, "3등급 약재는 사는 값에만 웃돈 (사기/팔기 %.2f배)" % ratio)


func _brief() -> void:
	_new()
	var ES = load("res://scripts/systems/EventSystem.gd")
	var b: String = ES.brief("ev_her_n410")
	check("등급" in b and "싸움 있음" in b and "권장 신분" in b, "싸움 있는 이야기 안내: " + b)
	gs.rank = 1
	check(ES.brief_warning("ev_her_n410") != "", "신분이 낮으면 경고가 붙는다")
	var scene: Dictionary = ES.offer_scene("ev_her_n410")
	check(str(scene["lines"]).contains("싸움 있음"), "제안 장면에 안내 줄이 있다")
	var calm := ""
	for e in db.events():
		if not ES.has_battle(String(e["id"])):
			calm = String(e["id"])
			break
	check(ES.brief(calm).ends_with("싸움 없음") and ES.brief_warning(calm) == "", "싸움 없는 이야기는 경고 없음")


func _hidden() -> void:
	_new()
	var HS = load("res://scripts/systems/HiddenSystem.gd")
	var ES = load("res://scripts/systems/EventSystem.gd")
	gs.discovered = {}
	gs.sighted = {}
	gs.spotted = {}
	gs.rumors = {}
	gs.events_state = {}
	gs.active_quests = {}
	var nid := ""
	for n in db.nodes():
		if n.get("hidden", false) and int(n.get("discover", {}).get("sa", 0)) == 2 and HS.reqs(String(n["id"]))["quest"] == "":
			nid = String(n["id"])
			break
	HS.add_rumor(nid, "시험:")
	check(gs.spotted.is_empty() and HS.is_off_map(nid) and "부근" in HS.clue_text(nid) and HS.clue_text(nid).ends_with("쪽 어딘가"), "소문 하나: 지도에는 없고 방향만 — " + HS.clue_text(nid))
	HS.add_rumor(nid, "시험:")
	check("에서" in HS.clue_text(nid) and "리" in HS.clue_text(nid), "소문 둘: 방향과 거리 — " + HS.clue_text(nid))
	check(str(gs.hint_log()).contains(HS.clue_text(nid)), "들은 단서가 [단서]에 남는다")
	# [지도에서 보기]: 자리를 드러내지 않는다
	main.map_modal.focus_node(nid)
	var mm = main.map_modal
	check(mm.dest == "" and mm.free_pts.is_empty() and mm.clue_at == HS.clue_anchor(nid), "지도는 기준 고을만 짚는다")
	check(not mm._visible_nodes().any(func(n): return String(n["id"]) == nid), "지도에 숨은 곳 핀이 없다")
	var shown: Vector2 = mm._to_screen(db.node_pos(mm.clue_at))
	check(shown.distance_to(mm.size / 2.0) <= mm._to_screen(db.node_pos(nid)).distance_to(mm.size / 2.0), "화면 가운데는 숨은 곳이 아니라 기준 고을")
	mm.close()
	# 가까이 가면 그때 '?' · 사 지식이 모자라면 발견은 안 됨
	gs.knowledge["sa"] = 0
	check(not HS.try_discover(nid, "search") and HS.is_spotted(nid) and not HS.is_off_map(nid), "가까이 걸어가면 지도에 '?' 가 생긴다")
	mm.open()
	mm.region_view = db.region_of_node(nid)
	check(mm._visible_nodes().any(func(n): return String(n["id"]) == nid), "'?' 핀이 지도에 보인다")
	mm.close()
	# 이야기가 가리키는 숨은 곳은 조건 없이 찾는다
	var eid := ""
	var hid := ""
	for e in db.events():
		var s0: String = String(e["stages"][0].get("node", ""))
		if db.get_row(s0).get("hidden", false) and int(db.get_row(s0).get("discover", {}).get("sa", 0)) > 0:
			eid = String(e["id"])
			hid = s0
			break
	check(eid != "" and not HS.missing(hid).is_empty(), "시작 전에는 조건이 모자란 숨은 곳 (%s)" % hid)
	# 제안만 받은 상태에서도 그곳에 들어가야 맡을 수 있다(사양한 뒤에도). 채집·야영으로만 찾는 곳까지 모두 확인
	var stuck := []
	var cnt := 0
	for e in db.events():
		var e0 := String(e["id"])
		var n0 := String(e["stages"][0].get("node", ""))
		if not db.get_row(n0).get("hidden", false):
			continue
		cnt += 1
		gs.events_state = {}
		gs.discovered.erase(n0)
		gs.spotted.erase(n0)
		gs.sighted.erase(n0)
		gs.rumors.erase(n0)
		ES.offer(e0)
		ES.decline(e0)
		if not HS.missing(n0).is_empty() or HS.is_spotted(n0) or not HS.try_discover(n0, "search"):
			stuck.append(e0)
		gs.discovered.erase(n0)
	check(cnt > 0 and stuck.is_empty(), "첫 장소가 숨은 곳인 이야기 %d편 모두, 제안만 받아도 걸어가서 들을 수 있다 %s" % [cnt, str(stuck.slice(0, 5))])
	gs.events_state = {}
	gs.sighted.erase(hid)
	gs.rumors.erase(hid)
	ES.start(eid)
	check(HS.is_off_map(hid) and "리" in HS.clue_text(hid) and hid != "" and HS.clue_text(hid) in ES.stage_text(eid), "이야기 안내에 길이 적힌다 — " + HS.clue_text(hid))
	check(HS.missing(hid).is_empty() and HS.try_discover(hid, "search") and gs.discovered.has(hid), "이야기가 가리키는 곳은 걸어가면 발견된다")
	# 저장에 남는가
	gs.spotted[nid] = true
	var st: Dictionary = gs.serialize_state()
	check(st.get("spotted", {}).has(nid) or str(st.get("state", {})).contains("\"spotted\""), "'?' 로 본 곳이 저장된다")
	_done = true
