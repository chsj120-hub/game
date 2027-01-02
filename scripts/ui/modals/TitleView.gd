class_name TitleView
extends Control
## 타이틀 시작 화면: 대표 그림 배경 위 가운데 4버튼(시작하기·이어하기·앨범보기·종료하기).
## 시작하기 → 주인공(상인·어사·도사) 고르고 설명 본 뒤 시작. 테스트하기 → 인물 시나리오·NG+ (개발용).
## 인물 버튼에 마우스를 올리면 배경이 그 인물의 영상으로 바뀐다. 영상이 없으면 정지 그림.

signal continue_pressed
signal new_game_pressed(cls: String, scenario: String)
signal ngplus_pressed
signal quick_pressed(cls: String, mode: String)
signal demo_pressed
signal settings_pressed
signal help_pressed
signal intro_pressed

const VIDEO_DIR := "res://assets/video/"
const ILLUST_DIR := "res://assets/illust/"
const SELECT_CLIP := {"cls_merchant": "select_mandeok", "merchant": "select_mandeok", "cls_eosa": "select_eosa", "cls_dosa": "select_dosa"}
## 본편 주인공은 직업마다 인물이 정해져 있다 (이름·초상·시작 도시)
const HEROES := [
	{"cls": "cls_merchant", "name": "김만덕", "job": "상인", "portrait": "hero_mandeok", "start": "조천 포구 → 제주목 제주읍성",
		"desc": "제주 상단의 여장부. 객주 일을 배우며 육지와 섬을 잇는 장사로 이름을 떨칩니다.\n교역 차익 · 채집 수확 · 음식과 탕약 효율 · 흥정에 강합니다.\n조천에서 첫 거래를 하고 제주목에 객주를 열러 갑니다."},
	{"cls": "cls_eosa", "name": "박문수", "job": "어사", "portrait": "hero_cls_eosa", "start": "진위현 → 수원 화성",
		"desc": "아직 암행어사가 되기 전, 화성에서 뜻을 세운 청년 관리. 한양으로 올라가 어사의 봉서를 받기까지의 길을 걷습니다.\n관아의 신뢰 · 은닉지와 유산 탐색 · 명성 축적에 강합니다.\n진위현에서 채비를 갖추고 수원 화성의 장부를 살피러 갑니다."},
	{"cls": "cls_dosa", "name": "전우치", "job": "도사", "portrait": "hero_cls_dosa", "start": "영천 → 경주부",
		"desc": "천년 고도의 신비를 따라 떠도는 도술의 젊은 방사. 요괴와 사령이 깃든 팔도의 지맥을 따라갑니다.\n부적 봉인 · 요괴·사령·신룡 상대 전투 · 단조와 연성 제작에 강합니다.\n영천을 떠나 스승의 부적에 얽힌 단서를 찾아갑니다."},
]
const ALBUM_PAGE := 15

var panel: PanelContainer
var list_box: VBoxContainer
var title_lbl: Label
var sub_lbl: Label
var foot: HBoxContainer
var hero_pic: TextureRect
var bg_tex: TextureRect
var video: VideoStreamPlayer
var clip := ""  ## 지금 배경 영상 이름
var _title_clip := "title_mountain"
var _sel := -1            ## 주인공 고르기 화면에서 고른 칸
var _detail: Label
var _album_files: Array = []
var _album_page := 0
var _viewer: TextureRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # CanvasLayer 아래라 크기까지 맞춰야 화면을 덮는다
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
	video = VideoStreamPlayer.new()
	video.set_anchors_preset(Control.PRESET_FULL_RECT)
	video.expand = true
	video.loop = true
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.hide()
	add_child(video)
	visibility_changed.connect(_on_visibility)

	hero_pic = TextureRect.new()
	hero_pic.position = Vector2(1200, 120)
	hero_pic.size = Vector2(640, 880)
	hero_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_pic.hide()
	add_child(hero_pic)

	title_lbl = Label.new()
	title_lbl.text = "대동여지도 어드벤처"
	Assets.title(title_lbl, 76)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.9, 0.7))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	title_lbl.add_theme_constant_override("outline_size", 14)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.position = Vector2(160, 70)
	title_lbl.size = Vector2(1600, 110)
	add_child(title_lbl)
	sub_lbl = Label.new()
	sub_lbl.text = "삼한팔도 유람기 — 1861년 조선 팔도를 걸으며 국가유산을 답사하고, 교역과 설화를 만나는 여정"
	sub_lbl.add_theme_font_size_override("font_size", 26)
	sub_lbl.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	sub_lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	sub_lbl.add_theme_constant_override("outline_size", 8)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.position = Vector2(160, 184)
	sub_lbl.size = Vector2(1600, 40)
	add_child(sub_lbl)

	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 12)
	sc.add_child(list_box)

	foot = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	for spec in [["⚙ 설정", func(): settings_pressed.emit()], ["? 도움말", func(): help_pressed.emit()], ["▶ 인트로", func(): intro_pressed.emit()]]:
		var fb := Button.new()
		fb.text = String(spec[0])
		fb.custom_minimum_size = Vector2(176, 52)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.pressed.connect(spec[1])
		foot.add_child(fb)

	_viewer = TextureRect.new()
	_viewer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_viewer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_viewer.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewer.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_viewer.hide())
	_viewer.hide()
	add_child(_viewer)
	hide()


func open() -> void:
	_viewer.hide()
	_title_clip = ["title_mountain", "title_candle"][randi() % 2]
	_show_main()
	show()
	move_to_front()
	show_clip(_title_clip)


# ================================================================ 화면들
func _clear() -> void:
	for c in list_box.get_children():
		list_box.remove_child(c)
		c.queue_free()
	_detail = null


func _place(pos: Vector2, size: Vector2) -> void:
	panel.position = pos
	panel.size = size


func _heading(text: String) -> void:
	var h := Label.new()
	h.text = text
	h.add_theme_font_size_override("font_size", 28)
	h.add_theme_color_override("font_color", Color(0.42, 0.18, 0.04))
	list_box.add_child(h)


func _back_btn(cb: Callable) -> void:
	var b := Button.new()
	b.text = "← 처음 화면으로"
	b.custom_minimum_size = Vector2(240, 48)
	b.pressed.connect(cb)
	list_box.add_child(b)


## 가운데 큰 4버튼
func _show_main() -> void:
	_clear()
	_sel = -1
	hero_pic.hide()
	title_lbl.show()
	sub_lbl.show()
	foot.show()
	_place(Vector2(660, 280), Vector2(600, 770))
	_big_btn("시작하기", "주인공을 고르고 새 여정을 시작합니다", func(): _show_hero_select(), true)
	_big_btn("30분 체험", "제주 조천의 유산과 이야기를 만납니다", func(): demo_pressed.emit(), true)
	var cont := _big_btn("이어하기", "마지막으로 저장한 주막에서 계속합니다" if GameState.has_save() else "저장된 여정이 없습니다", func(): continue_pressed.emit(), GameState.has_save())
	cont.tooltip_text = "저장은 주막(온돌방)에서 할 수 있습니다"
	_big_btn("앨범보기", "모은 삽화를 다시 봅니다", func(): _show_album(0), true)
	_big_btn("종료하기", "게임을 마칩니다", func(): get_tree().quit(), true)
	var tb := Button.new()
	tb.text = "테스트하기 (인물 시나리오 · 개발용)"
	tb.flat = true
	tb.add_theme_font_size_override("font_size", 20)
	tb.pressed.connect(func(): _show_test())
	list_box.add_child(tb)
	show_clip(_title_clip)


func _big_btn(text: String, hint: String, cb: Callable, enabled: bool) -> Button:
	var b := Button.new()
	b.text = text + "\n" + hint
	b.custom_minimum_size = Vector2(540, 96)
	b.add_theme_font_size_override("font_size", 28)
	b.disabled = not enabled
	b.pressed.connect(cb)
	list_box.add_child(b)
	return b


## 주인공 고르기: 왼쪽 목록 → 설명 → 시작
func _show_hero_select() -> void:
	_clear()
	_sel = -1
	title_lbl.hide()
	sub_lbl.hide()
	foot.hide()
	_place(Vector2(72, 64), Vector2(1000, 940))
	_back_btn(_show_main)
	_heading("주인공을 고르세요")
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	list_box.add_child(row)
	var btns: Array = []
	for i in HEROES.size():
		var h: Dictionary = HEROES[i]
		var b := Button.new()
		b.text = _hero_line(h, false)
		b.custom_minimum_size = Vector2(900, 92)
		b.add_theme_font_size_override("font_size", 26)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func(): _pick_hero(i, btns))
		_preview(b, String(h["cls"]))
		row.add_child(b)
		btns.append(b)
	_detail = Label.new()
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size = Vector2(900, 200)
	_detail.add_theme_font_size_override("font_size", 24)
	_detail.add_theme_color_override("font_color", Color(0.25, 0.15, 0.08))
	_detail.text = "인물을 누르면 설명이 나옵니다."
	list_box.add_child(_detail)
	var go := Button.new()
	go.name = "go"
	go.text = "▶ 이 인물로 시작"
	go.custom_minimum_size = Vector2(420, 72)
	go.add_theme_font_size_override("font_size", 28)
	go.disabled = true
	go.pressed.connect(func():
		if _sel >= 0:
			var hc := String(HEROES[_sel]["cls"])
			new_game_pressed.emit(hc, NewGameSetup.hero_scenario(hc)))
	list_box.add_child(go)
	show_clip(_title_clip)


func _hero_line(h: Dictionary, picked: bool) -> String:
	return "%s%s  ·  %s  ·  난이도 %s\n첫 여정　%s" % ["▶ " if picked else "", h["name"], h["job"], DataDB.class_row(String(h["cls"])).get("difficulty", "보통"), h["start"]]


func _pick_hero(i: int, btns: Array) -> void:
	_sel = i
	var h: Dictionary = HEROES[i]
	for k in btns.size():
		var b: Button = btns[k]
		var hh: Dictionary = HEROES[k]
		b.text = _hero_line(hh, k == i)
	if _detail:
		_detail.text = "%s\n난이도 %s — %s\n%s" % [h["desc"], DataDB.class_row(String(h["cls"])).get("difficulty", "보통"), DataDB.class_row(String(h["cls"])).get("difficulty_note", ""), CallingSystem.desc(String(h["cls"]))]
	var go := list_box.find_child("go", true, false)
	if go is Button:
		go.disabled = false
	var t := Assets.mandeok_portrait() if h["portrait"] == "hero_mandeok" else Assets.portrait(String(h["portrait"]))
	hero_pic.texture = t
	show_clip(String(SELECT_CLIP.get(String(h["cls"]), _title_clip)))
	hero_pic.visible = t != null and not video.visible  # 배경 영상에 같은 인물이 나오므로 영상이 없을 때만 초상을 세운다


## 테스트하기: 인물 시나리오 · NG+ (개발·시험용)
func _show_test() -> void:
	_clear()
	title_lbl.hide()
	sub_lbl.hide()
	foot.hide()
	hero_pic.hide()
	_place(Vector2(72, 64), Vector2(1000, 940))
	_back_btn(_show_main)
	_quick_rows()
	_heading("인물 시나리오 바로 시작")
	if NewGamePlusSystem.has_ng_meta():
		var meta := NewGamePlusSystem.load_meta()
		_add_btn("★ 다음 회차 시작 (NG+ · 계승 %d점)" % int(meta.get("legacy_points", 0)), "누적 %d회 완결 · 가보·특전 선택" % int(meta.get("cycles_cleared", 1)), func(): ngplus_pressed.emit())
	for sc in DataDB.table("23_tutorial.json", "scenarios"):
		var cls := String(sc["class"])
		var sid := String(sc["id"])
		if sid in NewGameSetup.HERO_SCENARIOS.values():
			continue  # 시작하기에서 고르는 주인공 3인은 여기서 빼고 이야기 시나리오만 보인다
		_preview(_add_btn("★ %s" % sc["name"], String(sc.get("desc", "")), func(): new_game_pressed.emit(cls, sid)), cls)


## 빠른 테스트: 신분 5·엽전·장비·동료를 갖추고 고른 대목에서 시작한다(QuickStart). 저장은 실제 여정과 따로 남는다
func _quick_rows() -> void:
	_heading("빠른 테스트 — 신분 5 · 엽전 10만 냥 · 최고 장비와 동료")
	for h in HEROES:
		var cls := String(h["cls"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var nm := Label.new()
		nm.text = "%s · %s" % [h["name"], h["job"]]
		nm.custom_minimum_size = Vector2(200, 72)
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 24)
		nm.add_theme_color_override("font_color", Color(0.25, 0.15, 0.08))
		row.add_child(nm)
		for m in QuickStart.MODES:
			var id := String(m["id"])
			var b := Button.new()
			b.name = "quick_%s_%s" % [cls, id]
			b.text = "%s\n%s" % [m["name"], m["hint"]]
			b.custom_minimum_size = Vector2(222, 72)
			b.add_theme_font_size_override("font_size", 20)
			b.pressed.connect(func(): quick_pressed.emit(cls, id))
			_preview(b, cls)
			row.add_child(b)
		list_box.add_child(row)
	if FileAccess.file_exists(SaveSystem.QUICK_PATH):
		_add_btn("★ 빠른 테스트 이어하기", "시험하다 저장한 곳부터 계속합니다", func(): quick_pressed.emit("", "load"))
	if FileAccess.file_exists(NewGamePlusSystem.QUICK_META_PATH):
		_add_btn("★ 빠른 테스트 다음 회차", "시험에서 여정을 마감한 기록으로 새 회차를 시작합니다", func(): quick_pressed.emit("", "ng"))


## 앨범: 삽화 모음 (눌러서 크게 보기, 화면을 누르면 닫힘)
func _show_album(page: int) -> void:
	_clear()
	title_lbl.hide()
	sub_lbl.hide()
	foot.hide()
	hero_pic.hide()
	_place(Vector2(72, 64), Vector2(1776, 940))
	if _album_files.is_empty():
		var d := DirAccess.open(ILLUST_DIR)
		if d:
			for f in d.get_files():
				var n := String(f).trim_suffix(".import")
				if n.ends_with(".png") and not _album_files.has(n):
					_album_files.append(n)
			_album_files.sort()
	var pages := maxi(1, int(ceil(float(_album_files.size()) / ALBUM_PAGE)))
	_album_page = clampi(page, 0, pages - 1)
	_back_btn(_show_main)
	_heading("앨범 — 삽화 %d장 (%d / %d쪽)" % [_album_files.size(), _album_page + 1, pages])
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 12)
	for spec in [["◀ 이전", _album_page - 1, _album_page > 0], ["다음 ▶", _album_page + 1, _album_page < pages - 1]]:
		var nb := Button.new()
		nb.text = String(spec[0])
		nb.custom_minimum_size = Vector2(160, 48)
		nb.disabled = not bool(spec[2])
		var to := int(spec[1])
		nb.pressed.connect(func(): _show_album(to))
		nav.add_child(nb)
	list_box.add_child(nav)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	list_box.add_child(grid)
	var start := _album_page * ALBUM_PAGE
	for i in range(start, mini(start + ALBUM_PAGE, _album_files.size())):
		var path: String = ILLUST_DIR + String(_album_files[i])
		var t: Texture2D = Assets.tex(path)
		var tb := TextureButton.new()
		tb.texture_normal = t
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
		tb.custom_minimum_size = Vector2(320, 200)
		tb.pressed.connect(func():
			_viewer.texture = t
			_viewer.show()
			_viewer.move_to_front())
		grid.add_child(tb)


# ================================================================ 공용
## 버튼 위에 마우스(또는 키보드 초점)가 있는 동안 그 인물 영상을 보여 준다
func _preview(b: Button, cls: String) -> void:
	if not SELECT_CLIP.has(cls):
		return
	var name := String(SELECT_CLIP[cls])
	b.mouse_entered.connect(show_clip.bind(name))
	b.focus_entered.connect(show_clip.bind(name))
	b.mouse_exited.connect(func(): show_clip(_title_clip if _sel < 0 else String(SELECT_CLIP.get(String(HEROES[_sel]["cls"]), _title_clip))))


func show_clip(name: String) -> void:
	var path := VIDEO_DIR + name + ".ogv"
	if not visible or not ResourceLoader.exists(path):
		return
	if Settings.low():  # 가볍게: 멈춘 그림만 보인다
		clip = ""
		video.stop()
		video.hide()
		return
	if clip == name and video.is_playing():
		return
	clip = name
	if DisplayServer.get_name() == "headless":
		return
	video.stream = load(path)
	video.show()
	video.play()


## 시작 화면이 닫히면 영상도 멈춘다
func _on_visibility() -> void:
	if not visible:
		video.stop()
		video.hide()
		clip = ""


func _add_btn(text: String, hint: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text + ("" if hint == "" else "\n" + hint)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.theme_type_variation = "ListButton"  # 두 줄 설명은 나무판 대신 줄 모양이 읽기 좋음
	b.custom_minimum_size = Vector2(900, 64)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	list_box.add_child(b)
	return b
