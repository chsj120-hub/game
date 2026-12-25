class_name OpeningSequence
extends Control
## 새 게임 오프닝 연출 (주인공마다 다른 프롤로그):
##   ① 각색 안내 → ② Flow 짧은 영상(있을 때) → ③ 삽화 3장 + 제목 카드·타자기 나레이션 → (이어서 NPC 대화) → ④ 첫 목표 경로 카드
## 데이터: 20_events.json 메인 이야기의 opening_prologue {era, place, name, flow, cards:[{illust, text}]}.
## 누르면 글이 한 번에 나오고, 한 번 더 누르면 다음 장. [건너뛰기]는 프롤로그 전체를 건너뛴다. 화면이 없는 환경(헤드리스)에서는 곧바로 끝난다.

signal advance
signal finished

const SCENE := Vector2(1920, 1080)
const DISCLAIMER := "이 이야기는 우리 역사와 설화에서 영감을 얻어 게임에 맞게 고쳐 쓴 것이며,\n새로 지어낸 이야기도 섞여 있습니다.\n\n인물과 사건, 시기와 장소는 실제와 다를 수 있습니다.\n[도감]과 [퀘스트 장부]의 글 끝에 붙은 〔각색〕·〔창작〕 안내를 보면\n어디까지가 전해 오는 이야기인지 확인할 수 있습니다."
## 삽화 프롤로그 없이 대화로 바로 시작하는 시나리오의 첫 줄
const DISCLAIMER_LINES := [
	{"who": "narration", "text": "이 이야기는 역사와 설화를 게임에 맞게 고쳐 쓴 것이며, 새로 지어낸 이야기도 섞여 있습니다."},
	{"who": "narration", "text": "[도감]과 [퀘스트 장부]의 글 끝에 붙은 〔각색〕·〔창작〕 안내에서 어디까지가 전해 오는 이야기인지 볼 수 있습니다."}]
const CHAR_SEC := 0.045  ## 타자기 한 글자 시간

var _stage: Control
var _pic: TextureRect
var _band: ColorRect
var _text: Label
var _era: Label
var _place: Label
var _hint: Label
var _typing := false
var _type_tw: Tween
var _skip := false
var _zoom_tw: Tween
var _running := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_pic = TextureRect.new()
	_pic.position = Vector2.ZERO
	_pic.size = SCENE
	_pic.pivot_offset = SCENE * 0.5
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_pic)
	_band = ColorRect.new()
	_band.position = Vector2(0, 760)
	_band.size = Vector2(SCENE.x, 320)
	_band.color = Color(0.04, 0.025, 0.015, 0.72)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_band)
	_text = Label.new()
	_text.position = Vector2(200, 800)
	_text.size = Vector2(1520, 220)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 38)
	_text.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	_text.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	_text.add_theme_constant_override("outline_size", 6)
	_text.add_theme_constant_override("line_spacing", 10)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_text)
	_era = _center_label(300, 36, Color(1.0, 0.86, 0.5))
	_place = _center_label(350, 84, Color.WHITE)
	_hint = Label.new()
	_hint.text = "▼"
	_hint.position = Vector2(1740, 990)
	_hint.add_theme_font_size_override("font_size", 34)
	_hint.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_hint)
	var skip := Button.new()
	skip.text = "건너뛰기 ▶▶"
	skip.position = Vector2(1660, 40)
	skip.size = Vector2(220, 60)
	skip.focus_mode = Control.FOCUS_NONE
	skip.pressed.connect(_on_skip)
	add_child(skip)
	hide()


func _center_label(y: float, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.position = Vector2(0, y)
	l.size = Vector2(SCENE.x, fs + 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate.a = 0.0
	_stage.add_child(l)
	return l


## 프롤로그 재생. 끝나면(또는 건너뛰면) cb 호출
func play(pro: Dictionary, cb: Callable) -> void:
	if DisplayServer.get_name() == "headless" or _running or not is_inside_tree():
		cb.call()
		return
	_running = true
	_skip = false
	show()
	move_to_front()
	await _run(pro)
	hide()
	_running = false
	cb.call()


func _run(pro: Dictionary) -> void:
	_stage.modulate.a = 0.0
	_pic.texture = null
	_pic.modulate.a = 0.0
	_band.hide()
	_hint.hide()
	for l in [_text, _era, _place]:
		l.modulate.a = 0.0
	await _disclaimer()
	var flow := String(pro.get("flow", ""))
	if not _skip and flow != "" and IntroView.cutscene([flow]):
		hide()
		await IntroView.current.finished
		show()
		move_to_front()
	var cards: Array = pro.get("cards", [])
	for i in cards.size():
		if _skip:
			break
		await _card(cards[i], pro if i == 0 else {})
	if _stage.modulate.a > 0.0:
		var tw := create_tween()
		tw.tween_property(_stage, "modulate:a", 0.0, 0.4)
		await tw.finished


func _disclaimer() -> void:
	_pic.modulate.a = 0.0
	_band.hide()
	_text.text = DISCLAIMER
	_text.position = Vector2(260, 360)
	_text.size = Vector2(1400, 400)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.visible_ratio = 1.0
	_text.modulate.a = 1.0
	_stage.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_stage, "modulate:a", 1.0, 0.6)
	await tw.finished
	await get_tree().create_timer(0.6).timeout
	if not _skip:
		_hint.show()
		await advance
		_hint.hide()
	var tw2 := create_tween()
	tw2.tween_property(_stage, "modulate:a", 0.0, 0.5)
	await tw2.finished
	_text.position = Vector2(200, 800)
	_text.size = Vector2(1520, 220)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _card(c: Dictionary, title: Dictionary) -> void:
	var tex: Texture2D = Assets.tex("res://assets/illust/%s.png" % String(c.get("illust", "")))
	_pic.texture = tex
	_pic.modulate.a = 1.0 if tex != null else 0.0
	_pic.scale = Vector2.ONE
	_band.show()
	_text.text = String(c.get("text", ""))
	_text.visible_ratio = 0.0
	_text.modulate.a = 1.0
	_era.modulate.a = 0.0
	_place.modulate.a = 0.0
	_hint.hide()
	_stage.modulate.a = 0.0
	if _zoom_tw and _zoom_tw.is_valid():
		_zoom_tw.kill()
	_zoom_tw = create_tween()
	_zoom_tw.tween_property(_pic, "scale", Vector2(1.07, 1.07), 16.0)
	var tw := create_tween()
	tw.tween_property(_stage, "modulate:a", 1.0, 0.6)
	await tw.finished
	if not title.is_empty():
		_era.text = String(title.get("era", ""))
		_place.text = "%s · %s" % [String(title.get("place", "")), String(title.get("name", ""))]
		var tt := create_tween()
		tt.tween_property(_era, "modulate:a", 1.0, 0.8)
		tt.parallel().tween_property(_place, "modulate:a", 1.0, 1.0)
		tt.tween_interval(3.2)
		tt.tween_property(_era, "modulate:a", 0.0, 0.8)
		tt.parallel().tween_property(_place, "modulate:a", 0.0, 0.8)
		await get_tree().create_timer(1.6).timeout
	if _skip:
		return
	_typing = true
	_type_tw = create_tween()
	_type_tw.tween_property(_text, "visible_ratio", 1.0, maxf(0.6, _text.text.length() * CHAR_SEC))
	_type_tw.finished.connect(func(): _typing = false)
	while _typing and not _skip:
		await get_tree().process_frame
	if _skip:
		return
	_hint.show()
	await advance
	_hint.hide()
	var out := create_tween()
	out.tween_property(_stage, "modulate:a", 0.0, 0.45)
	await out.finished


func _press() -> void:
	if _typing:  # 한 번 누르면 글이 한꺼번에
		if _type_tw and _type_tw.is_valid():
			_type_tw.kill()
		_text.visible_ratio = 1.0
		_typing = false
		return
	advance.emit()


func _on_skip() -> void:
	_skip = true
	_typing = false
	if _type_tw and _type_tw.is_valid():
		_type_tw.kill()
	advance.emit()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_press()


func _input(ev: InputEvent) -> void:
	if not visible or not (ev is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	if ev.pressed and not ev.echo:
		if ev.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_press()
		elif ev.keycode == KEY_ESCAPE:
			_on_skip()


## 첫 목표 카드: 지금 있는 곳에서 첫 목적지까지 길이 그려진다. 누르면 닫힘
func _pill(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(18)
	s.set_content_margin_all(12)
	s.border_color = Color(0.45, 0.25, 0.1)
	s.set_border_width_all(3)
	return s


func show_goal(from_name: String, to_name: String, note: String, cb: Callable, from_id: String = "", to_id: String = "") -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree() or _running:
		if cb.is_valid():
			cb.call()
		return
	_running = true
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.93, 0.87, 0.72)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var a := Vector2(520, 520)
	var b := Vector2(1400, 360)
	# 같은 권역이면 그 권역 지도를 깔고 실제 위치에 점을 찍는다
	var on_map := false
	if from_id != "" and to_id != "":
		var rg := String(DataDB.get_row(from_id).get("region", ""))
		var mt := String(DataDB.region_row(rg).get("map_texture", ""))
		if rg != "" and rg == String(DataDB.get_row(to_id).get("region", "")) and mt != "" and ResourceLoader.exists(mt):
			var mp := TextureRect.new()
			mp.texture = load(mt)
			mp.set_anchors_preset(Control.PRESET_FULL_RECT)
			mp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mp.stretch_mode = TextureRect.STRETCH_SCALE
			mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(mp)
			var shade := ColorRect.new()
			shade.set_anchors_preset(Control.PRESET_FULL_RECT)
			shade.color = Color(0.1, 0.06, 0.02, 0.28)
			shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(shade)
			a = DataDB.node_pos(from_id) * 0.5
			b = DataDB.node_pos(to_id) * 0.5
			on_map = true
	var line := Line2D.new()
	line.width = 8.0
	line.default_color = Color(0.7, 0.18, 0.1)
	line.points = PackedVector2Array([a, a])
	root.add_child(line)
	for p in [[a, from_name, Color(0.25, 0.4, 0.2)], [b, to_name, Color(0.7, 0.18, 0.1)]]:
		var dot := ColorRect.new()
		dot.color = p[2]
		dot.size = Vector2(36, 36)
		dot.position = (p[0] as Vector2) - Vector2(18, 18)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(dot)
		var l := Label.new()
		l.text = String(p[1])
		l.position = (p[0] as Vector2) + Vector2(-160, 28)
		l.size = Vector2(320, 60)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 40)
		l.add_theme_color_override("font_color", Color(0.2, 0.1, 0.04))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if on_map:
			l.add_theme_stylebox_override("normal", _pill(Color(0.96, 0.9, 0.74, 0.92)))
			l.size = Vector2(320, 60)
		root.add_child(l)
	var head := Label.new()
	head.text = "【첫 목표】"
	head.position = Vector2(0, 120)
	head.size = Vector2(SCENE.x, 90)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 68)
	head.add_theme_color_override("font_color", Color(0.45, 0.12, 0.06))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on_map:
		head.add_theme_color_override("font_outline_color", Color(1, 0.96, 0.84))
		head.add_theme_constant_override("outline_size", 14)
		head.position = Vector2(50, 30)
		head.size = Vector2(700, 90)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.add_theme_font_size_override("font_size", 60)
	root.add_child(head)
	var nt := Label.new()
	nt.text = note
	nt.position = Vector2(260, 700)
	nt.size = Vector2(1400, 220)
	nt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nt.add_theme_font_size_override("font_size", 36)
	nt.add_theme_color_override("font_color", Color(0.2, 0.1, 0.04))
	nt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on_map:
		var pn := Panel.new()
		pn.add_theme_stylebox_override("panel", _pill(Color(0.96, 0.9, 0.74, 0.93)))
		pn.position = Vector2(1250, 380)
		pn.size = Vector2(620, 330)
		pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nt.set_anchors_preset(Control.PRESET_FULL_RECT)
		nt.offset_left = 20
		nt.offset_top = 16
		nt.offset_right = -20
		nt.offset_bottom = -16
		nt.add_theme_font_size_override("font_size", 34)
		nt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pn.add_child(nt)
		root.add_child(pn)
	else:
		root.add_child(nt)
	add_child(root)
	_stage.hide()
	show()
	move_to_front()
	_skip = false
	root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.5)
	tw.tween_method(func(t: float): line.points = PackedVector2Array([a, a.lerp(b, t)]), 0.0, 1.0, 1.8)
	await tw.finished
	await get_tree().create_timer(0.5).timeout
	if not _skip:
		await advance
	var out := create_tween()
	out.tween_property(root, "modulate:a", 0.0, 0.4)
	await out.finished
	root.queue_free()
	_stage.show()
	hide()
	_running = false
	if cb.is_valid():
		cb.call()
