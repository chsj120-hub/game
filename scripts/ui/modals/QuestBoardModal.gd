class_name QuestBoardModal
extends Control
## 의뢰 게시판 창: 관아·주막·장터에 붙은 반복 청부와 퀘스트 의뢰를 목록으로 보고,
## 오른쪽 상세에서 조건·보상을 확인한 뒤 [수락]한다. 수락은 반드시 이 확인을 거친다.

var fac: String = ""
var sel_key: String = ""
var info_lbl: Label
var list_box: VBoxContainer
var detail_box: VBoxContainer
var title_lbl: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(424, 24)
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


func open_board(facility: String) -> void:
	fac = facility
	sel_key = ""
	refresh()
	show()
	move_to_front()


func close() -> void:
	hide()


func _entries() -> Array:
	var out := []
	for c in SideSystems.board_commissions_for(fac):
		var cid := String(c.get("id", ""))
		var sub := ""
		if not bool(c.get("accepted", false)):
			sub = "반복 청부 · %d냥" % int(c.get("money", 0))
		elif SideSystems.can_complete_commission(c):
			sub = "★ 완료 보고 가능"
		elif not SideSystems.commission_here(c):
			sub = "수락함 · %s" % ("%s까지 나르는 중" % DataDB.display_name(String(c.get("target_id", ""))) if SideSystems.is_haul(c) else "%s에서 보고" % DataDB.display_name(String(c.get("region", ""))))
		else:
			sub = "수락함 · 진행 중"
		out.append({"key": "c:" + cid, "kind": "commission", "id": cid, "section": "반복 청부",
			"title": "[%s] %s" % [String(c.get("kind_name", "청부")), String(c.get("title", ""))], "sub": sub})
	for q in RouteQueue.board_quests(GameState.current_node, fac):
		var qid := String(q.get("id", ""))
		var qr: Array = q.get("route", [])
		out.append({"key": "q:" + qid, "kind": "quest", "id": qid, "section": "의뢰",
			"title": "[%d등급] %s%s" % [int(q.get("tier", 1)), String(q.get("name", qid)), " ★추천" if RouteQueue.is_hero_recommended(q) else ""],
			"sub": ("들은 소문 · " if bool(q.get("avail", {}).get("rumor_required", false)) else "") + "출발: " + (DataDB.display_name(String(qr[0])) if not qr.is_empty() else "-"), "q": q})
	return out


func refresh() -> void:
	title_lbl.text = "%s 의뢰 게시판" % FacilitySystem.NAMES.get(fac, fac)
	var cnt := RouteQueue.active_counts(GameState.current_region)
	info_lbl.text = "진행 중 퀘스트: 이 권역 %d/%d · 전국 %d/%d — 한도가 차면 새 의뢰를 맡을 수 없습니다. 주인공 성향에 맞는 의뢰는 보상 +15%%." % [
		int(cnt["region"]), int(cnt["max_region"]), int(cnt["global"]), int(cnt["max_global"])]
	for c in list_box.get_children():
		c.queue_free()
	var entries := _entries()
	var keys := entries.map(func(e): return String(e["key"]))
	if sel_key == "" or not (sel_key in keys):
		sel_key = String(keys[0]) if not keys.is_empty() else ""
	var last := ""
	for e in entries:
		if String(e["section"]) != last:
			last = String(e["section"])
			var h := Label.new()
			h.text = "▣ " + last
			h.add_theme_font_size_override("font_size", 22)
			h.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
			list_box.add_child(h)
		var b := Button.new()
		b.text = "%s\n    %s" % [e["title"], e["sub"]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 58)
		b.clip_text = true
		if String(e["key"]) == sel_key:
			b.modulate = Color(1.15, 1.05, 0.7)
		var k := String(e["key"])
		b.pressed.connect(func():
			sel_key = k
			AudioManager.play_sfx("page_turn")
			refresh())
		list_box.add_child(b)
	if entries.is_empty():
		var l := Label.new()
		l.text = "지금 게시판에 올라온 의뢰가 없습니다.\n다른 고을의 게시판이나 마을 사람들에게 일거리를 물어보세요."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 20)
		list_box.add_child(l)
	_build_detail(entries)


func _label(text: String, size: int = 20, color: Color = Color(0.2, 0.12, 0.05)) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	detail_box.add_child(l)


func _button(text: String, cb: Callable, disabled: bool = false) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.custom_minimum_size = Vector2(240, 46)
	b.pressed.connect(cb)
	detail_box.add_child(b)


func _build_detail(entries: Array) -> void:
	for c in detail_box.get_children():
		c.queue_free()
	var e := {}
	for x in entries:
		if String(x["key"]) == sel_key:
			e = x
	if e.is_empty():
		_label("왼쪽 목록에서 의뢰를 고르면 조건과 보상이 나옵니다.")
		return
	if String(e["kind"]) == "commission":
		_detail_commission(String(e["id"]))
	else:
		_detail_quest(e["q"])


func _detail_commission(cid: String) -> void:
	var c := {}
	for x in GameState.board_commissions:
		if String(x.get("id", "")) == cid:
			c = x
	if c.is_empty():
		return
	var need := int(c.get("need", 1))
	var is_kill := String(c.get("kind", "")) in ["hunt_bounty", "escort_patrol"]
	var prog := int(c.get("progress", 0)) if is_kill else GameState.count(String(c.get("target_id", "")))
	_label("[%s] %s" % [String(c.get("kind_name", "청부")), String(c.get("title", ""))], 28, Color(0.45, 0.2, 0.04))
	_label("반복해서 올라오는 청부입니다." + (" · ★주인공 성향 특화(+15%)" if String(c.get("hero_bonus_class", "")) == GameState.class_id else ""), 19, Color(0.4, 0.3, 0.2))
	_label(String(c.get("desc", "")), 21)
	var haul := SideSystems.is_haul(c)
	_label("보상: %d냥 · 명성 %d · 남은 날 %d일 · %s" % [int(c.get("money", 0)), int(c.get("rep", 0)), int(c.get("expire", 0)) - GameState.day(),
		"짐 넘길 곳: %s" % DataDB.display_name(String(c.get("target_id", ""))) if haul else "보고할 곳: %s 게시판" % DataDB.display_name(String(c.get("region", "")))], 21)
	if haul:
		_label("맡은 짐 무게: %d · 지금 짐 %.1f / %.0f" % [int(c.get("load_weight", 0)), GameState.carry_weight(), GameState.carry_capacity()], 20)
	elif not is_kill:
		_label("납품: %s ×%d (보유 %d)" % [DataDB.display_name(String(c.get("target_id", ""))), need, prog], 20)
	else:
		_label("진행: %d / %d" % [mini(prog, need), need], 20)
	if not bool(c.get("accepted", false)):
		_button("이 청부를 수락한다", func():
			var err := SideSystems.accept_commission(cid)
			if err != "":
				GameState.note(err)
			refresh())
	elif SideSystems.can_complete_commission(c):
		_button("완료 보고 · 보상 받기", func():
			SideSystems.complete_commission(cid)
			refresh())
	elif haul:
		_label("짐을 나르는 중입니다. %s에 닿으면 바로 삯을 받습니다. 기한이 지나면 화주가 짐을 도로 찾아갑니다." % DataDB.display_name(String(c.get("target_id", ""))), 20, Color(0.4, 0.3, 0.2))
	elif not SideSystems.commission_here(c):
		_label("이 청부는 %s의 게시판에서만 보고할 수 있습니다." % DataDB.display_name(String(c.get("region", ""))), 20, Color(0.4, 0.3, 0.2))
	else:
		_label("이미 수락했습니다. 조건을 채운 뒤 이곳에서 완료 보고하세요.", 20, Color(0.4, 0.3, 0.2))


func _detail_quest(q: Dictionary) -> void:
	var route: Array = q.get("route", [])
	_label(String(q.get("name", "")), 28, Color(0.45, 0.2, 0.04))
	_label("%d등급 · 필요 Rank %d%s" % [int(q.get("tier", 1)), int(q.get("min_rank", 1)), " · ★주인공 성향 추천(+15%)" if RouteQueue.is_hero_recommended(q) else ""], 19, Color(0.4, 0.3, 0.2))
	var summ := String(q.get("summary", DataDB.get_row(String(q.get("id", ""))).get("summary", "")))
	if summ != "":
		_label(summ, 21)
	_label("— 가야 할 길 —", 21, Color(0.45, 0.2, 0.04))
	_label(RouteQueue.describe(route), 20)
	var rt := QuestJournalModal.reward_text(q.get("reward", {}))
	if rt != "":
		_label("보상: " + rt, 21)
	var lock := RouteQueue.lock_reason(q)
	if lock != "":
		_label("✕ 지금은 맡을 수 없음: " + lock, 20, Color(0.65, 0.2, 0.1))
	_button("이 의뢰를 수락한다", func():
		RouteQueue.start_quest(q)
		refresh(), lock != "")
