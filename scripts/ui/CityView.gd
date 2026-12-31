class_name CityView
extends Control
## 거점 화면(세일링 에라식, v3 12-02): 거점에 들어가면 위쪽 화면 전체가 거점 그림이 된다.
##  · 왼쪽: 자주 가는 곳(MAIN_FACS)  · 오른쪽(항상 고정): 명소·이야기와 가끔 가는 곳. 모르는 명소는 ？ 줄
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
	"luxury": "market",
	"yeokcham": "yeokcham", "homestead": "inn",
}
const FAC_NPC := {"homestead": "npc_guide", "gwana": "npc_official", "jumak": "npc_innkeeper", "gaekju": "npc_merchant", "restaurant": "npc_innkeeper",
	"market": "npc_merchant", "market5": "npc_merchant", "antique": "npc_merchant", "black_market": "npc_traveler",
	"ferry": "npc_fisher", "yakbang": "npc_uinyeo", "hyeminseo": "npc_uinyeo", "yakryeongsi": "npc_uinyeo",
	"temple": "npc_monk", "luxury": "npc_merchant", "bookstore": "npc_scholar", "hyanggyo": "npc_scholar", "yeokcham": "npc_soldier",
	"checkpoint": "npc_soldier", "drill": "npc_soldier", "bounty": "npc_soldier", "forge": "npc_elder", "forge_basic": "npc_elder",
	"gongbang": "npc_elder", "carpenter": "npc_elder", "bath": "npc_granny"}

## 왼쪽에 늘 두는 곳. 나머지 시설은 오른쪽 "가끔 가는 곳"
const MAIN_FACS := ["homestead", "jumak", "gaekju", "restaurant", "market", "market5", "luxury", "forge", "forge_basic", "yakbang", "gwana", "ferry", "yeokcham"]

## 목록 버튼 앞 건물 그림(ui/fac/). 없는 시설(나루·역참·목욕탕 등)은 글자만
const FAC_ICON := {
	"jumak": "jumak", "gaekju": "jumak", "restaurant": "jumak", "homestead": "jumak",
	"market": "market", "market5": "market",
	"forge": "forge", "forge_basic": "forge", "gongbang": "forge", "luxury": "shop",
	"yakbang": "yakbang", "hyeminseo": "yakbang", "yakryeongsi": "yakbang",
	"bookstore": "books", "hyanggyo": "books", "carpenter": "saw",
	"antique": "antique", "black_market": "black", "temple": "pagoda",
	"gwana": "police", "checkpoint": "police", "bounty": "police", "drill": "police",
	"ferry": "ferry", "yeokcham": "yeokcham", "bath": "bath", "beacon": "beacon", "scenic": "scenic",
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
var facility_panel: PanelContainer
var scenery_toggle: Button
var side_panel: PanelContainer
var side_list: VBoxContainer
var story_sig := ""  ## 지금 놓인 이야기 단추들(StoryFlow 가 바뀐 것을 보고 다시 그린다)
var _want := false
var _last_node := ""
var _arrival: Label
var _arrival_tween: Tween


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
	npc.position = Vector2(1430, 110)
	npc.size = Vector2(470, 610)
	npc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	npc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	npc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(npc)
	npc_plate = PanelContainer.new()
	npc_plate.position = Vector2(1520, 650)
	var ps := StyleBoxFlat.new()
	ps.bg_color = Assets.INDIGO
	ps.border_color = Assets.BRASS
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
	facility_panel = panel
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
	if Assets.font_bold:
		title.add_theme_font_override("font", Assets.font_bold)
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Assets.INDIGO)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(340, 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	sub = Label.new()
	sub.add_theme_font_size_override("font_size", 20)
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
	_build_side()
	scenery_toggle = Button.new()
	scenery_toggle.position = Vector2(1280, 18)
	scenery_toggle.custom_minimum_size = Vector2(214, 58)
	scenery_toggle.theme_type_variation = "TileButton"
	scenery_toggle.icon = Assets.fac_icon("scenic")
	scenery_toggle.expand_icon = true
	scenery_toggle.add_theme_constant_override("icon_max_width", 38)
	scenery_toggle.pressed.connect(func(): _set_scenery(facility_panel.visible))
	add_child(scenery_toggle)
	_set_scenery(false)
	_arrival = Label.new()
	_arrival.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrival.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrival.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_arrival.size = Vector2(580, 96)
	_arrival.clip_text = true
	_arrival.add_theme_font_size_override("font_size", 38)
	if Assets.font_bold:
		_arrival.add_theme_font_override("font", Assets.font_bold)
	_arrival.add_theme_color_override("font_color", Assets.INDIGO)
	var frame := Assets.frame_style("scroll_btn", 24, 20, 10)
	if frame:
		_arrival.add_theme_stylebox_override("normal", frame)
	_arrival.hide()
	add_child(_arrival)
	GameState.stats_changed.connect(func(): if visible: _refresh_text())
	hide()


func _set_scenery(view_only: bool) -> void:
	if view_only:
		_arrival.hide()
	facility_panel.visible = not view_only
	side_panel.visible = not view_only and cur_fac == "" and cur_lm == ""
	scenery_toggle.text = "시설 보기" if view_only else "풍경 보기"


## 실제로 고을에 들어올 때만 지명 족자를 잠깐 펼친다.
func _announce_arrival() -> void:
	if main.title_active or main.dlg or main.tut_panel.visible or main.menu.visible:
		return
	if _arrival_tween:
		_arrival_tween.kill()
	_arrival.text = title.text
	_arrival.position = Vector2(670, 4)
	_arrival.modulate.a = 0.0
	_arrival.show()
	_arrival_tween = create_tween()
	_arrival_tween.tween_property(_arrival, "position:y", 30.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_arrival_tween.parallel().tween_property(_arrival, "modulate:a", 1.0, 0.28)
	_arrival_tween.tween_interval(1.45)
	_arrival_tween.tween_property(_arrival, "modulate:a", 0.0, 0.4)
	_arrival_tween.tween_callback(_arrival.hide)


## 오른쪽 "명소와 이야기" 창 (시설 사람이 서는 자리라 거점 전경에서만 보인다)
func _build_side() -> void:
	side_panel = PanelContainer.new()
	side_panel.position = Vector2(1514, 16)
	side_panel.custom_minimum_size = Vector2(390, 688)
	side_panel.size = Vector2(390, 688)
	side_panel.clip_contents = true
	var lattice: StyleBox = Assets.frame_style("lattice_panel", 34, 22, 28)
	if lattice:
		side_panel.add_theme_stylebox_override("panel", lattice)
	add_child(side_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	side_panel.add_child(v)
	v.add_child(_header("명소와 이야기"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(340, 560)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	side_list = VBoxContainer.new()
	side_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_list.add_theme_constant_override("separation", 6)
	scroll.add_child(side_list)


func _header(text: String) -> Label:
	var l := Label.new()
	l.text = text
	if Assets.font_bold:
		l.add_theme_font_override("font", Assets.font_bold)
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Assets.INDIGO)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(326, 0)
	return l


## 거점에 있고(성 안) 행군·전투·들판이 아닐 때만 보인다
func _process(_d: float) -> void:
	if main != null and visible:  # 넓은 창이 열리면 오른쪽 명소 창이 반쯤 비치지 않게 숨긴다
		var wide := false
		for m in [main.grid_modal, main.ledger_modal, main.codex_quest_modal, main.journal_modal, main.board_modal, main.discovery_modal, main.expedition_modal, main.barracks_modal]:
			wide = wide or (m != null and m.visible)
		# 시설·명소를 고르면 오른쪽 창을 접어 그 곳 사람(NPC)이 오른쪽 3분의 1에 또렷이 서게 한다. 모달을 닫으면 다시 나온다
		var overview := not wide and cur_fac == "" and cur_lm == ""
		side_panel.visible = overview and facility_panel.visible
		scenery_toggle.visible = overview and not main.menu.visible and not (main.tut_panel and main.tut_panel.visible)
		if not scenery_toggle.visible or main.dlg:
			_arrival.hide()
		if not scenery_toggle.visible and not facility_panel.visible:
			_set_scenery(false)
			side_panel.visible = overview
	var want: bool = GameState.inside_node and not GameState.in_field() and main != null and not main.in_battle \
		and not (main.traveler != null and main.traveler.moving)
	# [H10] 역참 쾌속 이동·불러오기로 거점이 바뀌어도 바로 갱신
	if want != _want or (want and _last_node != GameState.current_node):
		var was := _want
		_want = want
		visible = want
		if want and not main.title_active:  # 길에서 거점으로: 서서히 나타난다
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, 0.45)
		elif was and not want and not main.title_active and not main.in_battle:  # 거점에서 길로: 어두운 막이 걷힌다
			_veil_fade()
		if want:
			cur_fac = ""
			cur_lm = ""
			refresh()
			if not main.title_active:
				if _last_node != GameState.current_node:
					_announce_arrival()
				AudioManager.play_city_bgm()
		elif was and not main.title_active and not main.in_battle:
			AudioManager.play_field_bgm()
		_last_node = GameState.current_node


## 거점 그림이 사라진 자리에 어두운 막을 두고 걷어, 길 풍경이 갑자기 튀어나오지 않게 한다
func _veil_fade() -> void:
	var p := get_parent()
	if p == null or not is_inside_tree():
		return
	var v := ColorRect.new()
	v.color = Color(0.05, 0.04, 0.03, 0.92)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.z_index = 60
	p.add_child(v)
	v.global_position = global_position
	v.size = size
	var tw := v.create_tween()
	tw.tween_property(v, "modulate:a", 0.0, 0.5)
	tw.tween_callback(v.queue_free)


func open_city() -> void:
	var entering := not _want or _last_node != GameState.current_node
	_last_node = GameState.current_node
	cur_fac = ""
	cur_lm = ""
	_want = true
	show()
	AudioManager.play_city_bgm()
	refresh()
	if entering:
		_announce_arrival()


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
	_set_scenery(false)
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
		plate_label = FacilitySystem.name_of(cur_fac)
		if cur_fac == "homestead":  # 거점 건물: 주인공·성장 단계별 그림, 안내인이 맞이
			var hs := String({"cls_merchant": "merchant", "cls_eosa": "eosa", "cls_dosa": "dosa"}.get(GameState.class_id, "merchant"))
			t = Assets.tex(OutpostSystem.building_image(OutpostSystem.building_stage()))
			who = String({"merchant": "npc_guide", "eosa": "npc_manbok", "dosa": "npc_soli"}[hs])
	if t == null:
		t = DialogueSystem.background(nid)
	bg.texture = t
	npc.texture = Assets.portrait(who) if who != "" else null
	npc_plate.visible = npc.texture != null
	npc_name.text = plate_label
	_refresh_text()
	for box in [list, side_list]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	side_panel.visible = cur_fac == "" and cur_lm == ""
	story_sig = StoryFlow.signature()
	for a_v in StoryFlow.here():
		_story_btn(a_v)
	var lms := LandmarkSystem.visible_landmarks_here()
	_heritage_btns(lms)
	for lm_v in lms:
		var lm: Dictionary = lm_v
		var lid := String(lm.get("id", ""))
		var visited := GameState.is_landmark_visited(lid)
		var arch := String(lm.get("archetype", "monument"))
		var prefix := "★ " if not visited else ("✦ " if arch != "monument" else "🏛 ")
		var lb := _btn(prefix + String(lm.get("name", lid)), func(): _open_or_close(cur_lm == lid, func(): main._open_landmark(lid)), Assets.fac_icon(String(LM_ICON.get(arch, ""))), side_list)
		if lid == cur_lm:
			lb.modulate = Color(1.25, 1.1, 0.7)
		elif not visited:
			lb.modulate = Color(1.25, 1.12, 0.72)
		elif arch != "monument":
			lb.modulate = Color(1.08, 1.14, 1.25)
	for lm_all in DataDB.landmarks_at(nid):  # 아직 모르는 명소는 ？ 로 자리만
		if not LandmarkSystem.is_unlocked(lm_all):
			var q := _btn("아직 모르는 곳", func(): pass, Assets.act_icon("unknown"), side_list)
			q.disabled = true
			q.tooltip_text = "소문을 듣거나 답사를 하면 여기에 나타납니다"
	var cnt: int = Array(HeritageSystem.status_at(GameState.current_node)["open"]).size() + SideSystems.hwacheop_available().size()
	var nb := _btn("답사록 · 화첩" +(" (%d)" % cnt if cnt > 0 else ""), func(): _open_or_close(_node_list_open(), func(): main._open_node_list()), Assets.ui_icon("codex"), side_list)
	nb.set_meta("is_open", _node_list_open)
	_btn("답사 도록 (그림 모음)", func(): main._open_codex("답사록·화첩"), Assets.ui_icon("codex"), side_list)
	var others := []
	for f in FacilitySystem.facilities_here():
		if String(f) == "luxury" and GameState.current_node == ShopSupply.HANYANG:
			continue  # 한양의 고급상점은 오른쪽 명소 [운종가 육의전]에서 연다
		if String(f) in MAIN_FACS:
			_fac_btn(String(f), list)
		else:
			others.append(String(f))
	if not others.is_empty():
		side_list.add_child(_header("가끔 가는 곳"))
		for fid in others:
			_fac_btn(fid, side_list)
	_btn("성 밖으로 나가기", _leave, Assets.fac_icon("gate"))
	_fit_list(list, 430.0)
	_fit_list(side_list, 520.0)


## 이어 갈 이야기: 목록을 거치지 않고 누르면 바로 대화가 시작된다
func _story_btn(a: Dictionary) -> void:
	var eid := String(a["eid"])
	var why := StoryFlow.blocked_why(a)
	var b := _btn(StoryFlow.label(a) if why == "" else why, func():
		main._close_menu()
		main._event_stage(eid), StoryFlow.icon(a), side_list)
	b.disabled = why != ""
	b.tooltip_text = String(EventSystem.definition(eid).get("name", "")) + ("" if why == "" else "\n" + why)
	b.add_theme_stylebox_override("normal", _row_style(Color("ffdf94"), Color("b8431a")))


## 알고 있지만 아직 살피지 않은 유산은 두 곳까지 이름으로 바로 보인다(나머지는 [답사록 · 화첩]). 같은 이름의 명소가 있으면 그쪽에 맡긴다
func _heritage_btns(lms: Array) -> void:
	if DataDB.landmarks_at(GameState.current_node).size() >= 3:
		return  # 명소가 많은 큰 고을은 목록이 넘치므로 [답사록 · 화첩]에서만 본다
	var n := 0
	for h in HeritageSystem.status_at(GameState.current_node)["open"]:
		var hid := String(h["id"])
		var nm := String(h["name"])
		if n >= 2 or HeritageSystem.lore_lock(hid) != "" or lms.any(func(lm): return hid in lm.get("heritage_ids", []) or String(lm.get("name", "")) in nm or nm in String(lm.get("name", ""))):
			continue
		n += 1
		_btn("%s 살피기" % nm, func():
			main._close_menu()
			main._heritage_node(hid), Assets.fac_icon("pagoda"), side_list)


## 스크롤 없이 한 화면에 들어가도록 버튼 수에 맞춰 높이·글자를 줄인다
func _fit_list(box: VBoxContainer, avail: float) -> void:
	var btns: Array = box.get_children().filter(func(c): return c is Button)
	var heads: Array = box.get_children().filter(func(c): return c is Label)
	var n := btns.size()
	if n == 0:
		return
	var sep := 4.0
	var h := clampf((avail - heads.size() * 34.0 - n * sep) / float(n), 30.0, 58.0)
	var fs := 23 if h >= 44.0 else (21 if h >= 38.0 else 18)
	box.add_theme_constant_override("separation", int(sep))
	for b in btns:
		(b as Button).custom_minimum_size = Vector2(326, h)
		(b as Button).add_theme_font_size_override("font_size", fs)
		(b as Button).add_theme_constant_override("icon_max_width", int(minf(42.0, h - 8.0)))


## 이 목록 단추의 창이 이미 떠 있는가(안내 화살표가 이미 누른 단추를 다시 가리키지 않게 한다)
func shows(b: Button) -> bool:
	return b.has_meta("is_open") and MainMenuModal.any_open(main) and bool((b.get_meta("is_open") as Callable).call())


func _node_list_open() -> bool:
	return main.menu.visible and String(main.menu_title.text).begins_with("답사록 · 화첩")


## 목록 단추: 지금 열려 있는 곳을 다시 누르면 닫고, 아니면 떠 있던 창을 치우고 연다
func _open_or_close(is_open: bool, open: Callable) -> void:
	if is_open and MainMenuModal.any_open(main):
		main._close_menu()
		return
	if MainMenuModal.wide_open(main):
		main._close_all_modals()
	open.call()


func _fac_btn(fid: String, parent: Control) -> void:
	var ikey := String(FAC_ICON.get(fid, ""))
	if fid == "ferry" and String(DataDB.get_row(GameState.current_node).get("type", "")) == "city":
		ikey = "harbor"  # 대도시 나루는 큰 항구 그림
	var b := _btn(FacilitySystem.name_of(fid), func(): _open_or_close(cur_fac == fid, func(): main._open_facility(fid)), Assets.fac_icon(ikey), parent)
	b.set_meta("is_open", func(): return cur_fac == fid)
	b.tooltip_text = String(FacilitySystem.DESC.get(fid, b.text))
	if fid == cur_fac:
		b.modulate = Color(1.25, 1.1, 0.7)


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


func _btn(text: String, cb: Callable, icon: Texture2D = null, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(326, 58)
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if Assets.font_ui:
		b.add_theme_font_override("font", Assets.font_ui)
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
	(parent if parent else list).add_child(b)
	return b


func _leave() -> void:
	main._close_menu()
	GameState.inside_node = false
	GameState.note("성 밖으로 나왔습니다 — %s 외곽" % DataDB.display_name(GameState.current_node))
	GameState.stats_changed.emit()
