class_name TitleView
extends Control
## 타이틀 시작 화면 (전체 배경 일러스트 + 좌측 나무판/한지 여정 선택 메뉴).

signal continue_pressed
signal new_game_pressed(cls: String, scenario: String)
signal ngplus_pressed
signal settings_pressed
signal help_pressed

var list_box: VBoxContainer
var hero_pic: TextureRect
var bg_tex: TextureRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg_col := ColorRect.new()
	bg_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_col.color = Color(0.12, 0.09, 0.06)
	add_child(bg_col)
	bg_tex = TextureRect.new()
	bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.texture = Assets.tex("res://assets/scenes/title_bg.png")
	add_child(bg_tex)

	hero_pic = TextureRect.new()
	hero_pic.position = Vector2(1200, 120)
	hero_pic.size = Vector2(640, 880)
	hero_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_pic.texture = Assets.portrait("hero_mandeok")
	if hero_pic.texture == null:
		hero_pic.texture = Assets.portrait("hero_cls_eosa")
	add_child(hero_pic)

	var panel := PanelContainer.new()
	panel.position = Vector2(72, 64)
	panel.size = Vector2(980, 940)
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var title := Label.new()
	title.text = "《대동여지도 어드벤처: 삼한팔도 유람기》"
	Assets.title(title, 42)
	title.add_theme_color_override("font_color", Color(0.42, 0.18, 0.04))
	v.add_child(title)
	var sub := Label.new()
	sub.text = "1861년 조선 팔도를 걸으며 국가유산을 답사하고, 교역과 설화를 만나는 여정"
	sub.add_theme_font_size_override("font_size", 23)
	sub.add_theme_color_override("font_color", Color(0.32, 0.22, 0.12))
	v.add_child(sub)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	sc.add_child(list_box)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	var sb := Button.new()
	sb.text = "⚙ 설정"
	sb.custom_minimum_size = Vector2(180, 48)
	sb.pressed.connect(func(): settings_pressed.emit())
	foot.add_child(sb)
	var hb := Button.new()
	hb.text = "? 도움말"
	hb.custom_minimum_size = Vector2(180, 48)
	hb.pressed.connect(func(): help_pressed.emit())
	foot.add_child(hb)
	hide()


func open() -> void:
	for c in list_box.get_children():
		c.queue_free()
	if GameState.has_save():
		_add_btn("▶ 이어하기 (마지막 주막)", "", func(): continue_pressed.emit())
	if NewGamePlusSystem.has_ng_meta():
		var meta := NewGamePlusSystem.load_meta()
		_add_btn("★ 다음 회차 시작 (NG+ · 계승 %d점)" % int(meta.get("legacy_points", 0)), "누적 %d회 완결 · 가보·특전 선택" % int(meta.get("cycles_cleared", 1)), func(): ngplus_pressed.emit())
	var h1 := Label.new()
	h1.text = "── 인물 시나리오"
	h1.add_theme_font_size_override("font_size", 22)
	list_box.add_child(h1)
	for sc in DataDB.table("23_tutorial.json", "scenarios"):
		var cls := String(sc["class"])
		var sid := String(sc["id"])
		_add_btn("★ %s" % sc["name"], String(sc.get("desc", "")), func(): new_game_pressed.emit(cls, sid))
	var h2 := Label.new()
	h2.text = "── 본편: 한양에서 시작 (직업 선택)"
	h2.add_theme_font_size_override("font_size", 22)
	list_box.add_child(h2)
	for c in DataDB.table("19_classes_knowledge.json", "classes"):
		var cid := String(c["id"])
		_add_btn("[%s] %s" % [c["name"], c.get("desc", "")], "시작 엽전 %d냥" % int(c.get("start", {}).get("money", 0)), func(): new_game_pressed.emit(cid, ""))
	show()
	move_to_front()


func _add_btn(text: String, hint: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text + ("" if hint == "" else "\n" + hint)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.theme_type_variation = "ListButton"  # 두 줄 설명은 나무판 대신 줄 모양이 읽기 좋음
	b.custom_minimum_size = Vector2(860, 64)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	list_box.add_child(b)
