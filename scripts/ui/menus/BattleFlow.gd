class_name BattleFlow
extends RefCounted
## 결전 시작과 전투 결과 처리 (Main 에서 분리).


static func _start_instance(host, inst_id: String, qid: String) -> void:
	var inst = DataDB.get_row(inst_id).duplicate()
	if inst.is_empty():
		return
	# 퀘스트 결전: 서사(24 narratives)의 battle_dialogue — intro_banter 를 본 뒤 전투, 승패 뒤 victory/defeat
	var nv = DialogueSystem.narrative(qid)
	if nv.has("battle_dialogue"):
		inst["battle_dialogue"] = nv["battle_dialogue"]  # 서사가 없으면 결전 행 자신의 대사를 쓴다
	inst["dlg_bg"] = GameState.current_node
	if DialogueSystem.play_situational(inst, "battle_dialogue", "intro_banter", GameState.current_node, String(nv.get("title", inst.get("name", ""))),
			func(_c): host._begin_battle(inst, qid)):
		host._pump_dialogue.call_deferred()
	else:
		host._begin_battle(inst, qid)


## 보스 재전 — 퀘스트를 마친 결전지에서 일정 주기마다. 퀘스트 보상은 없고 재료는 확률로만.
static func _start_rematch(host, inst_id: String) -> void:
	var inst = DataDB.get_row(inst_id).duplicate(true)
	if inst.is_empty():
		return
	inst["rematch"] = true
	inst["name"] = "재전: " + String(inst.get("name", ""))
	inst["dlg_bg"] = GameState.current_node
	host._begin_battle(inst, "")


static func _start_hidden_boss(host, boss: Dictionary, qid: String) -> void:
	var nv = DialogueSystem.narrative(qid)
	var eid = String(boss.get("enemy_id", "en_samhan_imperial_dragon"))
	var inst = {
		"id": "hb_" + qid,
		"name": String(boss.get("name", DataDB.display_name(eid))),
		"waves": [[eid]],
		"is_hidden_boss": true,
		"battle_dialogue": nv.get("battle_dialogue", {}),
		"dlg_bg": GameState.current_node,
	}
	if DialogueSystem.play_situational(inst, "battle_dialogue", "intro_banter", GameState.current_node, String(nv.get("title", inst["name"])),
			func(_c): host._begin_battle(inst, qid)):
		host._pump_dialogue.call_deferred()
	else:
		host._begin_battle(inst, qid)


static func _begin_battle(host, inst: Dictionary, qid: String) -> void:
	host._close_all_modals()
	host.map_modal.close()
	host.in_battle = true
	# 길에서 만난 싸움은 걷던 풍경 위에서 그대로 벌인다. 거점 안·뱃길·결전은 전투 배경 그림
	# 싸우기 전에 현장 미니게임을 묻는 결전은 묻는 동안 보일 그림이 있어야 하므로 이어 붙이지 않는다
	var joined: bool = not host.city.visible and String(inst.get("minigame", "")) == ""
	var on_road: bool = joined and host.battle.uses_road(inst) and host.field.enter_battle()
	host.battle.backdrop = host.field if on_road else null
	host.battle.under = host.field if joined and not on_road else null
	host.field.visible = joined
	host.battle.show()
	host.dash.set_enabled(false)
	GameState.note("전투 개시: %s" % inst.get("name", ""))
	for cid in GameState.party:
		var scid := String(cid)
		if CompanionSystem.is_spirit(scid):
			GameState.note("%s %s 강림 — 전투에 기운을 실어 줍니다." % [CompanionSystem.kind_badge(scid), String(DataDB.get_row(scid).get("name", scid))])
	AudioManager.play_sfx("battle_start")
	var has_boss = bool(inst.get("is_hidden_boss", false))
	var boss_ids := []
	for wv in inst.get("waves", []):
		for eid in wv:
			if int(DataDB.get_row(String(eid)).get("boss_tier", 0)) > 0:
				has_boss = true
				boss_ids.append(String(eid))
	if has_boss:
		AudioManager.play_boss_bgm(boss_ids)
	else:
		AudioManager.play_bgm("battle")
	host.battle.start(inst, qid)


static func _on_battle_finished(host, result: String, summary: Dictionary) -> void:
	var gs = GameState
	host.in_battle = false
	host.battle.hide()
	host.field.show()
	host.field.leave_battle()
	host.dash.set_enabled(true)
	AudioManager.play_field_bgm()
	gs.tick_battle_buffs()
	var inst = host.battle.instance
	if result in ["victory", "defeat"]:   # 전투 상황별 대사(승리·패배) — 전투 화면이 닫힌 뒤 재생
		DialogueSystem.play_situational(inst, "battle_dialogue", result, String(inst.get("dlg_bg", gs.current_node)), String(inst.get("name", "")))
	match result:
		"victory":
			AudioManager.play_sfx("quest_done")
			gs.add_money(int(summary["money"]))
			var rep = gs.add_reputation(int(summary["reputation"]), gs.current_region, true)  # 일반 처치 = 반복 원천
			rep += gs.add_reputation(int(summary.get("rep_boss", 0)), gs.current_region)     # 보스 = 1회성, 도 명성 적립
			gs.note("전투 보상: 명성 +%d · 엽전 +%d냥" % [rep, int(summary["money"])])
			if gs.is_night() or String(inst.get("pass", "")) != "" or (inst.get("resume_travel", false) and host.traveler.terrain_now == "mountain"):
				CallingSystem.on_battle(int(summary["reputation"]))
			gs.bump("battle_win")
			var killed_boss = bool(inst.get("is_hidden_boss", false))
			for k in summary["killed"]:
				SideSystems.on_kill(String(k))
				if int(DataDB.get_row(String(k)).get("boss_tier", 0)) > 0:
					killed_boss = true
			if killed_boss:
				gs.bump("boss_win")
			if bool(inst.get("rematch", false)):
				gs.flags["rematch_" + String(inst.get("id", ""))] = gs.day()
			elif killed_boss:
				gs.flags["boss_cleared_" + String(inst.get("id", ""))] = true  # 첫 결전 보상은 한 번만, 재전 해금 기준
			for d in summary["drops"]:
				gs.add_item(String(d))
				gs.note("전리품: %s" % DataDB.display_name(String(d)))
			if host.battle.quest_id != "":
				RouteQueue.complete_external(host.battle.quest_id)
			if inst.has("event"):
				EventSystem.resolve_stage(String(inst["event"]), {"ok": true})
			EventSystem.check_true_ending()
			if String(inst.get("pass", "")) != "":
				PassSystem.on_cleared(String(inst["pass"]))
			if inst.get("resume_travel", false):
				host.traveler.resume()
		"defeat":
			AudioManager.play_sfx("defeat")
			if DemoMode.on():
				gs.note("고 할망이 해녀들을 불러와 왜구를 막아섰습니다. 몸을 추슬렀으니 다시 맞서 볼 수 있습니다.")
			else:
				SurvivalSystem.rescue_to_inn()
			if inst.has("event"):
				EventSystem.resolve_stage(String(inst["event"]), {"ok": false})
		_:
			gs.note("전장에서 이탈했습니다.")
			if String(summary.get("escape", "")) in ["flee", "retreat"]:  # 연막통으로 빠져나오면 벌칙 없음
				SpecialSystem.apply_flee(inst)
			if String(inst.get("pass", "")) != "":  # 도망쳐서는 고개를 넘지 못한다
				host.traveler.retreat()
			elif inst.get("resume_travel", false):
				host.traveler.resume()
	if inst.get("sea", false):
		if result == "defeat":
			host.traveler.drop_route()
			host.traveler.pos = DataDB.node_pos(gs.current_node)
		elif not host.traveler.moving:  # 뱃길 끝에서 벌인 싸움: 닫혔던 도착 창을 다시 연다
			host._on_arrived(gs.current_node, true)
	if DemoMode.on() and result != "victory":  # 체험: 잃는 것 없이 온전한 몸으로 바로 다시 싸운다
		QuickStart.heal()
	if inst.get("climb", false):  # 큰 산 답사 가운데 벌인 싸움
		MountainSystem.after_fight(host, result == "victory")
	gs.stats_changed.emit()
	host._pump_dialogue.call_deferred()
