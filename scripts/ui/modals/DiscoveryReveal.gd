class_name DiscoveryReveal
extends Control
## 처음 발견했을 때만 크게 보여 주는 공통 연출: 그림 + 이름 + 얻은 것 (화첩·유산·유물 공용).
## 재방문·반복은 이 창 대신 작은 알림만 쓴다. 확인(또는 화면 클릭·Space·Enter)으로 닫는다.

var _on_close := Callable()
var _closing := false
var _shine := 0.0


func _draw() -> void:
	if _shine <= 0.0 or _shine >= 1.0:
		return
	var center := size * 0.5
	for i in 32:
		var axis := Vector2.from_angle(TAU * i / 32.0)
		var point := center + axis * (510.0 + _shine * (230.0 + (i % 3) * 55.0))
		var radius := (6.0 + i % 5) * sin(PI * _shine)
		var cross := axis.orthogonal() * radius
		draw_line(point - axis * radius * 2, point + axis * radius * 2, Assets.BRASS, 2.0, true)
		draw_line(point - cross, point + cross, Assets.BRASS, 2.0, true)


func _set_shine(progress: float) -> void:
	_shine = progress
	queue_redraw()


## kicker: 윗줄(예 "새 유산 발견"), lines: 얻은 것 줄들. tex 가 없으면 그림 없이 글만.
static func show_reveal(host, kicker: String, title: String, tex: Texture2D, lines: Array, on_close: Callable = Callable()) -> void:
	var r := DiscoveryReveal.new()
	r._on_close = func():
		if on_close.is_valid():
			on_close.call()
		host._pump_dialogue.call_deferred()  # 이 화면을 보는 동안 미뤄 둔 대화를 잇는다
	host.overlay.add_child(r)
	r._build(kicker, title, tex, lines)


## 발견 화면이 떠 있는가(그동안 대화도 안내도 위를 덮지 않는다)
static func open_in(host) -> bool:
	return host.overlay.get_children().any(func(c): return c is DiscoveryReveal and not c.is_queued_for_deletion())


static func first_texture(paths: Array) -> Texture2D:
	for p in paths:
		var t: Texture2D = Assets.tex(String(p))
		if t != null:
			return t
	return null


func _build(kicker: String, title: String, tex: Texture2D, lines: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.065, 0.12, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.show_behind_parent = true
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.85, 0.68, 0.35)))
	panel.custom_minimum_size.x = 1060
	panel.resized.connect(func(): panel.pivot_offset = panel.size * 0.5)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var k := Label.new()
	k.text = "◇　" + kicker + "　◇"
	var band := StyleBoxFlat.new()
	band.bg_color = Assets.INDIGO
	band.border_color = Assets.BRASS
	band.border_width_top = 2
	band.border_width_bottom = 2
	band.set_content_margin_all(8)
	k.add_theme_stylebox_override("normal", band)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.add_theme_font_size_override("font_size", 26)
	k.add_theme_color_override("font_color", Assets.BRASS)
	v.add_child(k)
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.custom_minimum_size.y = 420
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(pic)
		pic.modulate.a = 0.0
		create_tween().tween_property(pic, "modulate:a", 1.0, 0.38).set_delay(0.12)
		var id := tex.resource_path.get_file().get_basename()
		if tex.resource_path.begins_with("res://assets/codex/heritage/") and CodexEntries.PICTURE_CREDITS.has(id):
			var source := Label.new()
			source.text = CodexEntries.PICTURE_CREDITS[id]
			source.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			source.add_theme_font_size_override("font_size", 17)
			source.add_theme_color_override("font_color", Color("604b32"))
			v.add_child(source)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Assets.title(t, 44)
	t.add_theme_color_override("font_color", Assets.INDIGO)
	v.add_child(t)
	for ln in lines:
		var l := Label.new()
		l.text = String(ln)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 24)
		l.add_theme_color_override("font_color", Color(0.25, 0.15, 0.08))
		v.add_child(l)
	var ok := Button.new()
	ok.text = "확인"
	ok.custom_minimum_size = Vector2(240, 56)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.add_theme_font_size_override("font_size", 26)
	ok.pressed.connect(_close)
	v.add_child(ok)
	AudioManager.play_sfx("mg_ok")
	move_to_front()
	modulate.a = 0.0
	panel.scale = Vector2(0.94, 0.94)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.24)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_shine, 0.0, 1.0, 0.96)
	ok.grab_focus.call_deferred()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_close()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey):
		return
	get_viewport().set_input_as_handled()  # 떠 있는 동안 지도(M) 같은 전역 단축키가 뒤에서 먹지 않게
	if ev.pressed and not ev.echo and ev.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	var cb := _on_close
	queue_free()
	if cb.is_valid():
		cb.call()
