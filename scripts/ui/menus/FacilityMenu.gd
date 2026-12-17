class_name FacilityMenu
extends RefCounted
## 고을 시설·사람들 메뉴 (Main 에서 분리).


static func _open_facilities(host) -> void:
	host.fac_state = host.FacState.FACILITY_LIST
	var gs = GameState
	gs.counters["open_facilities"] = int(gs.counters.get("open_facilities", 0)) + 1
	host._refresh_tutorial()
	if gs.in_field():  # 들판: 거점 시설 대신 가까운 거점 안내
		var near = host.traveler.nearest_node(gs.field_pos)
		var li = gs.field_pos.distance_to(DataDB.node_pos(near)) / host.traveler.px_per_li()
		host.open_menu("들판", [{"text": "지금은 거점 밖 들판입니다. [탐색]·[채집]·[야영]·[사냥]은 여기서도 할 수 있습니다."},
			{"text": "가까운 거점 %s 로 가기 (%.0f리)" % [DataDB.display_name(near), li], "cb": host._go_nearest_from_field}])
		return
	if gs.inside_node and not host.in_battle:
		host._close_menu()
		host.city.open_city()
		return
	host._open_node_list()


## 사람들과 이야기: 오늘 이 거점에 있는 엑스트라(초상 아이콘) → 고르면 대화(인사 + 귀띔)
static func _open_townsfolk(host) -> void:
	var e = [{"text": "오늘 %s에서 만난 사람들 — 말을 걸면 소문·시세·길을 귀띔해 줍니다(한 번에 20분, 귀띔은 하루 한 번)." % DataDB.display_name(GameState.current_node)}]
	for r in TownsfolkSystem.people_here():
		var role: Dictionary = r
		var done = int(GameState.flags.get("talk:%s:%s" % [GameState.current_node, role["id"]], -1)) == GameState.day()
		e.append({"text": String(role["name"]), "hint": "오늘 이야기 들음" if done else "", "icon": Assets.portrait("npc_" + String(role["id"])),
			"cb": func(): TownsfolkSystem.talk(role)})
	host.open_menu("사람들과 이야기", e)


## 거점 정보·유산·이벤트·화첩 목록(성 밖이면 [거점 진입하기] 포함). 거점 화면의 [유산·이야기] 버튼도 여기로
static func _open_node_list(host) -> void:
	host.fac_state = host.FacState.FACILITY_LIST
	var gs = GameState
	var n = DataDB.get_row(gs.current_node)
	var entries = [{"text": "%s [%s] — %s" % [n["name"], n.get("type_label", ""), n.get("note", "")]}]
	if n.has("anachronism"):
		entries.append({"text": "※ 고증 메모: " + String(n["anachronism"])})
	if not gs.inside_node:
		entries.append({"text": "거점 진입하기", "cb": host._enter_node})
	else:
		if not host.city.visible:
			for f in FacilitySystem.facilities_here():
				entries.append({"text": FacilitySystem.name_of(String(f)), "cb": host._open_facility.bind(String(f)), "keep": true})
	for her in DataDB.heritages_at(gs.current_node):
		var st = String(gs.heritage_state.get(her["id"], ""))
		var desig = (" · " + String(her["designation"])) if her.has("designation") else ""
		entries.append({"text": "【유산】 %s (%d등급 · %s%s)" % [her["name"], int(her["tier"]), HeritageSystem.reward_type_label(HeritageSystem.reward_type(her)), desig],
			"hint": ("전설 퀘스트 필요" if st == "" and HeritageSystem.lore_lock(String(her["id"])) != "" else {"": "답사 가능", "pending": "유물 소장 중"}.get(st, "완료")),
			"cb": host._heritage_node.bind(String(her["id"])), "keep": true})
	for a in EventSystem.actionable_here():
		entries.append({"text": "【이벤트】 %s" % EventSystem.definition(a["eid"]).get("name", ""), "hint": a["block"] if a["block"] != "" else String(a["stage"].get("text", "")).left(40),
			"disabled": a["block"] != "", "cb": host._event_stage.bind(String(a["eid"]))})
	for pm in RouteQueue.pending_minigames():
		var qid = String(pm["qid"])
		var mg = String(pm["mg"])
		entries.append({"text": "【현장 겨루기】 %s" % String(pm["label"]),
			"hint": "%s (+%d냥)" % [DataDB.minigame(mg).get("name", mg), int(pm["bonus_money"])],
			"cb": func(): host._play_field_mg(mg, func(ok): RouteQueue.claim_step_minigame(qid, ok))})
	for hw in SideSystems.hwacheop_available():
		entries.append({"text": "【화첩】 「%s」 스냅샷 (%s)" % [hw["scene"]["title"], hw["scene"]["painter"]], "cb": func(): SideSystems.take_snapshot(hw)})
	if not host.city.visible and TownsfolkSystem.people_here().size() > 0:
		entries.append({"text": "사람들과 이야기", "cb": host._open_townsfolk, "keep": true})
	host.open_menu("거점 — %s" % n["name"], entries)


static func _open_facility(host, fac: String) -> void:
	host.fac_state = host.FacState.FACILITY
	host.fac_current = fac
	host.city.select(fac)  # 배경·사람을 시설 것으로
	var entries = []
	for a in FacilitySystem.actions(fac):
		entries.append({"text": a["text"], "hint": a.get("hint", ""), "disabled": a.get("disabled", false), "cb": host._facility_action.bind(fac, String(a["id"]))})
	host.open_menu("%s · %s" % [DataDB.display_name(GameState.current_node), FacilitySystem.name_of(fac)], entries)


static func _facility_action(host, fac: String, aid: String) -> void:
	host.fac_state = host.FacState.ACTION
	var gs = GameState
	var err = ""
	if aid.begins_with("read:"):
		err = FacilitySystem.read_book(aid.substr(5))
	elif aid.begins_with("rematch:"):
		host._start_rematch(aid.substr(8))
		return
	else:
		match aid:
			"promote": gs.promote()
			"heritage_pending": host._open_pending(fac)
			"gwana_doc":
				var q = FacilitySystem.gwana_doc_quest()
				if not q.is_empty():
					RouteQueue.start_quest(q)
			"quest_board": host._open_quest_board(fac)
			"caravan_upgrade":
				err = TradeSystem.upgrade_caravan()
				if err == "":
					host._open_facility(fac)
			"branch_setup":
				err = TradeSystem.setup_branch()
				if err == "":
					host._open_facility(fac)
			"retire_cycle": host._open_retire_cycle()
			"bounty_board": host._open_bounties()
			"takbon": host._do_takbon()
			"seasonal": err = SideSystems.do_seasonal()
			"inn":
				err = SurvivalSystem.inn_rest()
				if err == "":
					AudioManager.play_sfx("camp_fire")
			"rumor": err = HiddenSystem.hear_rumor()
			"save": gs.save_game()
			"load":
				gs.load_game()
			"craft": host._open_craft(fac)
			"upgrade": host._open_upgrade()
			"barracks": host._open_party()
			"outpost": host._open_outpost(fac)
			"drill_joint": err = FacilitySystem.drill_joint()
			"trade": host._open_trade()
			"shop": host._open_shop(fac)
			"sell": host._open_sell(fac)
			"invest": TradeSystem.invest_town()
			"cure_all": gs.cure_field(gs.diseases())
			"swap_horse": err = FacilitySystem.swap_horse()
			"fast_travel": host._open_fast_travel()
			"temple_rest":
				err = SurvivalSystem.temple_rest()
				if err == "":
					AudioManager.play_sfx("camp_fire")
			"blessing": err = FacilitySystem.blessing()
			"haewon": host._play_field_mg("mg_bell", func(ok): FacilitySystem.haewon_done(ok))
			"bath": err = SurvivalSystem.spring_bath()
			"hyanggyo_study": err = FacilitySystem.hyanggyo_study()
			"temple_study": err = FacilitySystem.temple_study()
			"shrine_meditate": err = FacilitySystem.shrine_meditate()
			"give_gift": host._open_gift_menu(false)
			"city_perform":
				var perf_mg = "mg_jeonggan" if (gs.learned_skills.size() % 2 == 0) else "mg_tightrope"
				host._play_field_mg(perf_mg, func(ok): FacilitySystem.city_perform_done(ok))
			"checkpoint_info": pass
			"drill": err = FacilitySystem.drill()
			"hwacheop":
				var av = SideSystems.hwacheop_available()
				if av.is_empty():
					err = "지금 기록할 장면이 없습니다"
				else:
					SideSystems.take_snapshot(av[0])
			"investigate":
				var target = ""
				for h in DataDB.heritages_at(gs.current_node):  # 아직 답사하지 않은 첫 유산
					if not gs.heritage_state.has(h["id"]):
						target = String(h["id"])
						break
				if target == "":
					err = "조사할 유적이 없습니다(모두 답사함)"
				else:
					host._heritage_node(target)
			"ferry": host._open_ferry()
			"hazard_fight":
				var w = TravelSystem.roll_encounter("mountain", gs.current_node)
				if not w.is_empty():
					host._begin_battle({"id": "hazard", "name": "고개 돌파", "waves": w}, "")
	if err != "":
		gs.note(err)
