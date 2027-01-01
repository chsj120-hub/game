class_name FieldReport
extends RefCounted
## 길 위 행동(탐색·채집·사냥) 결과 팝업: 얻은 물건 아이콘 + 한두 줄 설명 + 경과 시간·피로.
## 기록창에만 글이 쌓이던 것을 눈에 띄게 보여 준다. 몇 초 뒤 저절로 사라지고, 누르면 바로 닫힌다.

const TITLES := {"search": "탐색", "gather": "채집", "hunt": "사냥"}


static func fmt_minutes(m: int) -> String:
	var h := m / 60
	var r := m % 60
	if h > 0 and r > 0:
		return "%d시간 %d분" % [h, r]
	return "%d시간" % h if h > 0 else "%d분" % r


## host 는 Main 의 overlay(도시 화면·창과 같은 층). Main 에 바로 붙이면 도시 화면 뒤에 가려진다
static func show(host: Node, rep: Dictionary) -> void:
	if rep.is_empty():
		return
	var old := host.get_node_or_null("FieldReportPopup")
	if old:
		host.remove_child(old)  # 이름을 바로 비워 준다(다음 팝업이 같은 이름을 쓴다)
		old.queue_free()
	var panel := PanelContainer.new()
	panel.name = "FieldReportPopup"
	panel.add_theme_stylebox_override("panel", Assets.panel_style("window", Assets.PAPER, Assets.BRASS))
	panel.z_index = 200
	panel.custom_minimum_size = Vector2(640, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var kind := String(rep.get("kind", ""))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var mark := TextureRect.new()
	mark.texture = Assets.act_icon(kind if TITLES.has(kind) else "search")
	mark.custom_minimum_size = Vector2(42, 42)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(mark)
	var title := Label.new()
	title.text = "%s 결과" % String(TITLES.get(kind, "행동"))
	UiKit.bold(title, 30)
	head.add_child(title)
	box.add_child(head)
	UiKit.window_head(head, title)
	var items: Array = rep.get("items", [])
	if not items.is_empty():
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 14)
		var counts := {}
		for id in items:
			counts[String(id)] = int(counts.get(String(id), 0)) + 1
		for id in counts.keys():
			var slot := PanelContainer.new()
			slot.add_theme_stylebox_override("panel", UiKit.slot())
			var cell := VBoxContainer.new()
			slot.add_child(cell)
			var tr := TextureRect.new()
			tr.texture = Assets.item_icon(String(id))
			tr.custom_minimum_size = Vector2(120, 84)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			cell.add_child(tr)
			var nm := Label.new()
			nm.text = "%s ×%d" % [DataDB.display_name(String(id)), int(counts[id])]
			UiKit.bold(nm, 21)
			nm.add_theme_color_override("font_color", UiKit.INK)
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(nm)
			row.add_child(slot)
			# 아이콘이 위로 톡 튀어 오르는 효과
			var tw := tr.create_tween()
			tw.tween_property(tr, "position:y", -10.0, 0.18).as_relative()
			tw.tween_property(tr, "position:y", 10.0, 0.18).as_relative()
		box.add_child(row)
	for ln in rep.get("lines", []):
		var l := Label.new()
		l.text = String(ln)
		l.add_theme_font_size_override("font_size", 23)
		l.add_theme_color_override("font_color", UiKit.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(560, 0)
		box.add_child(l)
	var cost := Label.new()
	cost.text = "%s 지남 · 피로 +%d" % [fmt_minutes(int(rep.get("minutes", 0))), int(round(float(rep.get("fatigue", 0.0))))]
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cost.add_theme_font_size_override("font_size", 21)
	cost.add_theme_color_override("font_color", UiKit.RED)
	box.add_child(cost)
	host.add_child(panel)
	panel.reset_size()
	panel.position = Vector2((1920.0 - panel.size.x) / 2.0, 170)
	panel.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			panel.queue_free())
	var tw2 := panel.create_tween()
	tw2.tween_interval(3.6)
	tw2.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw2.tween_callback(panel.queue_free)
