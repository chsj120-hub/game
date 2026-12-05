class_name CodexQuestModal
extends Control
## 도감 앨범 + 퀘스트 장부 모달 (지도 목적지 추적 핀 연동).

signal track_on_map(node_id: String)
signal start_instance_requested(inst_id: String, qid: String)

var mode: String = "codex"   ## codex | quest
var sub_tab: String = "역사"
var title_lbl: Label
var info_lbl: Label
var tabs_row: HBoxContainer
var body_box: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(240, 24)
	panel.size = Vector2(1440, 676)
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	title_lbl = Label.new()
	Assets.title(title_lbl, 32)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	head.add_child(title_lbl)
	var close_b := Button.new()
	close_b.text = "닫기 ✕"
	close_b.custom_minimum_size = Vector2(110, 40)
	close_b.pressed.connect(close)
	head.add_child(close_b)

	tabs_row = HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 8)
	v.add_child(tabs_row)

	info_lbl = Label.new()
	info_lbl.add_theme_font_size_override("font_size", 16)
	v.add_child(info_lbl)

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(1340, 470)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	body_box = VBoxContainer.new()
	body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.add_theme_constant_override("separation", 8)
	sc.add_child(body_box)
	hide()


func open_codex(initial_tab: String = "역사") -> void:
	mode = "codex"
	sub_tab = initial_tab
	refresh()
	show()
	move_to_front()


func open_quests(initial_tab: String = "active") -> void:
	mode = "quest"
	sub_tab = initial_tab
	refresh()
	show()
	move_to_front()


func close() -> void:
	hide()


func _set_tab(t: String) -> void:
	sub_tab = t
	AudioManager.play_sfx("page_turn")
	refresh()


func refresh() -> void:
	for c in tabs_row.get_children():
		c.queue_free()
	for c in body_box.get_children():
		c.queue_free()
	if mode == "codex":
		title_lbl.text = "팔도 도감 · 유산 앨범"
		for t in ["역사", "설화", "창작", "물산", "도별 현황"]:
			var b := Button.new()
			b.text = t
			b.custom_minimum_size = Vector2(140, 38)
			if t == sub_tab:
				b.modulate = Color(1.2, 1.05, 0.7)
			b.pressed.connect(_set_tab.bind(t))
			tabs_row.add_child(b)
		_build_codex()
	else:
		title_lbl.text = "여정 퀘스트 장부"
		for pair in [["active", "진행 중 (%d)" % GameState.active_quests.size()], ["avail", "수락 가능"], ["done", "완료 (%d)" % GameState.completed_quests.size()]]:
			var b := Button.new()
			b.text = pair[1]
			b.custom_minimum_size = Vector2(180, 38)
			if pair[0] == sub_tab:
				b.modulate = Color(1.2, 1.05, 0.7)
			b.pressed.connect(_set_tab.bind(pair[0]))
			tabs_row.add_child(b)
		_build_quests()


func _build_codex() -> void:
	var gs := GameState
	var total_h := DataDB.heritage_list().size()
	info_lbl.text = "도감 등록 %d건 · 유산 답사 %d/%d · 화첩 %d장 · 탁본 %d/22첩 · 은닉지 %d곳" % [
		gs.codex.size(), gs.heritage_state.size(), total_h, SideSystems.hwacheop_count(), SideSystems.takbon_count(), gs.discovered.size()
	]
	if sub_tab == "도별 현황":
		for p in DataDB.overview.get("provinces", []):
			var lv := int(gs.town_dev.get(String(p["capital"]), 0))
			_add_card("【%s】 도 명성 %d · 감영 발전 %d/5 (다음 요건 %d)" % [
				p["name"], int(gs.province_rep.get(p["id"], 0)), lv, Balance.standing_required(p, mini(lv + 1, 5))
			])
		return
	var ids := gs.codex.keys().filter(func(k): return gs.codex[k]["cat"] == sub_tab)
	for id in ids:
		var sid := String(id)
		var r := DataDB.get_row(sid)
		if sub_tab == "물산":
			_add_card("%s (%d등급) — %s: %s" % [r.get("name", sid), int(r.get("tier", 1)), r.get("real_name", ""), r.get("desc", "")], Assets.any_icon(sid))
		else:
			var pd: Dictionary = r.get("public_data", {})
			var src := "\n출처: %s (%s) %s" % [pd.get("provider", ""), pd.get("license", ""), pd.get("source_url", "")] if not pd.is_empty() else ""
			_add_card("%s%s" % [r.get("name", sid), src], Assets.any_icon(sid))
	if ids.is_empty():
		_add_card("아직 [%s] 항목이 등록되지 않았습니다. 답사·동료·특산물을 모아 채워 보세요." % sub_tab)


func _build_quests() -> void:
	var gs := GameState
	info_lbl.text = "진행 중 %d건 · 완료 %d건 — 목적지를 눌러 지도에 바로 표시할 수 있습니다." % [gs.active_quests.size(), gs.completed_quests.size()]
	if sub_tab == "active":
		if gs.active_quests.is_empty():
			_add_card("현재 진행 중인 퀘스트가 없습니다. [수락 가능] 탭에서 새 의뢰를 살펴보세요.")
			return
		for qid in gs.active_quests.keys():
			var q: Dictionary = gs.active_quests[qid]
			var tgt := RouteQueue.current_target(String(qid))
			var tgt_node := DataDB.node_of(tgt)
			var p := _add_card_row("[%d등급] %s\n다음 목적지: %s" % [int(q.get("tier", 1)), q["name"], DataDB.display_name(tgt)], Assets.ui_icon("quest"))
			var map_b := Button.new()
			map_b.text = "지도에서 보기"
			map_b.pressed.connect(func():
				close()
				track_on_map.emit(tgt_node))
			p.add_child(map_b)
			if q.get("ready", false):
				var here := tgt_node == gs.current_node
				var fb := Button.new()
				fb.text = "⚔ 결전 시작"
				fb.disabled = not here
				fb.pressed.connect(func():
					close()
					start_instance_requested.emit(String(q["reward"]["instance"]), String(qid)))
				p.add_child(fb)
			else:
				var ab := Button.new()
				ab.text = "포기"
				ab.pressed.connect(func():
					RouteQueue.fail_quest(String(qid))
					refresh())
				p.add_child(ab)
	elif sub_tab == "avail":
		var avail := RouteQueue.available_quests()
		var cnt := 0
		for q2 in avail:
			if gs.active_quests.has(q2["id"]) or q2["id"] in gs.completed_quests:
				continue
			cnt += 1
			var lock := RouteQueue.lock_reason(q2)
			var p := _add_card_row("[%d등급] %s\n동선: %s%s" % [int(q2["tier"]), q2["name"], RouteQueue.describe(q2["route"]), "" if lock == "" else "\n✕ " + lock], Assets.ui_icon("quest"))
			var acc := Button.new()
			acc.text = "수락"
			acc.disabled = lock != ""
			acc.pressed.connect(func():
				RouteQueue.start_quest(q2)
				sub_tab = "active"
				refresh())
			p.add_child(acc)
		if cnt == 0:
			_add_card("현재 권역·신분에서 수락 가능한 퀘스트가 없습니다.")
	else:
		for qid in gs.completed_quests:
			_add_card("✔ " + DataDB.display_name(String(qid)))


func _add_card(text: String, icon: Texture2D = null) -> void:
	_add_card_row(text, icon)


func _add_card_row(text: String, icon: Texture2D = null) -> HBoxContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.89, 0.92)
	sb.border_color = Color(0.55, 0.4, 0.22, 0.5)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	if icon:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.custom_minimum_size = Vector2(44, 44)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 15)
	h.add_child(l)
	body_box.add_child(p)
	return h
