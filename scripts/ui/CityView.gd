class_name CityView
extends Control
## 거점 화면(2026-12-31 새 모습): 고을 그림이 화면을 가득 채우고, 건물 위에 한지 이름표 단추가 붙는다.
##  · 자리표(CityScenes)가 있는 고을은 건물 자리에, 없는 고을은 왼쪽(시설)·오른쪽(명소·이야기) 줄로 놓인다.
##  · 큰 고을은 구역을 나눈다. 위쪽 구역 줄이나 양옆 화살표로 오가며, 시간은 흐르지 않는다.
##  · 창을 열면(시설·메뉴·배낭) 단추가 두 줄로 비켜서고, 시설이면 배경과 사람이 바뀐다. 닫으면 고을 그림으로 돌아온다.
## 그림: 거점 = assets/scenes/nodes/<노드>.png(없으면 유형 배경), 구역 = assets/scenes/district/, 시설 = assets/scenes/facility/<종류>.png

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

const GOAL_W := 560.0  ## 이름 천 아래 [지금 할 일] 줄이 쓰는 폭(GoalStrip)

var main  ## Main.gd (시설 모달 열기)
var cur_fac := ""
var cur_lm := ""
var district := 0
var bg: TextureRect
var npc: TextureRect
var npc_plate: PanelContainer
var npc_name: Label
var cloth: Panel        ## 고을 이름을 얹은 쪽빛 천
var title: Label
var sub: Label
var list: Control       ## 시설 단추들(자리는 _layout 이 정한다)
var side_list: Control  ## 이야기·명소·유산 단추와 오른쪽 위 둥근 단추
var people: Control     ## 고을 사람들의 둥근 얼굴
var tabs: PanelContainer
var tab_row: HBoxContainer
var arrows: Array = []
var scenery_toggle: Button
var story_sig := ""  ## 지금 놓인 이야기 단추들(StoryFlow 가 바뀐 것을 보고 다시 그린다)
var _view_only := false
var _want := false
var _last_node := ""
var _layout_key := ""
var _cloth_tween: Tween


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1920, 908)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	npc = TextureRect.new()
	npc.position = Vector2(1400, 150)
	npc.size = Vector2(520, 700)
	npc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	npc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	npc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(npc)
	npc_plate = PanelContainer.new()
	npc_plate.position = Vector2(1500, 770)
	npc_plate.custom_minimum_size = Vector2(320, 0)
	npc_plate.add_theme_stylebox_override("panel", UiKit.plate())
	npc_name = Label.new()
	npc_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.bold(npc_name, 28)
	UiKit.ink(npc_name, UiKit.GOLD)
	npc_plate.add_child(npc_name)
	add_child(npc_plate)
	people = _layer()
	list = _layer()
	side_list = _layer()
	_build_cloth()
	_build_tabs()
	scenery_toggle = UiKit.medal("풍경 보기", Assets.fac_icon("scenic"), 88, 21)
	scenery_toggle.position = Vector2(1786, 18)
	scenery_toggle.size = Vector2(124, 136)
	scenery_toggle.pressed.connect(func(): _set_scenery(not _view_only))
	add_child(scenery_toggle)  # 늘 맨 마지막 자식(위쪽에 있어 아래 띠를 덮지 않는다)
	GameState.stats_changed.connect(func(): if visible: _refresh_text())
	hide()


func _layer() -> Control:
	var c := Control.new()
	c.size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


## 고을 이름을 얹은 쪽빛 천
func _build_cloth() -> void:
	cloth = Panel.new()
	cloth.position = Vector2(-24, 16)
	cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloth.add_theme_stylebox_override("panel", UiKit.cloth_title())
	add_child(cloth)
	title = Label.new()
	title.position = Vector2(64, 0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiKit.brush())
	title.add_theme_color_override("font_color", UiKit.CREAM)
	title.add_theme_color_override("font_shadow_color", UiKit.SHADE)
	title.add_theme_constant_override("shadow_offset_y", 3)
	cloth.add_child(title)
	sub = Label.new()
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 25)
	sub.add_theme_color_override("font_color", Color("e9f1ee"))
	cloth.add_child(sub)


## 구역 줄(위 가운데)과 양옆 화살표. 구역이 하나뿐인 고을에서는 숨는다
func _build_tabs() -> void:
	tabs = PanelContainer.new()
	tabs.position = Vector2(700, 24)
	tabs.add_theme_stylebox_override("panel", UiKit.plate())
	add_child(tabs)
	tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 2)
	tabs.add_child(tab_row)
	for d in [-1, 1]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for st in [["normal", 0.86], ["hover", 1.0], ["pressed", 1.0]]:
			var sb := UiKit.plate(st[1])
			sb.content_margin_left = 22
			sb.content_margin_right = 22
			b.add_theme_stylebox_override(st[0], sb)
		UiKit.bold(b, 26)
		UiKit.ink(b, UiKit.CREAM)
		b.pressed.connect(func(): go_district(district + d))
		add_child(b)
		arrows.append(b)


func go_district(i: int) -> void:
	var n := CityScenes.districts(GameState.current_node).size()
	if i < 0 or i >= n or i == district:
		return
	district = i
	AudioManager.play_sfx("ui_click")
	bg.modulate.a = 0.35
	create_tween().tween_property(bg, "modulate:a", 1.0, 0.25)
	refresh()


func _refresh_tabs(ds: Array) -> void:
	for c in tab_row.get_children():
		tab_row.remove_child(c)
		c.queue_free()
	if ds.size() < 2:
		return
	var calls := {}  # 이야기를 들려줄 사람이 있는 구역
	for a in EventSystem.actionable_here():
		var f := FacilityMenu.story_fac(a)
		if f != "":
			calls[CityScenes.district_of(GameState.current_node, f)] = true
	for i in ds.size():
		if i > 0:
			var dot := Label.new()
			dot.text = "◆"
			dot.add_theme_font_size_override("font_size", 16)
			dot.add_theme_color_override("font_color", UiKit.LINE)
			tab_row.add_child(dot)
		var b := Button.new()
		b.text = String(ds[i]["name"])
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(1, 1, 1, 0.1 if st != "normal" else 0.0)
			sb.border_color = Color("ffd98a")
			sb.border_width_bottom = 4 if i == district else 0
			sb.content_margin_left = 16
			sb.content_margin_right = 16
			sb.content_margin_top = 5
			sb.content_margin_bottom = 7
			b.add_theme_stylebox_override(st, sb)
		UiKit.bold(b, 25)
		UiKit.ink(b, Color("ffe08a") if i == district else Color("dbe8e8"))
		b.pressed.connect(go_district.bind(i))
		if calls.has(i) and i != district:
			var m := UiKit.badge("!")
			_tag(b, m, Vector2(-22, -14))
			b.tooltip_text = "이야기를 들려줄 사람이 있습니다"
		tab_row.add_child(b)
	for k in 2:
		var j := district + (k * 2 - 1)
		if j >= 0 and j < ds.size():
			arrows[k].text = ("◀ %s" if k == 0 else "%s ▶") % ds[j]["name"]
			arrows[k].reset_size()
			arrows[k].size.y = 72
			arrows[k].position = Vector2(-12.0 if k == 0 else 1932.0 - arrows[k].size.x, 560)


func _set_scenery(view_only: bool) -> void:
	_view_only = view_only
	scenery_toggle.text = "단추 보기" if view_only else "풍경 보기"
	_layout_key = ""
	_sync_layout()


## 고을에 들어올 때 이름을 적은 천이 왼쪽에서 펼쳐진다
func _announce_arrival() -> void:
	if main.title_active or main.dlg:
		return
	if _cloth_tween:
		_cloth_tween.kill()
	cloth.position.x = -cloth.size.x
	_cloth_tween = create_tween()
	_cloth_tween.tween_property(cloth, "position:x", -24.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 거점에 있고(성 안) 행군·전투·들판이 아닐 때만 보인다
func _process(_d: float) -> void:
	if main != null and visible:
		_sync_layout()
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
			if _last_node != GameState.current_node:
				district = 0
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
	if entering:
		district = 0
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
	_view_only = false
	scenery_toggle.text = "풍경 보기"
	var nid := GameState.current_node
	var ds := CityScenes.districts(nid)
	district = clampi(district, 0, maxi(0, ds.size() - 1))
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
	if t == null and not ds.is_empty():
		t = CityScenes.picture(ds[district])
	if t == null:
		t = DialogueSystem.background(nid)
	bg.texture = t
	# 16:9 그림은 위에서부터 그대로(아래쪽은 띠 뒤로 들어간다), 납작한 옛 그림은 보이는 자리에 맞춰 채운다
	bg.size = Vector2(1920, 1080 if t == null or t.get_width() < t.get_height() * 2 else 908)
	npc.texture = Assets.portrait(who) if who != "" else null
	npc_plate.visible = npc.texture != null
	npc_name.text = plate_label
	for box in [list, side_list, people]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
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
		var lb := _btn(String(lm.get("name", lid)), func(): _open_or_close(cur_lm == lid, func(): main._open_landmark(lid)), Assets.fac_icon(String(LM_ICON.get(arch, ""))), side_list, lid)
		if arch == "monument":
			_tag(lb, UiKit.seal("유\n산"), Vector2(-14, -16))
		if not visited:
			lb.tooltip_text += "\n아직 가 보지 않은 곳"
		UiKit.glow(lb, lid == cur_lm)
	var unknown := 0
	for lm_all in DataDB.landmarks_at(nid):  # 아직 모르는 곳은 이름 없이 "?" 로 자리만
		if not LandmarkSystem.is_unlocked(lm_all):
			_unknown_btn(CityScenes.district_of(nid, String(lm_all.get("id", ""))))
			unknown += 1
	var her: Dictionary = HeritageSystem.status_at(nid)
	if unknown == 0 and int(her["hidden"]) > 0:
		_unknown_btn(0)
	var cnt: int = Array(her["open"]).size() + SideSystems.hwacheop_available().size()
	var nb := _medal_btn("답사록 · 화첩", "codex", 1480, func(): _open_or_close(_node_list_open(), func(): main._open_node_list()))
	nb.set_meta("is_open", _node_list_open)
	if cnt > 0:
		_tag(nb, UiKit.badge(str(cnt)), Vector2(-50, 0))
	_medal_btn("도록", "map", 1640, func(): main._open_codex("답사록·화첩")).tooltip_text = "답사 도록 — 모은 그림을 봅니다"
	for f in FacilitySystem.facilities_here():
		if String(f) == "luxury" and nid == ShopSupply.HANYANG:
			continue  # 한양의 고급상점은 명소 [운종가 육의전]에서 연다
		_fac_btn(String(f), list if String(f) in MAIN_FACS or ds.size() > 0 else side_list)
	_btn("성 밖으로 나가기", _leave, Assets.fac_icon("gate"), list, "gate")
	_people(nid)
	_refresh_tabs(ds)
	_refresh_text()
	_layout_key = ""
	_sync_layout()


## 창이 떠 있는지에 따라 단추 자리를 바꾼다(바뀔 때만)
func _sync_layout() -> void:
	var wide := MainMenuModal.wide_open(main) if main != null else false
	var open: bool = main != null and (wide or main.menu.visible)
	var inside := cur_fac != "" or cur_lm != ""
	var key := "%s|%s|%s|%d|%s" % [open, wide, inside, district, _view_only]
	if key == _layout_key:
		return
	_layout_key = key
	var ds := CityScenes.districts(GameState.current_node)
	var overview := not open and not inside
	var free := not _view_only
	list.visible = free
	side_list.visible = free and not inside and not open
	people.visible = free and overview
	cloth.visible = free
	tabs.visible = free and overview and ds.size() > 1
	for k in 2:
		var j := district + (k * 2 - 1)
		arrows[k].visible = tabs.visible and j >= 0 and j < ds.size()
	scenery_toggle.visible = overview
	_fit_cloth(not overview)
	if overview and not ds.is_empty():
		_place_scene(ds)
	else:
		_place_columns(ds)


## 건물 자리에 놓는다. 다른 구역 것은 숨기고, 자리표에 없는 것은 오른쪽 줄로
func _place_scene(ds: Array) -> void:
	var nid := GameState.current_node
	var at: Dictionary = ds[district]["at"]
	var hid: Array = ds[district].get("hid", [])
	var spare: Array = ds[district].get("spare", []).duplicate()
	var taken: Array = _fixed_rects()
	var loose := []
	var waiting := []  # 자리표에 없는 것: 정해진 것을 다 놓은 뒤 남는 자리에
	for box in [side_list, list]:
		for b in box.get_children():
			if b.has_meta("medal"):
				continue
			var key := String(b.get_meta("key", ""))
			if key == "?":
				b.visible = int(b.get_meta("d")) == district and not hid.is_empty()
				if b.visible:
					waiting.append([b, Vector2(hid[0][0], hid[0][1])])
				continue
			b.visible = key == "gate" or key == "story" or CityScenes.district_of(nid, key) == district
			if not b.visible:
				continue
			b.clip_text = false
			b.custom_minimum_size = Vector2(0, 64)
			b.add_theme_font_size_override("font_size", 28)
			b.reset_size()
			if at.has(key):
				_seat(b, Vector2(at[key][0], at[key][1]), taken)
			elif key == "gate":
				_seat(b, Vector2(1896.0, 770), taken)
			elif key == "story" or spare.is_empty():
				loose.append(b)
			else:
				var s: Array = spare.pop_front()
				waiting.append([b, Vector2(s[0], s[1])])
	for b in loose:  # 이야기 단추는 늘 오른쪽 맨 위
		_seat(b, Vector2(1896.0, 172), taken)
	for w in waiting:
		_seat(w[0], w[1], taken)
	for f in people.get_children():
		_seat(f, f.position, taken)


## 단추가 앉을 수 없는 자리: 이름 천, 오른쪽 위 둥근 단추, 구역 화살표, 지금 할 일
func _fixed_rects() -> Array:
	var out := [Rect2(0, 0, cloth.size.x - 24.0, 156), Rect2(1470, 0, 450, 160), Rect2(620, 0, 860, 96)]
	for a in arrows:
		if a.visible:
			out.append(Rect2(a.position, a.size))
	out.append(Rect2(0, 156, GOAL_W + 24.0, 62))
	return out


## 바라는 자리에 놓되, 먼저 놓인 것과 겹치면 가장 가까운 빈자리로 비킨다
func _seat(b: Control, want: Vector2, taken: Array) -> void:
	var top := Vector2(1896.0, 840.0) - b.size
	var p := Vector2(clampf(want.x, 16.0, top.x), clampf(want.y, 100.0, top.y))
	var best := p
	var far := INF
	for dy in range(-6, 7):
		for dx in range(-8, 9):
			var q := Vector2(clampf(p.x + dx * 60.0, 16.0, top.x), clampf(p.y + dy * 38.0, 100.0, top.y))
			var d := p.distance_squared_to(q)
			if d < far and not taken.any(func(r): return r.intersects(Rect2(q, b.size).grow(7.0))):
				far = d
				best = q
	b.position = best
	taken.append(Rect2(best, b.size))


## 왼쪽 시설 줄 · 오른쪽 명소·이야기 줄
func _place_columns(ds: Array) -> void:
	for box in [list, side_list]:
		var rows: Array = box.get_children().filter(func(b): return not b.has_meta("medal"))
		var n := 0
		for b in rows:
			var key := String(b.get_meta("key", ""))
			b.visible = ds.size() < 2 or key in ["gate", "story"] or (int(b.get_meta("d")) if key == "?" else CityScenes.district_of(GameState.current_node, key)) == district
			n += int(b.visible)
		var step := minf(76.0, 676.0 / maxf(1.0, n))
		var y := 168.0
		for b in rows:
			if not b.visible:
				continue
			var w := 380.0
			if b.get_meta("key", "") == "?":
				b.position = Vector2(1810 if box == side_list else 24, y)
			else:
				b.clip_text = true
				b.custom_minimum_size = Vector2(0, 0)
				b.add_theme_font_size_override("font_size", UiKit.fit(Assets.font_bold, b.text, 27 if step > 60.0 else 23, w - 116.0))
				b.size = Vector2(w, minf(64.0, step - 6.0))
				b.position = Vector2(20.0 if box == list else 1896.0 - w, y)
			y += step


## 이야기를 가진 사람(붉은 "!")과 오늘 만날 수 있는 사람들("…")을 고을 그림에 세운다. 누르면 바로 말을 건다
func _people(nid: String) -> void:
	var ds := CityScenes.districts(nid)
	if ds.is_empty():
		return
	var spots: Array = ds[district].get("npc", []).duplicate()
	var seen := {}  # 같은 얼굴을 두 번 세우지 않는다
	for a in EventSystem.actionable_here():
		var fac := FacilityMenu.story_fac(a)
		if fac == "" or CityScenes.district_of(nid, fac) != district or spots.is_empty():
			continue
		var eid := String(a["eid"])
		var why := String(a["block"])
		var who := String(a.get("stage", {}).get("who", "")).get_slice("@", 0).split(":")
		if who.size() < 3:
			continue
		var pid := DialogueSystem.npc_portrait_id(who[1], who[2])
		if seen.has(pid):
			continue
		seen[pid] = true
		_face(spots.pop_front(), Assets.portrait(pid), who[2], true, why, func():
			main._close_menu()
			main._event_stage(eid))
	for r in TownsfolkSystem.people_here():
		var role: Dictionary = r
		if spots.is_empty() or CityScenes.district_of(nid, TownsfolkSystem.fac_of(role)) != district or seen.has(TownsfolkSystem.portrait_id(role)):
			continue
		seen[TownsfolkSystem.portrait_id(role)] = true
		_face(spots.pop_front(), Assets.portrait(TownsfolkSystem.portrait_id(role)), String(role["name"]), false, "", func(): TownsfolkSystem.talk(role))


func _face(at: Array, t: Texture2D, who: String, call_you: bool, why: String, cb: Callable) -> void:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(at[0], at[1])
	b.size = Vector2(82, 82)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.tooltip_text = "%s — 말을 겁니다" % who if why == "" else "%s\n%s" % [who, why]
	b.disabled = why != ""
	b.draw.connect(func():
		var hot := b.is_hovered() and not b.disabled
		b.draw_circle(Vector2(41, 45), 41, Color(0, 0, 0, 0.3))
		b.draw_circle(Vector2(41, 41), 41, Color("ffe08a") if hot else Color("e2bf6d"))
		UiKit.draw_face(b, Vector2(41, 41), 37.0, t))
	b.pressed.connect(cb)
	var m := UiKit.badge("!" if call_you else "…")
	if not call_you:
		m.add_theme_stylebox_override("normal", UiKit.box(Color("fff8e4"), Color("7a5a2a"), 2, 16, 7, 0))
		m.add_theme_color_override("font_color", Color("4a3315"))
	m.position = Vector2(56, -14)
	b.add_child(m)
	people.add_child(b)


## 이어 갈 이야기: 목록을 거치지 않고 누르면 바로 대화가 시작된다
func _story_btn(a: Dictionary) -> void:
	var eid := String(a["eid"])
	var why := StoryFlow.blocked_why(a)
	var b := _btn(StoryFlow.label(a) if why == "" else why, func():
		main._close_menu()
		main._event_stage(eid), StoryFlow.icon(a), side_list, "story")
	b.disabled = why != ""
	b.tooltip_text = String(EventSystem.definition(eid).get("name", "")) + ("" if why == "" else "\n" + why)
	if why == "":
		UiKit.glow(b, true)
		_tag(b, UiKit.badge("!"), Vector2(-16, -14))


## 알고 있지만 아직 살피지 않은 유산은 두 곳까지 이름으로 바로 보인다(나머지는 [답사록 · 화첩]). 같은 이름의 명소가 있으면 그쪽에 맡긴다
func _heritage_btns(lms: Array) -> void:
	var crowded := DataDB.landmarks_at(GameState.current_node).size() >= 3  # 명소가 많은 큰 고을은 목록이 넘치므로 [답사록 · 화첩]에서만 본다
	var n := 0
	for h in HeritageSystem.status_at(GameState.current_node)["open"]:
		var hid := String(h["id"])
		var nm := String(h["name"])
		if crowded and not TutorialSystem.points_at(hid):
			continue
		if n >= 2 or HeritageSystem.lore_lock(hid) != "" or lms.any(func(lm): return hid in lm.get("heritage_ids", []) or String(lm.get("name", "")) in nm or nm in String(lm.get("name", ""))):
			continue
		n += 1
		var b := _btn("%s 살피기" % nm, func():
			main._close_menu()
			main._heritage_node(hid), Assets.fac_icon("pagoda"), side_list, hid)
		_tag(b, UiKit.seal("유\n산"), Vector2(-14, -16))


## 이름을 모르는 곳: 빛나는 붉은 "?"
func _unknown_btn(d: int) -> void:
	for b in side_list.get_children():
		if b.get_meta("key", "") == "?" and int(b.get_meta("d")) == d:
			return  # 한 구역에 하나만
	var b := Button.new()
	b.text = "?"
	b.focus_mode = Control.FOCUS_NONE
	UiKit.bold(b, 40)
	UiKit.ink(b, Color("fff7dc"))
	for st in ["normal", "hover", "pressed"]:
		var f := UiKit.box(Color("8c2413") if st == "normal" else Color("b5371f"), Color("ffe08a"), 3, 32, 0, 0)
		f.shadow_color = Color(1.0, 0.88, 0.54, 0.65)
		f.shadow_size = 16
		b.add_theme_stylebox_override(st, f)
	b.size = Vector2(62, 62)
	b.set_meta("key", "?")
	b.set_meta("d", d)
	b.tooltip_text = "아직 모르는 곳"
	b.pressed.connect(func(): main.toast_overlay.show_toast("아직 드러나지 않은 곳입니다. 주막에서 소문을 듣거나 사람들과 이야기해 보세요.", "info"))
	side_list.add_child(b)


func _medal_btn(text: String, icon: String, x: float, cb: Callable) -> Button:
	var b := UiKit.medal(text, Assets.ui_icon(icon), 88, 21)
	b.position = Vector2(x, 18)
	b.size = Vector2(150, 136)
	b.set_meta("medal", true)
	b.pressed.connect(cb)
	side_list.add_child(b)
	return b


## 단추 오른쪽 위에 붙이는 작은 표시(낙관·동그라미)
func _tag(b: Control, m: Control, off: Vector2) -> void:
	UiKit.tag(b, m, off)


## 이 글자의 단추가 다른 구역에 있으면 그 구역으로 가는 단추(안내 화살표가 대신 가리킨다). 없으면 null
func district_tab_for(text: String, exact: bool) -> Control:
	if not tabs.visible:
		return null
	for b in list.get_children():
		if (b.text == text) if exact else String(b.text).contains(text):
			var d := CityScenes.district_of(GameState.current_node, String(b.get_meta("key", "")))
			var bs: Array = tab_row.get_children().filter(func(c): return c is Button)
			return bs[d] if d != district and d < bs.size() else null
	return null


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
	var b := _btn(FacilitySystem.name_of(fid), func(): _open_or_close(cur_fac == fid, func(): main._open_facility(fid)), Assets.fac_icon(ikey), parent, fid)
	b.set_meta("is_open", func(): return cur_fac == fid)
	b.tooltip_text = String(FacilitySystem.DESC.get(fid, b.text))
	UiKit.glow(b, fid == cur_fac)


func _refresh_text() -> void:
	var n := DataDB.get_row(GameState.current_node)
	title.text = String(n.get("name", ""))
	sub.text = "%s\n%s · %s" % [String(n.get("type_label", "")), GameState.clock_text(), GameState.solar_term()]
	_fit_cloth(sub.visible == false)


## 천의 크기를 이름 길이에 맞춘다. 창이 열려 있으면 왼쪽 줄 폭(400) 안으로 줄이고 이름만 남긴다
func _fit_cloth(small: bool) -> void:
	var f := UiKit.brush()
	var fs := UiKit.fit(f, title.text, 104, 250.0 if small else 330.0)
	title.add_theme_font_size_override("font_size", fs)
	var tw := f.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	title.size = Vector2(tw + 8, 136)
	sub.visible = not small
	sub.position = Vector2(64 + tw + 26, 0)
	sub.reset_size()
	sub.size.y = 136
	cloth.size = Vector2(64 + tw + 116 if small else sub.position.x + sub.size.x + 116, 136)
	tabs.reset_size()
	tabs.position.x = clampf(cloth.position.x + cloth.size.x + 14.0, 600.0, maxf(600.0, 1500.0 - tabs.size.x))


func _btn(text: String, cb: Callable, icon: Texture2D, parent: Control, key: String) -> Button:
	var b := UiKit.label(text, icon)
	b.tooltip_text = text
	b.set_meta("key", key)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _leave() -> void:
	main._close_menu()
	GameState.inside_node = false
	GameState.note("성 밖으로 나왔습니다 — %s 외곽" % DataDB.display_name(GameState.current_node))
	var tip := TutorialSystem.tip("field")
	if tip != "":
		GameState.note(tip)
	GameState.stats_changed.emit()
