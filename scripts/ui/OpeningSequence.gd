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
const CARD_BOX := Rect2(40, 780, 1840, 290)     ## 삽화 아래 글 상자(대화창과 같은 자리)
const NOTE_BOX := Rect2(260, 280, 1400, 560)    ## 각색 안내

var _stage: Control
var _pic: TextureRect
var _band: Panel
var _text: Label
var _head: Control            ## 왼쪽 위 쪽빛 천: 곳·이름과 때
var _head_text := ["", ""]
var _hint: Label
var _typing := false
var _type_tw: Tween
var _skip := false
var _zoom_tw: Tween
var _running := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_paper())  # 장면이 바뀔 때도 까만 화면 대신 한지가 보인다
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
	_band = Panel.new()  # 대화창과 같은 쪽빛 테두리 한지
	_band.add_theme_stylebox_override("panel", _frame())
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_band)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if Assets.font_text:
		_text.add_theme_font_override("font", Assets.font_text)
	_text.add_theme_font_size_override("font_size", 36)
	_text.add_theme_color_override("font_color", UiKit.INK)
	_text.add_theme_constant_override("line_spacing", 10)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_text)
	_place_text(CARD_BOX)
	_head = Control.new()
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.draw.connect(func(): UiKit.draw_head(_head, _head_text[0], _head_text[1]))
	_head.modulate.a = 0.0
	_stage.add_child(_head)
	_hint = Label.new()
	_hint.text = "▼ 클릭 · Space"
	_hint.add_theme_font_size_override("font_size", 23)
	_hint.add_theme_color_override("font_color", Assets.INDIGO)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_hint)
	var skip := Button.new()
	skip.text = "건너뛰기 ▶▶"
	skip.position = Vector2(SCENE.x - 250, 24)
	UiKit.skin(skip, "plate", [14, 14, 14, 14], [26, 10, 26, 10])
	UiKit.ink(skip, UiKit.CREAM, true)
	skip.focus_mode = Control.FOCUS_NONE
	skip.pressed.connect(_on_skip)
	add_child(skip)
	hide()


func _paper() -> TextureRect:
	var p := TextureRect.new()
	p.texture = UiKit.tex("map_paper")
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_SCALE
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _frame() -> StyleBox:
	var s: StyleBox = Assets.frame_style("scroll_box", 52, 40, 30)
	return s if s != null else Assets.panel_style("dialogue", Assets.PAPER, Assets.BRASS)


## 글 상자를 놓고 글과 [클릭] 표시를 그 안에 맞춘다
func _place_text(r: Rect2) -> void:
	_band.position = r.position
	_band.size = r.size
	_text.position = r.position + Vector2(70, 26)
	_text.size = r.size - Vector2(140, 66)
	if _hint != null:
		_hint.position = r.end - Vector2(240, 58)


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
	_text.modulate.a = 0.0
	_head.modulate.a = 0.0
	await _disclaimer()
	var flow := String(pro.get("flow", ""))
	var held: Texture2D = null
	if not _skip and flow != "" and IntroView.cutscene([flow]):
		hide()
		await IntroView.current.finished
		held = IntroView.current.last_frame
		IntroView.current.last_frame = null
		show()
		move_to_front()
	var cards: Array = pro.get("cards", [])
	for i in cards.size():
		if _skip:
			break
		await _card(cards[i], pro if i == 0 else {}, held if i == 0 else null)
	if _stage.modulate.a > 0.0:
		var tw := create_tween()
		tw.tween_property(_stage, "modulate:a", 0.0, 0.4)
		await tw.finished


func _disclaimer() -> void:
	_pic.modulate.a = 0.0
	_set_head("길을 나서기 전에", "")
	_head.modulate.a = 1.0
	_place_text(NOTE_BOX)
	_band.show()
	_text.text = DISCLAIMER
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
	_head.modulate.a = 0.0
	_text.text = ""  # 긴 안내 글이 남아 있으면 글 칸이 그 높이 아래로 줄지 않는다
	_place_text(CARD_BOX)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _set_head(title: String, sub: String) -> void:
	_head_text = [title, sub]
	_head.queue_redraw()


## held = 바로 앞 영상의 마지막 장면. 있으면 그 장면이 그림으로 겹치며 바뀐다(영상은 그림과 같은 자세로 끝나게 만들어 둔다)
func _card(c: Dictionary, title: Dictionary, held: Texture2D = null) -> void:
	var tex: Texture2D = Assets.tex("res://assets/illust/%s.png" % String(c.get("illust", "")))
	_pic.texture = tex
	_pic.modulate.a = 1.0 if tex != null else 0.0
	_pic.scale = Vector2.ONE
	_band.show()
	_text.text = String(c.get("text", ""))
	_text.visible_ratio = 0.0
	_text.modulate.a = 1.0
	_head.modulate.a = 0.0
	_hint.hide()
	_stage.modulate.a = 0.0
	if _zoom_tw and _zoom_tw.is_valid():
		_zoom_tw.kill()
	_zoom_tw = create_tween()
	_zoom_tw.tween_property(_pic, "scale", Vector2(1.07, 1.07), 16.0)
	var tw := create_tween()
	if held != null and tex != null:
		var over := TextureRect.new()
		over.texture = held
		over.set_anchors_preset(Control.PRESET_FULL_RECT)
		over.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		over.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic.add_child(over)
		_stage.modulate.a = 1.0
		_band.modulate.a = 0.0
		tw.tween_property(over, "modulate:a", 0.0, 0.9)
		tw.parallel().tween_property(_band, "modulate:a", 1.0, 0.5).set_delay(0.5)
		await tw.finished
		over.queue_free()
	else:
		tw.tween_property(_stage, "modulate:a", 1.0, 0.6)
		await tw.finished
	if not title.is_empty():
		_set_head("%s · %s" % [String(title.get("place", "")), String(title.get("name", ""))], String(title.get("era", "")))
		create_tween().tween_property(_head, "modulate:a", 1.0, 0.9)  # 첫 장이 끝날 때까지 걸려 있다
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
func show_goal(from_name: String, to_name: String, note: String, cb: Callable, from_id: String = "", to_id: String = "") -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree() or _running:
		if cb.is_valid():
			cb.call()
		return
	_running = true
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_paper())
	var a := Vector2(360, 640)
	var b := Vector2(960, 420)
	# 같은 권역이면 그 고장의 한지 지도를 깔고, 두 고을이 왼쪽에 알맞게 들어오도록 키운다
	if from_id != "" and to_id != "":
		var rg := String(DataDB.get_row(from_id).get("region", ""))
		var tex := Assets.tex(Assets.hanji_path(rg)) if rg != "" else null
		if tex != null and rg == String(DataDB.get_row(to_id).get("region", "")):
			var pa := DataDB.node_pos(from_id) * 0.5
			var pb := DataDB.node_pos(to_id) * 0.5
			var k := clampf(minf(620.0 / maxf(1.0, absf(pa.x - pb.x)), 420.0 / maxf(1.0, absf(pa.y - pb.y))), 1.0, 2.6)
			var at := Vector2(660, 600) - (pa + pb) * 0.5 * k
			at = at.clamp(SCENE * (1.0 - k), Vector2.ZERO)
			var sheet := MapSheet.new()
			sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
			sheet.show_behind_parent = false
			sheet.lay(tex, Rect2(at, SCENE * k), null, Vector2.ONE)
			root.add_child(sheet)
			a = pa * k + at
			b = pb * k + at
	var line := Line2D.new()
	line.width = 7.0
	line.default_color = MapModal.INJU
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.points = PackedVector2Array([a, a])
	root.add_child(line)
	for p in [[a, from_name, from_id, a.y <= b.y], [b, to_name, to_id, b.y < a.y]]:  # 위쪽 고을은 이름을 위에, 아래쪽은 아래에(겹치지 않게)
		var mark := TextureRect.new()
		mark.texture = Assets.round_marker(String(DataDB.get_row(String(p[2])).get("type", "town")))
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.size = Vector2(76, 76)
		mark.position = (p[0] as Vector2) - Vector2(38, 38)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(mark)
		var l := Label.new()
		l.text = String(p[1])
		l.add_theme_stylebox_override("normal", UiKit.plate())
		UiKit.bold(l, 32)
		l.add_theme_color_override("font_color", UiKit.CREAM)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(l)
		var sz := l.get_minimum_size()
		l.size = sz
		l.position = (p[0] as Vector2) + Vector2(-sz.x / 2.0, -50.0 - sz.y if p[3] else 50.0)
		l.position.x = maxf(20.0, l.position.x)
	var head := Control.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.draw.connect(func(): UiKit.draw_head(head, "첫 목표", "%s → %s" % [from_name, to_name]))
	root.add_child(head)
	var pn := PanelContainer.new()
	pn.add_theme_stylebox_override("panel", _frame())
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pn.position = Vector2(1240, 380)
	pn.custom_minimum_size = Vector2(620, 320)
	var nt := Label.new()
	nt.text = note
	nt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nt.custom_minimum_size = Vector2(516, 0)
	nt.add_theme_font_size_override("font_size", 33)
	nt.add_theme_constant_override("line_spacing", 8)
	nt.add_theme_color_override("font_color", UiKit.INK)
	nt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pn.add_child(nt)
	root.add_child(pn)
	var tip := Label.new()
	tip.text = "▼ 클릭 · Space"
	tip.position = Vector2(1680, 1010)
	tip.add_theme_font_size_override("font_size", 24)
	tip.add_theme_color_override("font_color", Assets.INDIGO)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tip)
	add_child(root)
	move_child(root, 1)  # [건너뛰기] 아래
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
