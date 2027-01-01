class_name QuestJournalModal
extends Control
## 여정 저널: 지금 하고 있는 일(퀘스트·이야기)과 새 제안·완료 기록을 한눈에 보는 창.
## 왼쪽 목록에서 고르면 오른쪽에 목표(동선 체크)·보상·버튼이 나온다. 수락은 여기서 하지 않는다
## (의뢰 게시판·이야기꾼·동료 영입 등 각자의 자리에서 수락하고, 저널은 읽고 추적하는 곳).

signal close_requested  ## [닫기 ✕]: Main 이 받아 시설 선택까지 함께 푼다
signal track_on_map(node_id: String)
signal start_instance_requested(inst_id: String, qid: String)
signal start_hidden_boss_requested(boss: Dictionary, qid: String)
signal open_board_requested

var sel_key: String = ""
var info_lbl: Label
var list_box: VBoxContainer
var detail_box: VBoxContainer

const CAT_KO := {"main": "서사", "region": "지역 의뢰", "bond": "인연", "trade": "교역·생활"}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # 창 바깥의 시설·아래 단추는 그대로 눌린다(같은 단추를 다시 누르면 닫힘)
	var panel := PanelContainer.new()
	panel.position = Vector2(424, 24)
	panel.size = Vector2(1440, 676)
	panel.add_theme_stylebox_override("panel", Assets.panel_style("window",Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var title := Label.new()
	title.text = "여정 저널"
	Assets.title(title, 32)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	UiKit.window_head(head, title)
	var board_b := Button.new()
	board_b.text = "맡을 수 있는 의뢰 어디서? (장부)"
	board_b.custom_minimum_size = Vector2(240, 40)
	board_b.pressed.connect(func(): open_board_requested.emit())
	head.add_child(board_b)
	var close_b := Button.new()
	close_b.text = "닫기 ✕"
	close_b.custom_minimum_size = Vector2(110, 40)
	close_b.pressed.connect(close_requested.emit)
	head.add_child(close_b)

	info_lbl = Label.new()
	info_lbl.add_theme_font_size_override("font_size", 21)
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_lbl)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	var lsc := ScrollContainer.new()
	lsc.custom_minimum_size = Vector2(520, 480)
	lsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(lsc)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	lsc.add_child(list_box)
	var dsc := ScrollContainer.new()
	dsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(dsc)
	var dp := PanelContainer.new()
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.89, 0.95)
	sb.border_color = Color(0.55, 0.4, 0.22, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	dp.add_theme_stylebox_override("panel", sb)
	dsc.add_child(dp)
	detail_box = VBoxContainer.new()
	detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_box.add_theme_constant_override("separation", 8)
	dp.add_child(detail_box)
	hide()


func open_journal(select: String = "") -> void:
	if select != "":
		sel_key = select
	refresh()
	show()
	move_to_front()


func close() -> void:
	hide()


## 목록 항목 모으기: [{key, kind, title, sub, section}]
func _entries() -> Array:
	var gs := GameState
	var out := []
	for qid in gs.active_quests.keys():
		var q: Dictionary = gs.active_quests[qid]
		var tgt := RouteQueue.current_target(String(qid))
		out.append({"key": "q:" + String(qid), "kind": "quest", "id": String(qid), "section": "진행 중",
			"title": ("★ " if gs.tracked_quest_id == String(qid) else "") + String(q.get("name", qid)),
			"sub": "다음: " + DataDB.display_name(tgt)})
	for eid in gs.events_state.keys():
		var st := String(gs.events_state[eid].get("status", ""))
		var d := EventSystem.definition(String(eid))
		if d.is_empty():
			continue
		if st == "active":
			var main_story := StoryFlow.is_story(String(eid))
			out.append({"key": "e:" + String(eid), "kind": "event", "id": String(eid), "section": "본편 이야기" if main_story else "진행 중",
				"title": String(d.get("name", eid)), "sub": ("다음: " if main_story else "이야기 · ") + DataDB.display_name(String(EventSystem.current_stage(String(eid)).get("node", "")))})
		elif st in ["offered", "declined"]:
			out.append({"key": "o:" + String(eid), "kind": "offer", "id": String(eid), "section": "새 제안·사양한 이야기",
				"title": String(d.get("name", eid)), "sub": "%s · %d등급%s · %s" % ["새 제안" if st == "offered" else "사양함", int(d.get("tier", 1)),
					" · 싸움" if EventSystem.has_battle(String(eid)) else "", DataDB.display_name(EventSystem.offer_node(String(eid)))]})
		elif st in ["done", "resolved_by_court"]:
			out.append({"key": "d:" + String(eid), "kind": "done_event", "id": String(eid), "section": "끝낸 일",
				"title": "✔ " + String(d.get("name", eid)), "sub": "관군 수습" if st == "resolved_by_court" else "완료"})
	for rq in RouteQueue.heard_rumors():  # 듣기만 하고 아직 맡지 않은 소문(다른 권역 것까지)
		var rroute: Array = rq.get("route", [])
		out.append({"key": "r:" + String(rq["id"]), "kind": "rumor", "id": String(rq["id"]), "section": "들은 소문",
			"title": String(rq.get("name", rq["id"])), "sub": "%d등급 · 출발: %s" % [int(rq.get("tier", 1)), DataDB.display_name(String(rroute[0])) if not rroute.is_empty() else "이 권역"]})
	var shown_done := 0
	for qid in gs.completed_quests:
		if shown_done >= 30:
			break
		shown_done += 1
		out.append({"key": "c:" + String(qid), "kind": "done_quest", "id": String(qid), "section": "끝낸 일",
			"title": "✔ " + DataDB.display_name(String(qid)), "sub": "완료"})
	var order := {"본편 이야기": -1, "진행 중": 0, "들은 소문": 1, "새 제안·사양한 이야기": 2, "끝낸 일": 3}
	var idx := 0
	for e in out:
		e["_o"] = int(order.get(String(e["section"]), 9)) * 10000 + idx
		idx += 1
	out.sort_custom(func(a, b): return int(a["_o"]) < int(b["_o"]))
	return out


func refresh() -> void:
	var gs := GameState
	var cnt := RouteQueue.active_counts(gs.current_region)
	var pin := DataDB.display_name(gs.tracked_quest_id) if gs.tracked_quest_id != "" else "없음"
	var tales := gs.events_state.keys().filter(func(e): return EventSystem.is_active(String(e))).size()
	info_lbl.text = "하고 있는 이야기 %d · 맡은 의뢰 %d (이 권역 %d/%d · 전국 %d/%d) · 추적 핀: [%s]" % [
		tales, gs.active_quests.size(), int(cnt["region"]), int(cnt["max_region"]), int(cnt["global"]), int(cnt["max_global"]), pin]
	for c in list_box.get_children():
		c.queue_free()
	var entries := _entries()
	var keys := entries.map(func(e): return String(e["key"]))
	if sel_key == "" or not (sel_key in keys):
		sel_key = String(keys[0]) if not keys.is_empty() else ""
	var last_section := ""
	for e in entries:
		if String(e["section"]) != last_section:
			last_section = String(e["section"])
			var h := Label.new()
			h.text = "▣ " + last_section
			if last_section == "들은 소문":  # 진행 중인 소문 의뢰도 자리를 차지한다
				h.text += " (소문 자리 %d/%d)" % [RouteQueue.active_rumor_count(), RouteQueue.max_rumor_active()]
			h.add_theme_font_size_override("font_size", 22)
			h.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
			list_box.add_child(h)
		var b := Button.new()
		b.text = "%s\n%s" % [e["title"], e["sub"]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 58)
		b.clip_text = true
		b.icon = StoryFlow.mark(String(e["id"])) if String(e["kind"]) in ["event", "offer", "done_event"] else CodexQuestModal._q_icon(DataDB.get_row(String(e["id"])))
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 44)
		if String(e["key"]) == sel_key:
			UiKit.pick(b, true)
		var k := String(e["key"])
		b.pressed.connect(func():
			sel_key = k
			AudioManager.play_sfx("page_turn")
			refresh())
		list_box.add_child(b)
	if entries.is_empty():
		var l := Label.new()
		l.text = "아직 진행 중인 일이 없습니다.\n주막·관아 의뢰 게시판이나 마을 사람들에게서 일거리를 찾아 보세요."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 20)
		list_box.add_child(l)
	_build_detail(entries)


func _find(entries: Array) -> Dictionary:
	for e in entries:
		if String(e["key"]) == sel_key:
			return e
	return {}


func _build_detail(entries: Array) -> void:
	for c in detail_box.get_children():
		c.queue_free()
	var e := _find(entries)
	if e.is_empty():
		_label("왼쪽 목록에서 일을 고르면 자세한 내용이 나옵니다.", 20)
		return
	match String(e["kind"]):
		"quest":
			_detail_quest(String(e["id"]))
		"event":
			_detail_event(String(e["id"]))
		"offer":
			_detail_offer(String(e["id"]))
		"rumor":
			_detail_rumor(String(e["id"]))
		_:
			_label(String(e["title"]), 26, Color(0.45, 0.2, 0.04))
			_label("끝낸 일입니다. 도감에 기록이 남아 있습니다.", 20)


func _label(text: String, size: int = 20, color: Color = Color(0.2, 0.12, 0.05)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	detail_box.add_child(l)
	return l


func _button_row() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	detail_box.add_child(h)
	return h


func _btn(row: HBoxContainer, text: String, cb: Callable, disabled: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(cb)
	row.add_child(b)
	return b


## 의뢰 갈래(장부·도감 공용)
static func cat_of(q: Dictionary) -> String:
	var qt := String(q.get("type", ""))
	if qt in ["hero_mandatory", "intro", "post_ending", "main", "event"]:
		return "main"
	if qt in ["companion", "companion_promo", "companion_bond", "bond"] or q.has("companion") or q.has("bond_companion"):
		return "bond"
	if qt in ["trade", "trade_story", "trade_comedy", "bounty", "gwana_doc", "daily_custom", "recipe", "recipe_comedy", "gear", "mount"]:
		return "trade"
	return "region"


static func reward_text(r: Variant) -> String:
	if typeof(r) != TYPE_DICTIONARY:
		return ""
	var parts := PackedStringArray()
	var d: Dictionary = r
	if d.has("money"):
		parts.append("%d냥" % int(d["money"]))
	if d.has("reputation") or d.has("rep"):
		parts.append("명성 %d" % int(d.get("reputation", d.get("rep", 0))))
	for k in ["item", "mount", "companion", "instance"]:
		if d.has(k) and typeof(d[k]) == TYPE_STRING and String(d[k]) != "":
			parts.append(DataDB.display_name(String(d[k])))
	return ", ".join(parts)


func _detail_quest(qid: String) -> void:
	var gs := GameState
	var q: Dictionary = gs.active_quests.get(qid, {})
	if q.is_empty():
		return
	var route: Array = q.get("route", [])
	var idx := int(q.get("index", 0))
	_label("%s" % q.get("name", qid), 28, Color(0.45, 0.2, 0.04))
	_label("%s · %d등급%s" % [CAT_KO.get(cat_of(q), "의뢰"), int(q.get("tier", 1)), " · ★추천(성향 +15%)" if RouteQueue.is_hero_recommended(q) else ""], 19, Color(0.4, 0.3, 0.2))
	var row := DataDB.get_row(qid)
	var summ := String(row.get("summary", q.get("summary", "")))
	if summ != "":
		_label(summ, 20)
	_label("— 가야 할 길 —", 21, Color(0.45, 0.2, 0.04))
	for i in route.size():
		var mark := "☑" if i < idx else ("▶" if i == idx else "☐")
		var l := _label("%s %s" % [mark, DataDB.display_name(String(route[i]))], 21, Color(0.2, 0.5, 0.2) if i < idx else (Color(0.7, 0.3, 0.05) if i == idx else Color(0.4, 0.35, 0.3)))
		l.add_theme_font_size_override("font_size", 21)
	var rt := reward_text(q.get("reward", {}))
	if rt != "":
		_label("보상: " + rt, 20)
	_lore_note(qid, q)
	var tgt := RouteQueue.current_target(qid)
	var tgt_node := DataDB.node_of(tgt)
	_way_label(tgt_node)
	var pinned := gs.tracked_quest_id == qid
	var br := _button_row()
	_btn(br, "★ 추적 중 (해제)" if pinned else "추적 핀 꽂기", func():
		RouteQueue.set_tracked_quest("" if pinned else qid)
		refresh())
	_btn(br, "지도에서 보기", func():
		RouteQueue.set_tracked_quest(qid)
		close()
		track_on_map.emit(tgt_node))
	if q.get("ready", false) and q.has("hidden_boss") and not Dictionary(q["hidden_boss"]).is_empty():
		_btn(br, "🐉 숨은 보스 결전", func():
			close()
			start_hidden_boss_requested.emit(q["hidden_boss"], qid), tgt_node != gs.current_node)
	elif q.get("ready", false):
		_btn(br, "⚔ 결전 시작", func():
			close()
			start_instance_requested.emit(String(q["reward"]["instance"]), qid), tgt_node != gs.current_node)
	if String(q.get("type", "")) != "hero_mandatory":
		_btn(br, "포기(초기화)", func():
			RouteQueue.fail_quest(qid)
			refresh())


func _detail_event(eid: String) -> void:
	var gs := GameState
	var d := EventSystem.definition(eid)
	var st: Dictionary = gs.events_state.get(eid, {})
	var stages: Array = d.get("stages", [])
	var si := int(st.get("stage", 0))
	_label(String(d.get("name", eid)), 28, Color(0.45, 0.2, 0.04))
	_label("이야기 · %d / %d 단계" % [mini(si + 1, stages.size()), stages.size()], 19, Color(0.4, 0.3, 0.2))
	if int(d.get("deadline_days", 0)) > 0:
		_label("기한: %d일 남음" % (int(d["deadline_days"]) - (gs.day() - int(st.get("started", gs.day())))), 19, Color(0.6, 0.25, 0.1))
	_label("— 이야기의 흐름 —", 21, Color(0.45, 0.2, 0.04))
	for i in stages.size():
		var s: Dictionary = stages[i]
		var mark := "☑" if i < si else ("▶" if i == si else "☐")
		var txt := String(s.get("text", "")) if i <= si else "(아직 모릅니다)"
		_label("%s %s — %s" % [mark, DataDB.display_name(String(s.get("node", ""))) if i <= si else "???", txt], 20, Color(0.2, 0.5, 0.2) if i < si else (Color(0.7, 0.3, 0.05) if i == si else Color(0.4, 0.35, 0.3)))
	_lore_note(eid)
	var node := String(EventSystem.current_stage(eid).get("node", ""))
	_way_label(node)
	var br := _button_row()
	_btn(br, "지도에서 보기", func():
		close()
		track_on_map.emit(node), node == "")


## 설명 끝의 〔각색〕·〔창작〕 안내
func _lore_note(id: String, q: Dictionary = {}) -> void:
	var t := LoreNote.text(id, q)
	if t != "":
		_label(t, 18, Color(0.38, 0.3, 0.42))


## 갈 곳이 아직 지도에 없는 숨은 곳이면 들은 길을 적어 준다
func _way_label(node: String) -> void:
	var way := HiddenSystem.way_text(node)
	if way != "":
		_label("들은 길: %s\n지도에는 없는 곳입니다. 그 부근으로 걸어가면 눈에 띕니다." % way, 20, Color(0.1, 0.25, 0.55))


func _detail_rumor(qid: String) -> void:
	var q := DataDB.get_row(qid)
	var route: Array = q.get("route", [])
	var start := String(route[0]) if not route.is_empty() else ""
	_label(String(q.get("name", qid)), 28, Color(0.45, 0.2, 0.04))
	_label("들은 소문 · %s · %d등급%s" % [CAT_KO.get(cat_of(q), "의뢰"), int(q.get("tier", 1)), " · ★추천(성향 +15%)" if RouteQueue.is_hero_recommended(q) else ""], 19, Color(0.4, 0.3, 0.2))
	if String(q.get("summary", "")) != "":
		_label(String(q["summary"]), 20)
	if start != "":
		_label("시작하는 곳: %s\n맡는 곳: %s의 %s 의뢰 게시판" % [DataDB.display_name(start), DataDB.display_name(String(q.get("avail", {}).get("region", DataDB.region_of_node(start)))), RouteQueue.board_name(q)], 21)
		_way_label(start)
	var lock := RouteQueue.lock_reason(q)
	if lock != "":
		_label("✕ " + lock, 20, Color(0.6, 0.25, 0.1))
	_lore_note(qid, q)
	_label("소문은 한 번에 %d건까지 품을 수 있습니다. 내려놓은 소문은 %d일 뒤부터 다시 들을 수 있습니다." % [RouteQueue.max_rumor_active(), int(RouteQueue.quest_limits().get("rumor_drop_days", 10))], 19, Color(0.4, 0.3, 0.2))
	var br := _button_row()
	_btn(br, "지도에서 보기", func():
		close()
		track_on_map.emit(DataDB.node_of(start)), start == "")
	_btn(br, "소문 내려놓기", func():
		RouteQueue.drop_rumor(qid)
		refresh())


func _detail_offer(eid: String) -> void:
	var gs := GameState
	var d := EventSystem.definition(eid)
	var st := String(gs.events_state.get(eid, {}).get("status", ""))
	var node := EventSystem.offer_node(eid)
	_label(String(d.get("name", eid)), 28, Color(0.45, 0.2, 0.04))
	_label("새 제안 — 아직 맡지 않았습니다" if st == "offered" else "사양한 이야기 — 언제든 다시 들을 수 있습니다", 19, Color(0.4, 0.3, 0.2))
	_label(EventSystem.brief(eid), 20, Color(0.6, 0.25, 0.1) if EventSystem.has_battle(eid) else Color(0.2, 0.5, 0.2))
	var warn := EventSystem.brief_warning(eid)
	if warn != "":
		_label(warn, 19, Color(0.6, 0.25, 0.1))
	var stages: Array = d.get("stages", [])
	if not stages.is_empty():
		_label(String(stages[0].get("text", "")), 20)
	_lore_note(eid)
	_label("들을 수 있는 곳: %s" % DataDB.display_name(node), 21)
	_way_label(node)
	var br := _button_row()
	_btn(br, "지도에서 보기", func():
		close()
		track_on_map.emit(node), node == "")
