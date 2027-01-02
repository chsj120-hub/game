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
	host._close_all_modals()
	host.board_modal.open_board(fac)


## 카드에 들어갈 만큼만: 첫 문장, 그래도 길면 말줄임
static func _short(t: String) -> String:
	var s := t.get_slice(" — ", 1) if " — " in t else t
	s = s.split("\n")[0]
	var dot := s.find(". ", 14)
	if dot > 0:
		s = s.left(dot + 1)
	return s if s.length() <= 48 else s.left(46) + "…"


static func _open_events(host) -> void:
	var gs := GameState
	var e := QuickStart.menu_entries(host)  # 빠른 테스트일 때만 채워진다
	var here := []      # 이 자리에서 바로 할 수 있는 일(누르는 카드)
	var going := []     # 다른 곳에서 이어지는 일
	var offers := []    # 다른 고을에서 들을 수 있는 이야기
	var past := []      # 끝났거나 사양한 일
	for eid in gs.events_state.keys():
		var es := String(eid)
		var st: Dictionary = gs.events_state[es]
		var d := EventSystem.definition(es)
		var status := String(st.get("status", ""))
		var left := ""
		if status == "active" and int(d.get("deadline_days", 0)) > 0:
			left = "기한 %d일" % (int(d["deadline_days"]) - (gs.day() - int(st.get("started", gs.day()))))
		var s_txt := EventSystem.stage_text(es) if status == "active" else ""
		var nm := String(d.get("name", DataDB.display_name(es)))
		if EventSystem.is_offered(es):
			var onode := EventSystem.offer_node(es)
			if onode == gs.current_node:
				here.append({"text": nm, "icon": StoryFlow.mark(es), "hint": "%s · 말을 걸어 시작" % EventSystem.brief(es), "cb": func(): _event_stage(host, es)})
			else:
				offers.append({"note": true, "text": nm, "icon": StoryFlow.mark(es), "tag": "", "hint": "%s에서 · %s" % [HiddenSystem.place_text(onode), EventSystem.brief(es)]})
		elif status == "active" and String(EventSystem.current_stage(es).get("node", "")) == gs.current_node:
			var blk := EventSystem.rank_block(es)
			here.append({"icon": StoryFlow.mark(es), "text": nm + ("" if left == "" else " (%s)" % left), "hint": blk if blk != "" else _short(s_txt), "disabled": blk != "", "cb": func(): _event_stage(host, es)})
		elif status == "active":
			going.append({"note": true, "text": nm, "icon": StoryFlow.mark(es), "tag": left, "hint": (s_txt.get_slice(" — ", 0) + " · " if " — " in s_txt else "") + _short(s_txt)})
		else:
			past.append({"note": true, "text": nm, "icon": StoryFlow.mark(es), "tag": {"done": "마침", "resolved_by_court": "관군 수습", "declined": "사양함"}.get(status, status), "off": true})
	for part in [["지금 여기서", here], ["이어지는 일", going], ["다른 고을에서 들을 이야기", offers], ["지난 일", past]]:
		if not part[1].is_empty():
			e.append({"head": true, "text": "%s · %d" % [part[0], part[1].size()]})
			e.append_array(part[1])
	host.open_menu("이벤트·시나리오", e)


## 이벤트 단계: 먼저 대화 장면(stage.dialogue 또는 text) → talk 는 진행, choice 는 가운데 선택지(조건 미충족 비활성), 나머지는 행동 실행
static func _event_stage(host, eid: String) -> void:
	if EventSystem.is_offered(eid):
		GameState.request_dialogue(EventSystem.offer_scene(eid), func(choice: String):
			if choice == "accept":
				EventSystem.accept(eid)
				_event_stage(host, eid)
			elif choice == "decline":
				EventSystem.decline(eid))
		return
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
				GameState.note("【%s】 결정을 미뤘습니다 — 다시 말을 걸면 이어 갈 수 있습니다." % EventSystem.definition(eid).get("name", eid))
			else:
				host._event_choice(eid, choice)
		"minigame":
			host._play_field_mg(String(s["minigame"]), func(ok):
				DialogueSystem.play_situational(s, "minigame_dialogue", "on_success" if ok else "on_fail", bg, ttl)
				EventSystem.resolve_stage(eid, {"ok": ok}))
		"deliver":
			var ok := Inventory.remove_matching(String(s["item"]), int(s.get("qty", 1)))
			if not ok:
				GameState.note("필요 물품: %s ×%d" % [DataDB.display_name(String(s["item"])), int(s.get("qty", 1))])
			else:
				DialogueSystem.play_situational(s, "deliver_dialogue", "on_hand_over", bg, ttl)
			EventSystem.resolve_stage(eid, {"ok": ok})
			if ok:
				DialogueSystem.play_situational(s, "deliver_dialogue", "on_complete", bg, ttl)
		"battle":
			host._begin_battle({"id": "ev_" + eid, "name": EventSystem.definition(eid)["name"], "waves": EventSystem.stage_waves(s), "event": eid, "enemy_scale": float(s.get("enemy_scale", 1.0)),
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
	var n := SideSystems.claim_bounties()
	if gs.bounties.is_empty() or SideSystems.bounties_stale():
		SideSystems.refresh_bounties()
	var e := [{"head": true, "text": "방이 붙은 자 · %d일마다 새로 붙음%s" % [int(DataDB.side_doc.get("bounty", {}).get("refresh_days", 5)), "" if n == 0 else " · 방금 상금 %d건을 받음" % n]}]
	for b in gs.bounties:
		e.append({"note": true, "icon": Assets.portrait(String(b["enemy"])), "text": "%s ×%d" % [DataDB.display_name(String(b["enemy"])), int(b["count"])], "tag": "%d일 남음" % (int(b["expire"]) - gs.day()),
			"bar": [int(b["killed"]), int(b["count"])], "hint": "%d냥 · 명성 %d · 잡은 수 %d/%d\n%s: %s" % [int(b["money"]), int(b["rep"]), int(b["killed"]), int(b["count"]),
				DataDB.display_name(String(b.get("region", gs.current_region))), SideSystems.enemy_where(String(b["enemy"]))]})
	host.open_menu("포도청 현상수배", e)


static var _growth: CanvasLayer  ## 떠 있는 성장 연출(지워지면 저절로 무효)


## 성장 연출이 화면을 덮고 있는가. 그동안 본편 대화가 뒤에서 시작되지 않게 한다
static func growth_open() -> bool:
	return is_instance_valid(_growth) and not _growth.is_queued_for_deletion()


## 거점 건물이 한 단계 자랐을 때의 연출: 이전 그림이 새 그림으로 서서히 바뀌고, 이름과 새로 열린 기능이 뜬다. [계속]으로 닫는다.
static func play_growth(host, from_stage: int, to_stage: int) -> void:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.z_index = 200
	layer.modulate.a = 0.0
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	var old_t := TextureRect.new()
	var new_t := TextureRect.new()
	for pair in [[old_t, from_stage], [new_t, to_stage]]:
		var tr: TextureRect = pair[0]
		tr.texture = Assets.tex(OutpostSystem.building_image(int(pair[1])))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(tr)
	new_t.modulate.a = 0.0
	var flash := ColorRect.new()
	flash.color = Color(1.0, 0.93, 0.7, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)  # 아래 position·size 는 화면 왼쪽 위 기준 좌표다
	box.position = Vector2(560, 800)
	box.size = Vector2(800, 220)
	box.modulate.a = 0.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.06, 0.03, 0.82)
	sb.border_color = Color(1.0, 0.86, 0.5)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(18)
	box.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	box.add_child(v)
	var ttl := Label.new()
	ttl.text = "거점이 자랐습니다 — %s" % OutpostSystem.stage_name(to_stage)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 34)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	v.add_child(ttl)
	var dsc := Label.new()
	dsc.text = OutpostSystem.stage_unlocks(to_stage)
	dsc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dsc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dsc.add_theme_font_size_override("font_size", 22)
	dsc.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	v.add_child(dsc)
	var ok := Button.new()
	ok.text = "계속"
	ok.custom_minimum_size = Vector2(160, 46)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func():
		ok.disabled = true  # 사라지는 동안 또 눌러 두 번 닫지 않게
		var tw2 := layer.create_tween()
		tw2.tween_property(layer, "modulate:a", 0.0, 0.4)
		tw2.tween_callback(func():
			layer.get_parent().queue_free()  # 감싼 CanvasLayer 째로 지운다
			host._pump_dialogue.call_deferred()))  # 연출이 도는 동안 미뤄 둔 대화를 잇는다
	v.add_child(ok)
	layer.add_child(box)
	# Main 의 HUD·메뉴는 CanvasLayer 위에 그려지므로, 연출도 더 높은 CanvasLayer 에 얹어야 화면을 덮는다
	var cl := CanvasLayer.new()
	cl.layer = 100
	host.add_child(cl)
	_growth = cl
	cl.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # 트리에 넣은 뒤 크기를 확정해야 화면을 덮는다
	for ch in [black, old_t, new_t, flash]:
		(ch as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 1.0, 0.5)
	tw.tween_interval(0.5)
	tw.tween_property(flash, "color:a", 0.7, 0.35)  # 번쩍하며 그림이 바뀐다
	tw.tween_callback(func(): new_t.modulate.a = 1.0)
	tw.tween_property(flash, "color:a", 0.0, 0.9)
	tw.tween_property(box, "modulate:a", 1.0, 0.6)


## 거점 파견소 메뉴: 건설/확장 · 파견 현황 · 막사 열기
static func _open_outpost(host, fac: String) -> void:
	var gs := GameState
	var es: Array = []
	es.append({"text": "거점 %s · 파견소 %s · 정원 %d/%d · 보상 ×%.2f\n파견은 7일/30일 동안 묶이고, 거점 밖에서는 편지 요금이 더 듭니다." % [
		OutpostSystem.home_name(), ("%d단계" % OutpostSystem.lv()) if OutpostSystem.lv() > 0 else "미건설",
		OutpostSystem.active_count(), OutpostSystem.slots(), OutpostSystem.XP_MULT[OutpostSystem.lv()]]})
	if OutpostSystem.at_home() and OutpostSystem.lv() < OutpostSystem.MAX_LV:
		var nl := OutpostSystem.lv() + 1
		var blocked := OutpostSystem.upgrade_block()
		es.append({"text": "파견소 %s → %d단계 (%d냥)" % ["건설" if nl == 1 else "확장", nl, OutpostSystem.upgrade_cost()],
			"hint": blocked if blocked != "" else "정원 %d명 · 보상 ×%.2f" % [OutpostSystem.SLOTS[nl], OutpostSystem.XP_MULT[nl]], "cb": func():
				var e2 := OutpostSystem.upgrade()
				if e2 != "":
					gs.note(e2)
				var grown: Array = OutpostSystem.take_growth()
				if not grown.is_empty():
					play_growth(host, int(grown[0]), int(grown[1]))
				host._open_outpost(fac)})
	if OutpostSystem.at_home() and OutpostSystem.home_dev() < int(DataDB.overview.get("town_dev", {}).get("max", 5)):
		es.append({"text": "거점 발전기금 투자", "hint": TradeSystem.invest_hint(gs.home_node), "cb": func():
			TradeSystem.invest_town()
			host._open_outpost(fac)})
	if OutpostSystem.has_home() and OutpostSystem.lv() > 0:
		es.append({"text": "발전 지원 현황: 거점 %s 발전도 %d/5 · 지원 −%d%%  (파견 '발전 지원'으로 다음 단계 비용·명성 요건을 최대 50%%까지 덜어 줍니다)" % [
			OutpostSystem.home_name(), OutpostSystem.home_dev(), int(round(TradeSystem.dev_aid_of(gs.home_node) * 100.0))]})
	for nid in ([gs.home_node] if gs.current_node == gs.home_node else [gs.current_node, gs.home_node]):
		var job := OutpostSystem.city_job(String(nid))
		if job.is_empty():
			continue
		var lock := "" if OutpostSystem.type_open(String(job["id"])) else " — 파견소 %d단계부터" % int(job["min_lv"])
		es.append({"text": "★ %s 의뢰 【%s】%s\n%s\n%s" % [DataDB.display_name(String(nid)), job["name"], lock, job["desc"], OutpostSystem.situation_text(job)]})
	es.append({"text": "고을마다 그 고을만의 파견 의뢰가 하나씩 있습니다. 들른 고을의 객주·주막에서 맡기면 편지 요금이 없습니다. 사정과 보상은 장날(5일)마다 바뀝니다."})
	for cid in gs.dispatch.keys():
		es.append({"text": "  · %s — %s" % [DataDB.display_name(String(cid)), OutpostSystem.status_text(String(cid))]})
	es.append({"text": "막사 열기 (파견 보내기)", "cb": func(): host._open_barracks()})
	host.open_menu("거점 파견소", es)
