class_name QuestMenu
extends RefCounted
## 무역·의뢰 게시판·이벤트·현상 수배·거점 파견소 화면 (Main 에서 분리).


static func _open_trade(host) -> void:
	var e = [{"text": "📒 팔도 무역 장부 · 시세 변동 · 라이벌 상단 보기", "icon": Assets.ui_icon("ledger"), "cb": host._open_ledger}]
	for q in TradeSystem.trade_quests_here():
		var st := TradeSystem.quest_state(q)
		var terms := "위탁 운임 %d%% · 짐은 화주 제공(매 장 반복)" % int(float(q.get("margin", 0.3)) * 100) if q.get("consign", false) else "대금 %.1f배 + 명성" % float(q.get("margin", 1.8))
		if String(q.get("reward_item", "")) != "":
			terms += " + " + DataDB.display_name(String(q["reward_item"]))
		var desc := "%s: %s ×%d  %s → %s (%s)" % [q["name"], DataDB.display_name(String(q["item"])), int(q["qty"]), DataDB.display_name(String(q["from"])), DataDB.display_name(String(q["to"])), terms]
		if st == "":
			if String(q.get("from", "")) == GameState.current_node:
				e.append({"text": desc, "hint": "수락", "cb": func(): TradeSystem.accept_trade(q)})
			else:
				e.append({"text": "%s (출발지 %s에서 수락)" % [desc, DataDB.display_name(String(q.get("from", "")))]})
		elif st == "accepted":
			e.append({"text": desc, "hint": "납품", "cb": func(): TradeSystem.deliver_trade(q)})
	for b in DataDB.overview.get("trade", {}).get("seasonal_sell_bonus", []):
		e.append({"text": "계절 교역: %s — %s 매도가 ×%.2f" % [b["name"], DataDB.display_name(String(b["region"])), float(b["mult"])]})
	e.append({"text": "쌀 시세: %s %d냥 — 삼남(35냥)에서 사서 북방(80냥)에 팔면 차익. 1섬 무게 20" % [DataDB.display_name(GameState.current_region), Balance.regional_rice_price(GameState.current_region)]})
	host.open_menu("무역", e)


static func _open_quest_board(host, fac: String) -> void:
	var comms := SideSystems.board_commissions_for(fac)
	var list := RouteQueue.board_quests(GameState.current_node, fac)
	var e := [{"text": "%s 의뢰 게시판 (반복 청부 · 주인공 성향 보너스 +15%%)" % FacilitySystem.NAMES.get(fac, fac)}]
	for c in comms:
		var cid := String(c.get("id", ""))
		var rec_c := " ★특화(+15%)" if String(c.get("hero_bonus_class", "")) == GameState.class_id else ""
		var need := int(c.get("need", 1))
		var prog := int(c.get("progress", 0)) if String(c.get("kind", "")) in ["hunt_bounty", "escort_patrol"] else GameState.count(String(c.get("target_id", "")))
		var lbl := "[%s] %s%s" % [String(c.get("kind_name", "청부")), String(c.get("title", "")), rec_c]
		if not bool(c.get("accepted", false)):
			e.append({"text": lbl, "hint": "수락 · %d냥 · 명성 %d — %s" % [int(c.get("money", 0)), int(c.get("rep", 0)), String(c.get("desc", ""))], "cb": func():
				SideSystems.accept_commission(cid)
				_open_quest_board(host, fac)})
		elif SideSystems.can_complete_commission(c):
			e.append({"text": "★ [완료 보고] " + lbl, "hint": "보상 수령 +%d냥 · 명성 +%d" % [int(c.get("money", 0)), int(c.get("rep", 0))], "cb": func():
				SideSystems.complete_commission(cid)
				_open_quest_board(host, fac)})
		else:
			e.append({"text": "[진행 %d/%d] %s" % [mini(prog, need), need, lbl], "hint": String(c.get("desc", ""))})
	for q in list:
		var qc: Dictionary = q
		var rec := " ★추천(+15%)" if RouteQueue.is_hero_recommended(qc) else ""
		var start_nm := DataDB.display_name(String(qc["route"][0])) if not qc.get("route", []).is_empty() else ""
		e.append({
			"text": "[%d등급] %s%s" % [int(qc.get("tier", 1)), String(qc["name"]), rec],
			"hint": "출발: %s · %s" % [start_nm, RouteQueue.describe(qc.get("route", []))],
			"cb": func(): RouteQueue.start_quest(qc)
		})
	if comms.is_empty() and list.is_empty():
		e.append({"text": "지금 게시판에 새로 올라온 의뢰가 없습니다. (여정 장부 또는 다른 고을을 확인해 보세요)"})
	host.open_menu("의뢰 게시판", e)


static func _open_events(host) -> void:
	var gs := GameState
	var e := []
	for eid in gs.events_state.keys():
		var es := String(eid)
		var st: Dictionary = gs.events_state[es]
		var d := EventSystem.definition(es)
		var status := String(st.get("status", ""))
		var left := ""
		if status == "active" and int(d.get("deadline_days", 0)) > 0:
			left = " · 기한 %d일" % (int(d["deadline_days"]) - (gs.day() - int(st.get("started", gs.day()))))
		var s_txt := EventSystem.stage_text(es) if status == "active" else ""
		var title_s := "%s [%s]%s" % [d.get("name", DataDB.display_name(es)), {"active": "진행", "done": "완료", "resolved_by_court": "관군 수습"}.get(status, status), left]
		if status == "active" and String(EventSystem.current_stage(es).get("node", "")) == gs.current_node:
			var blk := EventSystem.rank_block(es)
			e.append({"text": "★ " + title_s, "hint": blk if blk != "" else ("지금 진행: " + s_txt), "disabled": blk != "", "cb": func(): _event_stage(host, es)})
		else:
			e.append({"text": title_s + (" — " + s_txt if s_txt != "" else "")})
	host.open_menu("이벤트·시나리오", e)


## 이벤트 단계: 먼저 대화 장면(stage.dialogue 또는 text) → talk 는 진행, choice 는 가운데 선택지(조건 미충족 비활성), 나머지는 행동 실행
static func _event_stage(host, eid: String) -> void:
	var s := EventSystem.current_stage(eid)
	if s.is_empty():
		return
	var d := DialogueSystem.from_stage(eid, s)
	GameState.request_dialogue(d, host._event_after_dialogue.bind(eid))


static func _event_after_dialogue(host, choice: String, eid: String) -> void:
	var s := EventSystem.current_stage(eid)
	var bg := String(s.get("node", GameState.current_node))
	var ttl := String(EventSystem.definition(eid).get("name", ""))
	match String(s.get("action", "talk")):
		"talk":
			EventSystem.resolve_stage(eid, {"ok": true})
		"choice":
			if choice == "":
				GameState.note("【%s】 결정을 미뤘습니다 — 다시 [≡ 메뉴 → 이벤트]에서 이어 갈 수 있습니다." % EventSystem.definition(eid).get("name", eid))
			else:
				host._event_choice(eid, choice)
		"minigame":
			host._play_field_mg(String(s["minigame"]), func(ok):
				DialogueSystem.play_situational(s, "minigame_dialogue", "on_success" if ok else "on_fail", bg, ttl)
				EventSystem.resolve_stage(eid, {"ok": ok}))
		"deliver":
			var ok := GameState.remove_item(String(s["item"]), int(s.get("qty", 1)))
			if not ok:
				GameState.note("필요 물품: %s ×%d" % [DataDB.display_name(String(s["item"])), int(s.get("qty", 1))])
			else:
				DialogueSystem.play_situational(s, "deliver_dialogue", "on_hand_over", bg, ttl)
			EventSystem.resolve_stage(eid, {"ok": ok})
			if ok:
				DialogueSystem.play_situational(s, "deliver_dialogue", "on_complete", bg, ttl)
		"battle":
			host._begin_battle({"id": "ev_" + eid, "name": EventSystem.definition(eid)["name"], "waves": s["waves"], "event": eid,
				"battle_dialogue": s.get("battle_dialogue", {}), "dlg_bg": bg}, "")
		"instance":
			var inst := DataDB.get_row(String(s["instance"]))
			var row := inst.duplicate()
			row["event"] = eid
			row["battle_dialogue"] = s.get("battle_dialogue", {})
			row["dlg_bg"] = bg
			host._begin_battle(row, "")


static func _open_bounties(host) -> void:
	var gs := GameState
	if gs.bounties.is_empty():
		SideSystems.refresh_bounties()
	var n := SideSystems.claim_bounties()
	var e := [{"text": "현상수배지 (%d일마다 갱신) — 수령 %d건" % [int(DataDB.side_doc.get("bounty", {}).get("refresh_days", 5)), n]}]
	for b in gs.bounties:
		e.append({"text": "%s ×%d (%d/%d) — 명성 %d · %d냥 · ~%d일" % [DataDB.display_name(String(b["enemy"])), int(b["count"]), int(b["killed"]), int(b["count"]), int(b["rep"]), int(b["money"]), int(b["expire"])]})
	host.open_menu("포도청 현상수배", e)


## 거점 파견소 메뉴: 거점 삼기 · 건설/확장 · 파견 현황 · 막사 열기
static func _open_outpost(host, fac: String) -> void:
	var gs := GameState
	var es: Array = []
	es.append({"text": "거점 %s · 파견소 %s · 정원 %d/%d · 보상 ×%.2f\n파견은 7일/30일 동안 묶이고, 거점 밖에서는 편지 요금이 더 듭니다." % [
		OutpostSystem.home_name(), ("Lv.%d" % OutpostSystem.lv()) if OutpostSystem.lv() > 0 else "미건설",
		OutpostSystem.active_count(), OutpostSystem.slots(), OutpostSystem.XP_MULT[OutpostSystem.lv()]]})
	if not OutpostSystem.has_home() and (DataDB.node_has(gs.current_node, "gaekju") or DataDB.node_has(gs.current_node, "jumak")):
		es.append({"text": "이곳을 거점으로 삼기 (%d냥)" % OutpostSystem.HOME_COST, "hint": "한 번 정하면 바꿀 수 없습니다", "cb": func():
				var e := OutpostSystem.set_home()
				if e != "":
					gs.note(e)
				host._open_outpost(fac)})
	if OutpostSystem.at_home() and OutpostSystem.lv() < OutpostSystem.MAX_LV:
		var nl := OutpostSystem.lv() + 1
		var blocked := OutpostSystem.upgrade_block()
		es.append({"text": "파견소 %s → Lv.%d (%d냥)" % ["건설" if nl == 1 else "확장", nl, OutpostSystem.upgrade_cost()],
			"hint": blocked if blocked != "" else "정원 %d명 · 보상 ×%.2f" % [OutpostSystem.SLOTS[nl], OutpostSystem.XP_MULT[nl]], "cb": func():
				var e2 := OutpostSystem.upgrade()
				if e2 != "":
					gs.note(e2)
				host._open_outpost(fac)})
	if OutpostSystem.at_home() and OutpostSystem.home_dev() < int(DataDB.overview.get("town_dev", {}).get("max", 5)):
		es.append({"text": "거점 발전기금 투자", "hint": TradeSystem.invest_hint(gs.home_node), "cb": func():
			TradeSystem.invest_town()
			host._open_outpost(fac)})
	if OutpostSystem.has_home() and OutpostSystem.lv() > 0:
		es.append({"text": "발전 지원 현황: 거점 %s 발전도 %d/5 · 지원 −%d%%  (파견 '발전 지원'으로 다음 단계 비용·명성 요건을 최대 50%%까지 덜어 줍니다)" % [
			OutpostSystem.home_name(), OutpostSystem.home_dev(), int(round(TradeSystem.dev_aid_of(gs.home_node) * 100.0))]})
	var job := OutpostSystem.city_job(gs.home_node)
	if not job.is_empty():
		es.append({"text": "★ 이 거점 전용 의뢰 【%s】 %s" % [job["name"], job["desc"]]})
	for cid in gs.dispatch.keys():
		es.append({"text": "  · %s — %s" % [DataDB.display_name(String(cid)), OutpostSystem.status_text(String(cid))]})
	es.append({"text": "막사 열기 (파견 보내기)", "cb": func(): host._open_party()})
	host.open_menu("거점 파견소", es)
