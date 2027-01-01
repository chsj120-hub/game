extends SceneTree
## 코드 리뷰 2차 묶음(2026-12-31) 회귀 시험: 품질 섞기 · 묶음 요리의 귀한 재료 · 첫 행장 · 0/음수 수량 · 하나뿐인 물건 · 함께할 수 없는 동료
## · 해마다 오는 이벤트 · 다른 권역 시세 · 기증 예상 명성 · 물 위의 장면 · 명장 공방 · 화면(탐색 결과 · 고르기 창 · 성장 연출 · 인물 동작)
## 실행(임시 APPDATA 권장): godot --headless --path . -s tests/review_batch2_test.gd

const DISH := "fr_kongnamul"
var main: Control
var gs
var db
var inv
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[REVIEW2] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func frames(n := 3) -> void:
	for i in n:
		await process_frame


func town(fac: String) -> String:
	for n in db.nodes():
		if db.node_has(String(n["id"]), fac) and not bool(n.get("hidden", false)):
			return String(n["id"])
	return ""


func sys(n: String):
	return load("res://scripts/systems/%s.gd" % n)


func quiet() -> void:
	gs.dialogue_queue.clear()
	gs.reveal_queue.clear()
	if main.dlg != null:
		main.dlg.queue_free()
		main.dlg = null


func _run() -> void:
	await frames(5)
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	inv = sys("Inventory")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("cls_merchant", "sc_jeju_mandeok")
	main.opening_seq.hide()
	await frames()
	quiet()
	await frames()
	quiet()
	_life_gear()
	_quality()
	_batch()
	_numbers()
	_one_only()
	_rivals()
	_yearly()
	_trade_far()
	_donate_preview()
	_water()
	_master()
	_mountain()
	await _screens()
	await _busts()
	quit(1 if fail else 0)


# ---------------------------------------------------------------- 물건
func _life_gear() -> void:  # P2-3
	var lack: Array = gs.life_gear.values().filter(func(id): return String(id) != "" and gs.count(String(id)) < 1)
	check(gs.life_gear.size() > 0 and lack.is_empty(), "첫 행장은 배낭에도 들어 있다(벗어도 사라지지 않음) %s" % [lack])


func _quality() -> void:  # P2-2
	gs.inventory.erase(DISH)
	gs.item_quality.erase(DISH)
	gs.add_item(DISH, 1, 0.4)
	gs.add_item(DISH, 3)
	check(is_equal_approx(float(gs.item_quality.get(DISH, 0.0)), 0.1), "평범한 것을 섞으면 품질은 수량 평균 (%.2f)" % float(gs.item_quality.get(DISH, 0.0)))
	gs.current_node = town("jumak")
	gs.home_node = gs.current_node
	gs.outpost_lv = 1
	gs.inside_node = true
	gs.stash.clear()
	gs.stash_meta.clear()
	var OS_ = sys("OutpostSystem")
	gs.inventory.erase(DISH)
	gs.item_quality.erase(DISH)
	gs.add_item(DISH, 2)
	var put: String = OS_.stash_put(DISH, 2)
	gs.add_item(DISH, 2, 0.4)
	var got: String = OS_.stash_take(DISH, 2)
	check(put == "" and got == "" and gs.count(DISH) == 4 and is_equal_approx(float(gs.item_quality.get(DISH, 0.0)), 0.2), "평범한 것을 보관함에서 꺼내도 품질이 섞인다 (%.2f) %s%s" % [float(gs.item_quality.get(DISH, 0.0)), put, got])


func _batch() -> void:  # P2-1
	var CR = sys("CraftingSystem")
	var card: Dictionary = CR._card(db.get_row(DISH), "")
	card["cook_at"] = ["jumak_gamasot"]
	gs.current_node = town("jumak")
	gs.inventory.erase(DISH)
	gs.item_quality.erase(DISH)
	gs.item_mods.erase(DISH)
	for id in ["food_rice", "food_kongnamul", "mat_jang"]:
		gs.inventory[id] = 40
	gs.inventory["herb_sansam"] = 2
	card["extra"] = "herb_sansam"
	check("herb_sansam" in CR.extra_candidates(card), "산삼을 추가 재료로 고를 수 있다")
	check(CR.max_batch(card) == 2, "추가 재료 수까지 넣은 한 번에 만드는 수 (%d)" % CR.max_batch(card))
	var made: int = CR.craft_many(card, 5)
	check(made == 2 and gs.count("herb_sansam") == 0, "다섯을 시켜도 추가 재료가 떨어지면 둘에서 멈춘다 (%d)" % made)
	check(gs.item_mods.get(DISH, {}).has("food_buff"), "먼저 만든 음식의 귀한 재료 효과가 남는다")
	check(gs.count(DISH) >= 2 and is_equal_approx(float(gs.item_quality.get(DISH, 0.0)), 0.35)  # 추가 재료 0.15 + 5등급 0.20
, "만든 음식의 품질이 수량으로 두 번 나뉘지 않는다 (%.2f)" % float(gs.item_quality.get(DISH, 0.0)))


func _numbers() -> void:  # P2-13
	gs.money = 100
	check(gs.spend_money(0) and not gs.spend_money(-50) and gs.money == 100, "0냥은 치르고 음수는 거절한다")
	gs.inventory["food_rice"] = 5
	check(not inv.remove_item("food_rice", -3) and inv.remove_item("food_rice", 0) and gs.count("food_rice") == 5, "음수로 덜어 물건을 불릴 수 없다")
	gs.current_node = town("market")
	check(not sys("TradeSystem").sell("food_rice", 0) and not sys("TradeSystem").sell("food_rice", -2) and gs.money == 100, "0개·음수 판매는 거절한다")


func _one_only() -> void:  # P2-4
	var TS = sys("TradeSystem")
	var bid := ""
	for b in db.table("15_recipe_books.json", "books"):
		if gs.count(String(b["id"])) == 0 and TS.stock_left(String(b["id"])) > 1:
			bid = String(b["id"])
			break
	gs.money = 100000
	var ok: bool = TS.buy({"id": bid, "name": "책", "price": 500, "lock": ""}, 4)
	check(bid != "" and ok and gs.money == 99500, "같은 제작서를 네 권 담아도 한 권 값만 낸다 (%d)" % gs.money)


# ---------------------------------------------------------------- 이야기
func _rivals() -> void:  # P2-5
	var RQ = sys("RouteQueue")
	var CS = sys("CompanionSystem")
	var bad := []
	for p in [["cp_c05", "cp_c40"], ["cp_c40", "cp_c05"]]:
		gs.companions.erase(p[0])
		gs.companions.erase(p[1])
		gs.active_quests.clear()
		gs.active_quests["q_" + p[1]] = {"type": "companion", "route": [], "index": 0}
		# 영입 의뢰는 available_quests 가 그때그때 만든다: 같은 모양으로 넣는다
		if not ("찾아 나선" in String(RQ.lock_reason({"id": "q_" + p[0], "type": "companion", "reward": {"companion": p[0]}}))):
			bad.append(p[0])
	gs.active_quests.clear()
	check(bad.is_empty(), "함께할 수 없는 두 사람의 의뢰를 같이 받을 수 없다 %s" % [bad])
	CS.add_companion("cp_c40", false)
	CS.add_companion("cp_c05", false)
	check(gs.companions.has("cp_c40") and not gs.companions.has("cp_c05"), "의뢰를 거치지 않아도 함께할 수 없는 사람은 합류하지 않는다")


func _yearly() -> void:  # P2-6
	var ES = sys("EventSystem")
	var e: Dictionary = ES.definition("ev_yagwanggwi")
	var today: int = gs.day()
	check(not ES._yearly_again(e, {"status": "resolved_by_court", "done_day": today}), "놓친 해마다 이벤트가 같은 철에 되살아나지 않는다")
	check(ES._yearly_again(e, {"status": "resolved_by_court", "done_day": today - 200}) and ES._yearly_again(e, {"status": "done", "done_day": today - 200}), "놓쳤든 마쳤든 이듬해에는 다시 온다")
	# 실제 흐름으로: 기한 넘김 → 같은 철에는 잠잠 → 이듬해 같은 철에 처음부터
	var CE = load("res://scripts/systems/ConditionEval.gd") if ResourceLoader.exists("res://scripts/systems/ConditionEval.gd") else null
	var keep: Array = [gs.minutes, gs.current_region]
	gs.current_region = "MAP_02"
	gs.events_state.erase("ev_yagwanggwi")
	ES.start("ev_yagwanggwi")
	gs.events_state["ev_yagwanggwi"]["stage"] = 1
	ES.daily(today + 15)
	var st: Dictionary = gs.events_state["ev_yagwanggwi"]
	check(String(st["status"]) == "resolved_by_court" and int(st.get("done_day", -1)) == today + 15, "기한을 넘기면 끝난 날을 적는다")
	gs.minutes += 15 * 1440
	var hits := []
	for i in 400:
		gs.minutes += 1440
		gs.minutes = int(gs.minutes / 1440) * 1440 + 23 * 60
		if CE.check(e["trigger"]) == "":
			ES.check_triggers()
			if String(gs.events_state["ev_yagwanggwi"]["status"]) != "resolved_by_court":
				hits.append(gs.day() - today)
				break
	ES.accept("ev_yagwanggwi")
	st = gs.events_state["ev_yagwanggwi"]
	check(hits.size() == 1 and hits[0] > 180 and String(st["status"]) == "active" and int(st["stage"]) == 0 and not st.has("low"), "이듬해 같은 철에 처음부터 다시 시작된다 %s" % [hits])
	gs.events_state.erase("ev_yagwanggwi")
	gs.minutes = keep[0]
	gs.current_region = keep[1]


func _trade_far() -> void:  # P2-4
	var TS = sys("TradeSystem")
	var sp := ""
	for r in db.table("03_specialties.json", "specialties"):
		if String(r.get("region", "")) != "MAP_14" and not bool(r.get("perishable", false)):
			sp = String(r["id"])
			break
	var keep: int = gs.minutes
	for i in 400:
		if gs.season() == 3:
			break
		gs.minutes += 1440
	gs.current_region = "MAP_02"
	check(gs.season() == 3 and TS.seasonal_mult(sp, "MAP_14") > 1.0 and TS.seasonal_mult(sp, "MAP_02") == 1.0, "사행 철 의주 시세는 멀리서 봐도 의주 값이다")
	gs.market_cycle[TS._sold_key(sp)] = 15
	var far: int = TS.sell_price_at(sp, "MAP_14")
	gs.market_cycle.erase(TS._sold_key(sp))
	check(far == TS.sell_price_at(sp, "MAP_14"), "여기서 많이 판 것이 다른 고을 시세를 깎지 않는다")
	gs.minutes = keep


func _donate_preview() -> void:  # P2-14
	var HS = sys("HeritageSystem")
	gs.class_id = "cls_eosa"
	gs.current_node = town("gwana")
	gs.rank = 5
	for h in db.table("01_heritage.json", "heritage"):
		if int(h.get("tier", 1)) == 3 and String(h.get("reward", "")) != "":
			var base: int = root.get_node("/root/Balance").heritage_reward_expect(h, "donate", "gwana", 5, gs.party_knowledge())
			var pv: Dictionary = HS.preview(String(h["id"]))
			var want := int(base * 1.15 * float(gs.buff_totals().get("gwana_rep_mult", 1.0)))
			if db.node_has_archetype(gs.current_node, "palace"):
				want = int(round(want * 1.5))
			check(int(pv["reputation"]) == want and want > base, "마패를 지니면 기증 예상 명성에도 더해져 보인다 (%d → %d)" % [base, pv["reputation"]])
			break
	gs.class_id = "cls_merchant"


func _water() -> void:  # P2-12
	var RE = sys("RoadEventSystem")
	var kinds := {}
	for sc in RE.doc().get("choice_scenes", []):
		var k := String(sc.get("kind", ""))
		if k in ["sea", "river"] or k.begins_with("sea") or k.begins_with("wreck"):
			kinds[k] = true
	var keep: int = gs.minutes
	gs.rank = 3  # 바다 싸움은 2등급부터
	var night := 0
	var day_n := 0
	var ports: Array = db.nodes().filter(func(n): return db.node_has(String(n["id"]), "port") or db.node_has(String(n["id"]), "naru"))
	var near := String(ports[0]["id"]) if not ports.is_empty() else String(gs.current_node)
	var seen := {}
	for k in kinds:
		for h in [2, 12]:
			gs.minutes = int(keep / 1440) * 1440 + h * 60
			for i in 60:
				gs.banter_seen.clear()
				var d: Dictionary = RE.pick_water_scene(String(k), near, ["MAP_07"])
				if d.is_empty():
					continue
				seen[k] = int(seen.get(k, 0)) + 1
				var is_night := false
				for sc in RE.doc()["choice_scenes"]:
					if gs.banter_seen.has("scene:" + String(sc["id"])) and bool(sc.get("night", false)):
						is_night = true
				if is_night:
					if h == 2:
						night += 1
					else:
						day_n += 1
	gs.minutes = keep
	check(night > 0 and day_n == 0, "밤바다 장면은 밤에만 나온다 (밤 %d · 낮 %d)" % [night, day_n])
	check(seen.size() == kinds.size() and kinds.size() > 0, "물 위의 장면은 종류마다 여전히 나온다 %s" % [seen])


func _master() -> void:  # P2-1
	var CR = sys("CraftingSystem")
	var spot := ""
	for n in db.nodes():
		if db.node_has_archetype(String(n["id"]), "master_gongbang"):
			spot = String(n["id"])
			break
	gs.current_node = spot
	gs.rank = 9
	var bad := []
	var tried := 0
	for r in db.table("02_equipment.json", "items") + db.table("05_materials.json", "materials"):
		var c: Dictionary = CR._card(r, "")
		if c["materials"].is_empty() or not CR.made_at(c, "landmark"):
			continue
		tried += 1
		if "있는 곳에서만" in String(CR.check(c)):
			bad.append(c["id"])
	check(spot != "" and tried > 0 and bad.is_empty(), "명장 공방에서 보여 주는 것은 거기서 만들 수 있다 (%d종) %s" % [tried, bad.slice(0, 3)])


func _mountain() -> void:  # P2-13
	var MS = sys("MountainSystem")
	MS._run = {"mid": "시험"}
	gs.new_game("cls_merchant")
	check(MS._run.is_empty(), "새 여정은 앞 여정의 산행을 이어받지 않는다")


# ---------------------------------------------------------------- 화면
func _screens() -> void:
	quiet()
	main.title_active = false
	# P2-7 탐색 결과
	var FR = load("res://scripts/ui/menus/FieldReport.gd")
	var rep := {"lines": ["나무 그늘에서 버섯을 찾았다."], "minutes": 30, "fatigue": 2.0}
	FR.show(main.overlay, rep)
	FR.show(main.overlay, rep)
	var n: int = main.overlay.get_children().filter(func(c): return String(c.name).begins_with("FieldReportPopup")).size()
	check(n == 1 and main.overlay.has_node("FieldReportPopup"), "탐색 결과는 창과 같은 층에 하나만 뜬다 (%d)" % n)
	main.overlay.get_node("FieldReportPopup").queue_free()
	# P2-8 고르기 창
	var em = main.expedition_modal
	em.open()
	em.pick_layer.show()
	await frames()
	var shade: Control = em.get_child(em.pick_layer.get_index() - 1)
	check(shade is ColorRect and shade.is_visible_in_tree() and shade.mouse_filter == Control.MOUSE_FILTER_STOP, "고르는 창 뒤의 단추는 덮개가 막는다")
	em.pick_layer.hide()
	check(not shade.visible, "고르기를 닫으면 덮개도 걷힌다")
	em.close()
	# P2-8 도감 단추
	var MM = load("res://scripts/ui/menus/MainMenuModal.gd")
	main.codex_quest_modal.mode = "quest"
	main.codex_quest_modal.show()
	check(not MM.showing(main, "codex"), "같은 창이 다른 일로 열려 있으면 도감 단추가 닫기로 바뀌지 않는다")
	main.codex_quest_modal.hide()
	# P2-8 성장 연출
	var QM = load("res://scripts/ui/menus/QuestMenu.gd")
	QM.play_growth(main, 1, 2)
	await frames()
	check(main._is_modal_blocked(), "성장 연출이 뜬 동안 다른 이야기가 뒤에서 시작되지 않는다")
	gs.request_dialogue({"title": "시험", "lines": [{"who": "hero", "text": "연출 뒤에 이어지는 말"}]})
	await frames(5)
	var held: bool = main.dlg == null
	var ok_b: Array = QM._growth.find_children("*", "Button", true, false)
	ok_b[0].pressed.emit()
	check(ok_b[0].disabled, "[계속]은 한 번만 눌린다")
	await create_timer(0.7).timeout
	check(held and main.dlg != null and not QM.growth_open(), "성장 연출을 닫으면 미뤄 둔 대화가 저절로 열린다")
	quiet()
	await frames()
	# P2-9 다음 싸움 연출 중
	var bv = main.battle
	var before = bv.auto_mode
	bv._cutin_busy = true
	bv._cmd("auto")
	check(bv.auto_mode == before, "강적 등장 연출 중에는 명령을 받지 않는다")
	bv._cutin_busy = false
	# P2-15 전국 지도
	var mm = main.map_modal
	mm.open()
	mm.overworld = true
	await frames()
	mm._dirty = false
	var ev := InputEventMouseMotion.new()
	ev.position = mm._ow_screen(db.regions()[0]["id"])
	mm._gui_input(ev)
	check(mm._dirty, "전국 지도에서 고을에 마우스를 올리면 다시 그린다")
	mm._dirty = false
	mm._gui_input(ev)
	check(not mm._dirty, "같은 자리에서 움직이면 다시 그리지 않는다")
	mm.overworld = false
	mm.close()


func _busts() -> void:  # P2-10
	quiet()
	await frames()
	gs.request_dialogue({"title": "시험", "cast": ["hero", "npc:guide:복순"], "lines": [
		{"who": "hero", "text": "하나", "reaction": {"anim": "strike_pose"}},
		{"who": "npc:guide:복순", "text": "둘", "reaction": {"anim": "sigh"}},
		{"who": "hero", "text": "셋", "reaction": {"anim": "shake_head"}},
		{"who": "npc:guide:복순", "text": "넷"}]})
	await frames(4)
	var d = main.dlg
	check(d != null and d.busts.size() == 2, "대화 두 사람 준비")
	if d == null:
		return
	for i in 3:
		await create_timer(0.08).timeout
		d.li += 1
		d._show_line()
	await create_timer(0.6).timeout
	var off := []
	for w in d.busts:
		var b = d.busts[w]
		if absf(b.position.x - b.home_x) > 0.5:
			off.append(w)
	check(off.is_empty(), "동작 도중에 넘겨도 인물이 제자리로 돌아온다 %s" % [off])
	check(d.busts["hero"].modulate.r < 0.9, "말하지 않는 사람은 조금 가라앉아 남는다")
	quiet()
