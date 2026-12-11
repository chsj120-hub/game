class_name CityView
extends Control
## 거점 화면(세일링 에라식, v3 12-02): 거점에 들어가면 위쪽 화면 전체가 거점 그림이 된다.
##  · 왼쪽: 시설 선택 메뉴(한지 창 + 나무판 버튼)
##  · 시설을 누르면 배경이 그 시설 그림으로 바뀌고, 오른쪽에 시설 사람이 서고, 가운데에 행동 모달이 열린다.
##  · 모달을 닫으면 거점 전경으로 돌아온다. [성 밖으로]를 누르면 필드로 나간다.
## 그림: 거점 = assets/scenes/nodes/<노드>.png(없으면 유형 배경), 시설 = assets/scenes/facility/<종류>.png(없으면 거점 그림)

const FAC_BG := {
	"jumak": "inn", "gaekju": "inn", "restaurant": "inn",
	"market": "market", "market5": "market", "antique": "market", "black_market": "market",
	"ferry": "ferry",
	"gwana": "gwana", "bounty": "gwana", "checkpoint": "gwana", "drill": "gwana",
	"bookstore": "bookstore", "hyanggyo": "bookstore",
	"forge": "forge", "forge_basic": "forge", "gongbang": "forge", "carpenter": "forge",
	"yakbang": "yakbang", "hyeminseo": "yakbang", "yakryeongsi": "yakbang",
	"temple": "temple",
	"yeokcham": "yeokcham",
}
const FAC_NPC := {"gwana": "npc_official", "jumak": "npc_innkeeper", "gaekju": "npc_merchant", "restaurant": "npc_innkeeper",
	"market": "npc_merchant", "market5": "npc_merchant", "antique": "npc_merchant", "black_market": "npc_traveler",
	"ferry": "npc_fisher", "yakbang": "npc_uinyeo", "hyeminseo": "npc_uinyeo", "yakryeongsi": "npc_uinyeo",
	"temple": "npc_monk", "bookstore": "npc_scholar", "hyanggyo": "npc_scholar", "yeokcham": "npc_soldier",
	"checkpoint": "npc_soldier", "drill": "npc_soldier", "bounty": "npc_soldier", "forge": "npc_elder", "forge_basic": "npc_elder",
	"gongbang": "npc_elder", "carpenter": "npc_elder", "bath": "npc_granny"}

## 목록 버튼 앞 건물 그림(ui/fac/). 없는 시설(나루·역참·목욕탕 등)은 글자만
const FAC_ICON := {
	"jumak": "jumak", "gaekju": "jumak", "restaurant": "jumak",
	"market": "market", "market5": "market",
	"forge": "forge", "forge_basic": "forge", "gongbang": "forge",
	"yakbang": "yakbang", "hyeminseo": "yakbang", "yakryeongsi": "yakbang",
	"bookstore": "books", "hyanggyo": "books", "carpenter": "saw",
	"antique": "antique", "black_market": "black", "temple": "pagoda",
	"gwana": "police", "checkpoint": "police", "bounty": "police", "drill": "police",
}
const LM_ICON := {"palace": "palace", "gyujanggak": "books", "podocheong": "police", "merchant_hq": "shop",
	"master_gongbang": "forge", "waegwan": "shop", "monument": "pagoda"}

var main  ## Main.gd (시설 모달 열기)
var cur_fac := ""
var cur_lm := ""
var bg: TextureRect
var npc: TextureRect
var npc_plate: PanelContainer
var npc_name: Label
var title: Label
var sub: Label
var list: VBoxContainer
var _want := false
var _last_node := ""


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1920, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = TextureRect.new()
	bg.size = size
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	npc = TextureRect.new()
	npc.position = Vector2(1380, 40)
	npc.size = Vector2(520, 680)
	npc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	npc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	npc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(npc)
	npc_plate = PanelContainer.new()
	npc_plate.position = Vector2(1540, 650)
	var ps := StyleBoxFlat.new()  # 나무빛 이름표(금테)
	ps.bg_color = Color("6e2f17")
	ps.border_color = Color("d9a53a")
	ps.set_border_width_all(4)
	ps.set_corner_radius_all(14)
	ps.content_margin_left = 22
	ps.content_margin_right = 22
	ps.content_margin_top = 6
	ps.content_margin_bottom = 6
	npc_plate.add_theme_stylebox_override("panel", ps)
	npc_name = Label.new()
	Assets.title(npc_name, 30)
	npc_name.add_theme_color_override("font_color", Color(1, 0.9, 0.65))
	npc_plate.add_child(npc_name)
	add_child(npc_plate)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(390, 688)
	panel.size = Vector2(390, 688)  # [H10] 위 화면(720) 안에 고정 — 아래 대시보드 침범 금지
	panel.clip_contents = true
	var lattice: StyleBox = Assets.frame_style("lattice_panel", 34, 22, 28)  # 목록은 가벼운 한옥 창살
	if lattice == null:
		lattice = Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18))
	panel.add_theme_stylebox_override("panel", lattice)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	title = Label.new()
	Assets.title(title, 30)
	title.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(340, 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	sub = Label.new()
	sub.add_theme_font_size_override("font_size", 19)
	sub.add_theme_color_override("font_color", Color(0.35, 0.24, 0.12))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(340, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(340, 440)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	GameState.stats_changed.connect(func(): if visible: _refresh_text())
	hide()


## 거점에 있고(성 안) 행군·전투·들판이 아닐 때만 보인다
func _process(_d: float) -> void:
	var want: bool = GameState.inside_node and not GameState.in_field() and main != null and not main.in_battle \
		and not (main.traveler != null and main.traveler.moving)
	# [H10] 역참 쾌속 이동·불러오기로 거점이 바뀌어도 바로 갱신
	if want != _want or (want and _last_node != GameState.current_node):
		var was := _want
		_want = want
		visible = want
		if want:
			cur_fac = ""
			cur_lm = ""
			refresh()
			if not main.title_active:
				AudioManager.play_city_bgm()
		elif was and not main.title_active and not main.in_battle:
			AudioManager.play_field_bgm()
		_last_node = GameState.current_node


func open_city() -> void:
	cur_fac = ""
	cur_lm = ""
	_want = true
	show()
	AudioManager.play_city_bgm()
	refresh()


func select(fac: String) -> void:
	cur_fac = fac
	cur_lm = ""
	if visible:
		refresh()


func select_landmark(lm: Dictionary) -> void:
	cur_fac = ""
	cur_lm = String(lm.get("id", ""))
	if visible:
		refresh()


func refresh() -> void:
	var nid := GameState.current_node
	LandmarkSystem.check_auto_unlocks_here()
	var t: Texture2D = null
	var who := ""
	var plate_label := ""
	if cur_lm != "":
		var cur_lm_row := DataDB.landmark(cur_lm)
		t = Assets.tex(LandmarkSystem.bg_path(cur_lm_row))
		who = String(LandmarkSystem.ARCHETYPE_NPC.get(String(cur_lm_row.get("archetype", "monument")), ""))
		plate_label = String(cur_lm_row.get("name", cur_lm))
	else:
		if cur_fac != "" and FAC_BG.has(cur_fac):
			t = Assets.tex("res://assets/scenes/facility/%s.png" % FAC_BG[cur_fac])
		who = String(FAC_NPC.get(cur_fac, ""))
		plate_label = FacilitySystem.NAMES.get(cur_fac, cur_fac)
	if t == null:
		t = DialogueSystem.background(nid)
	bg.texture = t
	npc.texture = Assets.portrait(who) if who != "" else null
	npc_plate.visible = npc.texture != null
	npc_name.text = plate_label
	_refresh_text()
	for c in list.get_children():
		c.queue_free()
	var lms := LandmarkSystem.visible_landmarks_here()
	for lm_v in lms:
		var lm: Dictionary = lm_v
		var lid := String(lm.get("id", ""))
		var visited := GameState.is_landmark_visited(lid)
		var arch := String(lm.get("archetype", "monument"))
		var prefix := "★ " if not visited else ("✦ " if arch != "monument" else "🏛 ")
		var lb := _btn(prefix + String(lm.get("name", lid)), func(): main._open_landmark(lid), Assets.fac_icon(String(LM_ICON.get(arch, ""))))
		if lid == cur_lm:
			lb.modulate = Color(1.25, 1.1, 0.7)
		elif not visited:
			lb.modulate = Color(1.25, 1.12, 0.72)
		elif arch != "monument":
			lb.modulate = Color(1.08, 1.14, 1.25)
	for f in FacilitySystem.facilities_here():
		var fid := String(f)
		var b := _btn(FacilitySystem.NAMES.get(fid, fid), func(): main._open_facility(fid), Assets.fac_icon(String(FAC_ICON.get(fid, ""))))
		if fid == cur_fac:
			b.modulate = Color(1.25, 1.1, 0.7)
	var cnt := DataDB.heritages_at(GameState.current_node).size() + EventSystem.actionable_here().size() + SideSystems.hwacheop_available().size()
	var sb := _btn("유산 · 이야기 · 화첩" + (" (%d)" % cnt if cnt > 0 else ""), func(): main._open_node_list(), Assets.ui_icon("codex"))
	if EventSystem.actionable_here().size() > 0:
		sb.modulate = Color(1.2, 1.05, 0.75)  # 진행할 이야기가 있으면 강조
	var folk := TownsfolkSystem.people_here()
	if folk.size() > 0:
		_btn("사람들과 이야기 (%d)" % folk.size(), func(): main._open_townsfolk(), Assets.ui_icon("expedition"))
	_btn("성 밖으로 나가기", _leave, Assets.fac_icon("gate"))


func _refresh_text() -> void:
	var n := DataDB.get_row(GameState.current_node)
	title.text = String(n.get("name", ""))
	sub.text = "%s · %s · %s" % [String(n.get("type_label", "")), GameState.clock_text(), GameState.solar_term()]


func _row_style(bg_c: Color, border: Color) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = bg_c
	f.border_color = border
	f.set_border_width_all(2)
	f.border_width_bottom = 4
	f.set_corner_radius_all(12)
	f.content_margin_left = 10
	f.content_margin_right = 8
	f.content_margin_top = 3
	f.content_margin_bottom = 5
	return f


func _btn(text: String, cb: Callable, icon: Texture2D = null) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(326, 58)
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_stylebox_override("normal", _row_style(Color("fffaee"), Color("e0a355")))
	b.add_theme_stylebox_override("hover", _row_style(Color("ffe7b0"), Color("c9781f")))
	b.add_theme_stylebox_override("pressed", _row_style(Color("f6d28a"), Color("a85f14")))
	if icon:
		b.icon = icon
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 42)
		b.add_theme_constant_override("h_separation", 6)
	b.add_theme_font_size_override("font_size", 22)
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.tooltip_text = text
	b.pressed.connect(cb)
	list.add_child(b)
	return b


func _leave() -> void:
	main._close_menu()
	GameState.inside_node = false
	GameState.note("성 밖으로 나왔습니다 — %s 외곽" % DataDB.display_name(GameState.current_node))
	GameState.stats_changed.emit()
