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
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.9, 0.74, 0.97)
	sb.border_color = Color(0.45, 0.28, 0.1)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	panel.z_index = 200
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var kind := String(rep.get("kind", ""))
	var title := Label.new()
	title.text = "%s 결과" % String(TITLES.get(kind, "행동"))
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.35, 0.18, 0.04))
	box.add_child(title)
	var items: Array = rep.get("items", [])
	if not items.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var counts := {}
		for id in items:
			counts[String(id)] = int(counts.get(String(id), 0)) + 1
		for id in counts.keys():
			var cell := VBoxContainer.new()
			var tr := TextureRect.new()
			tr.texture = Assets.item_icon(String(id))
			tr.custom_minimum_size = Vector2(72, 72)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			cell.add_child(tr)
			var nm := Label.new()
			nm.text = "%s ×%d" % [DataDB.display_name(String(id)), int(counts[id])]
			nm.add_theme_font_size_override("font_size", 20)
			nm.add_theme_color_override("font_color", Color(0.2, 0.1, 0.03))
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(nm)
			row.add_child(cell)
			# 아이콘이 위로 톡 튀어 오르는 효과
			var tw := tr.create_tween()
			tw.tween_property(tr, "position:y", -10.0, 0.18).as_relative()
			tw.tween_property(tr, "position:y", 10.0, 0.18).as_relative()
		box.add_child(row)
	for ln in rep.get("lines", []):
		var l := Label.new()
		l.text = String(ln)
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_color_override("font_color", Color(0.2, 0.1, 0.03))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(560, 0)
		box.add_child(l)
	var cost := Label.new()
	cost.text = "⏱ %s 경과 · 피로 +%d" % [fmt_minutes(int(rep.get("minutes", 0))), int(round(float(rep.get("fatigue", 0.0))))]
	cost.add_theme_font_size_override("font_size", 22)
	cost.add_theme_color_override("font_color", Color(0.55, 0.15, 0.1))
	box.add_child(cost)
	host.add_child(panel)
	panel.position = Vector2(660, 150)
	panel.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			panel.queue_free())
	var tw2 := panel.create_tween()
	tw2.tween_interval(3.6)
	tw2.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw2.tween_callback(panel.queue_free)
