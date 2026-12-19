class_name DiscoveryReveal
extends Control
## 처음 발견했을 때만 크게 보여 주는 공통 연출: 그림 + 이름 + 얻은 것 (화첩·유산·유물 공용).
## 재방문·반복은 이 창 대신 작은 알림만 쓴다. 확인(또는 화면 클릭·Space·Enter)으로 닫는다.

var _on_close := Callable()
var _closing := false


## kicker: 윗줄(예 "새 유산 발견"), lines: 얻은 것 줄들. tex 가 없으면 그림 없이 글만.
static func show_reveal(host, kicker: String, title: String, tex: Texture2D, lines: Array, on_close: Callable = Callable()) -> void:
	var r := DiscoveryReveal.new()
	r._on_close = on_close
	host.overlay.add_child(r)
	r._build(kicker, title, tex, lines)


static func first_texture(paths: Array) -> Texture2D:
	for p in paths:
		var t: Texture2D = Assets.tex(String(p))
		if t != null:
			return t
	return null


func _build(kicker: String, title: String, tex: Texture2D, lines: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.01, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.85, 0.68, 0.35)))
	var h := 330 + (460 if tex != null else 0) + 40 * lines.size()
	panel.size = Vector2(1060, minf(float(h), 1040.0))
	panel.position = Vector2(430, (1080.0 - panel.size.y) * 0.5)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var k := Label.new()
	k.text = "✦ " + kicker + " ✦"
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.add_theme_font_size_override("font_size", 26)
	k.add_theme_color_override("font_color", Color(0.7, 0.4, 0.08))
	v.add_child(k)
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.custom_minimum_size = Vector2(980, 440)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(pic)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Assets.title(t, 44)
	t.add_theme_color_override("font_color", Color(0.42, 0.18, 0.04))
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
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.92, 0.92)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.45)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ok.grab_focus.call_deferred()


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	var cb := _on_close
	queue_free()
	if cb.is_valid():
		cb.call()
