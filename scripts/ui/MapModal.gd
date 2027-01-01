class_name MapModal
extends Control
## 대동여지도 인터랙티브 모달 (완전판 1.2)
##  · 마우스 휠 100~300% 줌(커서 기준) + 좌클릭 드래그 팬
##  · 거점 자석 흡착: 커서가 노드 반경 3.8%(화면 폭 기준) 이내면 가장 가까운 노드로 깃발 흡착
##  · 목적지 지정 시 흐르는 주황 점선 경로 + 예상 행군 거리(리)·소요 시간·뱃삯 표시 → [행군 시작]
##  · [전국 지도] 토글: 17권역 조망, 권역 클릭 시 그 권역 대표 거점(hub)을 목적지로
## 닫혀 있을 때 visible=false · process_mode=DISABLED (완전판 11.3)

signal travel_requested(dest: String, by_pass: bool)  ## by_pass: 고갯길로 질러간다(카드에서 골랐을 때만)
signal fast_travel_requested(dest: String)
signal free_travel_requested(pts: PackedVector2Array, dest_node: String)  ## 자유 이동(오른쪽 클릭)

var traveler: TravelController
var font: Font
const OPEN_ZOOM := 2.0        ## 지도를 열 때 배율(현재 위치 중심)
const NAMES_ZOOM := 1.5       ## 이보다 작게 보면 도시·역참·목적지 이름만
const FOG_COLOR := Color(1, 1, 1, 1)  ## 아직 안 가 본 곳. 옅게 만드는 일은 MapSheet 가 한다
const M := 92.0                ## 머리글·아래 단추의 좌우 여백
const HEAD_Y := 64.0           ## 머리글 줄의 가운데
const CREAM := Color(0.97, 0.92, 0.79)      ## 글씨 둘레를 비우는 한지 빛
const INJU := Color(0.77, 0.14, 0.09)       ## 붉은 인주
const ROADS := {"road": Color(0.59, 0.23, 0.13, 0.85), "mountain": Color(0.42, 0.24, 0.12, 0.85), "water": Color(0.12, 0.36, 0.46, 0.85), "trail": Color(0.5, 0.32, 0.18, 0.75)}
var sheet: MapSheet
var _fog_tex: ImageTexture
var _fog_key := ""
var _stamp_key := ""
var _stamp_st: Dictionary = {}
var zoom := 1.0
var pan := Vector2.ZERO
var dragging := false
var drag_moved := 0.0
var snap_node := ""
var dest := ""
var path: Array = []
var free_pts: PackedVector2Array = PackedVector2Array()  ## 자유 이동 경로 미리보기
var _runs: Dictionary = {}  ## 길 미리보기 구간 -> [[시작, 끝, 산길인가]] (한 번만 잰다)
var free_target: Vector2 = Vector2.INF
var overworld := false
var t := 0.0
var region_view := ""
var filter_mode := "all"   ## all | heritage | quest | market
const VIEW := Rect2(64, 112, 1792, 818)  ## 종이 여백 안쪽(지도가 보이는 곳). ui/kit/map_frame.png 를 만드는 tools/art/make_hanji_map.py 와 같아야 한다
const PAPER := Color(0.91, 0.85, 0.70)
var filter_btn: Button
var ow_btn: Button
var go_btn: Button
var buttons: HBoxContainer
var info: Label
var card: PanelContainer      ## 목적지 카드(고르면 오른쪽에 뜸)
var card_title: Label
var card_body: VBoxContainer  ## 거리·시간·길 줄(앞에 그림)
var card_go: Button
var card_pass_body: Label     ## 고갯길 지름길 안내(있을 때만)
var card_pass_go: Button
var pass_text := ""           ## 고갯길로 질러갈 수 있으면 그 안내, 없으면 ""
var _card_key := ""
var _labels: Array = []       ## 이번 프레임에 그릴 이름표 [우선순위, 위치, 이름, 꼬리표, 꼬리표색]


func _ready() -> void:
	font = (Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 아래 줄: 왼쪽 = 지도 보기, 오른쪽 = 떠나기. 단추 크기는 모두 같다
	sheet = MapSheet.new()
	sheet.size = Vector2(1920, 1080)
	add_child(sheet)
	buttons = HBoxContainer.new()
	buttons.position = Vector2(M, 980)
	buttons.size = Vector2(1920 - M * 2, 66)
	buttons.add_theme_constant_override("separation", 18)
	add_child(buttons)
	info = Label.new()
	info.position = Vector2(M + 4, 934)
	info.add_theme_font_size_override("font_size", 24)
	info.add_theme_color_override("font_color", UiKit.INK)
	add_child(info)
	_btn("현 위치", Assets.ui_icon("compass"), _center_here)
	ow_btn = _btn("전국 지도", Assets.act_icon("map"), _toggle_ow)
	filter_btn = _btn("모두 보기", Assets.node_marker("city"), _cycle_filter)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_child(gap)
	_btn("역참 이동", Assets.node_marker("station"), _fast).tooltip_text = "고른 곳까지 역참 말로 빠르게 갑니다"
	go_btn = _btn("행군 시작", Assets.act_icon("fast"), _go)
	var shut := Button.new()
	shut.text = "닫기 ✕"
	shut.focus_mode = Control.FOCUS_NONE
	shut.add_theme_font_size_override("font_size", 24)
	shut.position = Vector2(1920 - M - 132, HEAD_Y - 23)
	shut.size = Vector2(132, 46)
	shut.pressed.connect(close)
	add_child(shut)
	_build_card()
	GameState.stats_changed.connect(_on_state_changed)
	close()


func _btn(text: String, icon: Texture2D, cb: Callable) -> Button:
	var b := UiKit.label(text, icon)
	b.custom_minimum_size = Vector2(270, 66)
	b.pressed.connect(cb)
	buttons.add_child(b)
	return b


func _build_card() -> void:
	card = PanelContainer.new()
	card.position = Vector2(1920 - M - 450, 122)
	card.custom_minimum_size = Vector2(450, 0)
	card.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	card_title = Label.new()
	Assets.title(card_title, 40)
	card_title.add_theme_color_override("font_color", Color(0.42, 0.18, 0.04))
	card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_title.custom_minimum_size = Vector2(350, 0)
	v.add_child(card_title)
	card_body = VBoxContainer.new()
	card_body.add_theme_constant_override("separation", 8)
	v.add_child(card_body)
	card_go = Button.new()
	card_go.text = "여기로 가기 ▶"
	card_go.custom_minimum_size = Vector2(350, 84)
	card_go.add_theme_font_size_override("font_size", 32)
	card_go.pressed.connect(_go)
	v.add_child(card_go)
	card_pass_body = Label.new()
	card_pass_body.add_theme_font_size_override("font_size", 23)
	card_pass_body.add_theme_color_override("font_color", Color(0.45, 0.13, 0.05))
	card_pass_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_pass_body.custom_minimum_size = Vector2(350, 0)
	v.add_child(card_pass_body)
	card_pass_go = Button.new()
	card_pass_go.text = "고개로 질러가기 ▶"
	card_pass_go.custom_minimum_size = Vector2(350, 72)
	card_pass_go.add_theme_font_size_override("font_size", 29)
	card_pass_go.pressed.connect(_go_pass)
	v.add_child(card_pass_go)
	var cancel := Button.new()
	cancel.text = "선택 취소"
	cancel.custom_minimum_size = Vector2(350, 52)
	cancel.pressed.connect(_clear_dest)
	v.add_child(cancel)
	card.hide()
	add_child(card)


var clue_at := ""  ## 방향 단서의 기준 고을(지도에 고리 표시)


func _clear_dest() -> void:
	clue_at = ""
	pass_text = ""
	dest = ""
	path = []
	free_pts = PackedVector2Array()
	free_target = Vector2.INF
	info.text = ""
	_dirty = true


## 목적지를 고른 상태면 카드에 이름·거리·시간을 크게 보여 준다(내용은 아래 안내 줄과 같음)
func _refresh_card() -> void:
	var way: bool = clue_at != "" and dest == "" and free_pts.is_empty()  # 숨은 곳의 길 안내: 이름과 방향만, 출발 단추는 없음
	var has: bool = not overworld and (way or free_pts.size() >= 2 or (dest != "" and not path.is_empty()))
	card_go.visible = not way
	var by_pass := pass_text != "" and dest != "" and not path.is_empty()
	var key := "%s|%s|%s|%s" % [has, dest, info.text, pass_text if by_pass else ""]
	if key == _card_key:
		return
	_card_key = key
	card.visible = has
	info.visible = not has  # 같은 내용을 두 번 보이지 않는다
	UiKit.glow(go_btn, has and not way)
	_dirty = true
	if not has:
		return
	var parts := info.text.split(" │ ")
	card_title.text = DataDB.display_name(dest) if dest != "" else parts[0].trim_prefix("목적지 ")
	for c in card_body.get_children():
		card_body.remove_child(c)
		c.queue_free()
	for i in range(1, parts.size()):
		if not parts[i].begins_with("오른쪽 클릭"):
			card_body.add_child(_card_row(parts[i]))
	card_go.text = "관도로 돌아가기 ▶" if by_pass else "여기로 가기 ▶"
	card_pass_body.visible = by_pass
	card_pass_go.visible = by_pass
	card_pass_body.text = pass_text
	card.reset_size()


## 카드 한 줄: 무엇을 적은 줄인지 그림으로 알린다
func _card_row(text: String) -> HBoxContainer:
	var ic: Texture2D = Assets.node_marker("scenic")  # 길 생김새
	if text.contains("소요"):
		ic = Assets.act_icon("endturn")
	elif text.contains("걸어서") or text.contains("행군"):
		ic = Assets.act_icon("fast")
	elif text.contains("뱃삯"):
		ic = Assets.tex("res://assets/ui/stat/coin.png")
	elif text.contains("거쳐"):
		ic = Assets.node_marker("town")
	elif text.contains("들은 길") or text.contains("지도에는"):
		ic = Assets.act_icon("search")
	elif text.contains("뱃길"):
		ic = Assets.fac_icon("ferry")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var pic := TextureRect.new()
	pic.texture = ic
	pic.custom_minimum_size = Vector2(38, 38)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(pic)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 24)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 38)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return row


func _cycle_filter() -> void:
	var order := ["all", "heritage", "quest", "market"]
	filter_mode = order[(order.find(filter_mode) + 1) % order.size()]
	filter_btn.text = {"all": "모두 보기", "heritage": "남은 유산", "quest": "퀘스트", "market": "장터"}[filter_mode]
	filter_btn.get_node("Icon").texture = {"all": Assets.node_marker("city"), "heritage": Assets.fac_icon("pagoda"),
		"quest": Assets.act_icon("quest"), "market": Assets.fac_icon("market")}[filter_mode]
	_dirty = true


func focus_node(nid: String) -> void:
	nid = DataDB.node_of(nid)
	if nid == "":
		open()
		return
	var reg := DataDB.region_of_node(nid)
	open()
	overworld = false
	if reg != "":
		region_view = reg
	_vis_key = ""
	if HiddenSystem.is_off_map(nid):  # 아직 못 찾은 숨은 곳: 자리를 짚어 주지 않고, 기준이 되는 고을을 가운데 두고 글로만 알려 준다
		_clear_dest()
		var docks: Array = DataDB.neighbors(nid).filter(func(l): return String(l["kind"]) == "ferry").map(func(l): return String(l["to"])) if bool(DataDB.get_row(nid).get("by_sea", false)) else []
		if not docks.is_empty():  # 섬: 걸어서는 못 가므로 배가 뜨는 나루를 가운데 두고 뱃길을 알려 준다
			clue_at = String(docks[0])
			region_view = DataDB.region_of_node(clue_at)
			info.text = "%s │ %s │ 나루터의 [뱃길 선택]에서 고르면 배로 건너갑니다" % [DataDB.display_name(nid), HiddenSystem.clue_text(nid)]
			_center_on(clue_at)
			return
		clue_at = HiddenSystem.clue_anchor(nid)
		info.text = "%s │ 들은 길: %s │ 지도에는 없는 곳입니다. 그 부근 빈 땅을 오른쪽 클릭해 걸어가면 눈에 띕니다" % [DataDB.display_name(nid), HiddenSystem.clue_text(nid)]
		_center_on(clue_at if clue_at != "" else String(DataDB.get_row(reg).get("hub", nid)))
		return
	_select(nid)
	_center_on(nid)


func open() -> void:
	_vis_key = ""
	_targets_dirty = true
	_booms_dirty = true
	_dirty = true
	clue_at = ""
	if traveler == null or not traveler.moving:  # 지난번에 걸어온 길이 남아 있으면 [여기로 가기]가 떠난 고을로 되돌려 보낸다
		_clear_dest()
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	overworld = false  # 열 때는 늘 지금 있는 권역, 주인공 자리가 가운데
	region_view = GameState.current_region
	Assets.preload_async(Assets.hanji_path(region_view))
	Assets.preload_async(Assets.hanji_path(""))  # [전국 지도]를 누를 때 기다리지 않게 지도를 보는 동안 읽어 둔다
	_center_here()
	move_to_front()


func close() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func _map_size() -> Vector2:
	var ms: Array = DataDB.docs.get("regions.json", {}).get("map_size", [3840, 2160])
	return Vector2(float(ms[0]), float(ms[1]))


func _base_scale() -> float:
	var ms := _map_size()
	return minf(VIEW.size.x / ms.x, VIEW.size.y / ms.y)


func _to_screen(p: Vector2) -> Vector2:
	return p * _base_scale() * zoom + pan


func _to_map(s: Vector2) -> Vector2:
	return (s - pan) / maxf(0.0001, _base_scale() * zoom)


func _ow_screen(region_id: String) -> Vector2:
	var p: Array = DataDB.get_row(region_id).get("overworld_pos", [0.5, 0.5])
	return _ow_rect().position + Vector2(float(p[0]), float(p[1])) * _ow_rect().size


## 전국 지도 그림이 놓이는 자리(테두리 안 가운데)
func _ow_rect() -> Rect2:
	var h := VIEW.size.y - 50.0  # 아래 여백에 제주도가 묻히지 않게 조금 올린다
	return Rect2(Vector2(VIEW.get_center().x - h * 0.35, VIEW.position.y), Vector2(h * 0.7, h))


func _center_here() -> void:
	zoom = float(DataDB.overview.get("movement", {}).get("open_zoom", OPEN_ZOOM))
	region_view = GameState.current_region
	var here := traveler.pos if traveler and traveler.moving else GameState.here_pos()
	pan = VIEW.get_center() - here * _base_scale() * zoom
	_clamp_pan()
	_dirty = true


## 확대한 지도가 화면 밖 빈 곳을 보이지 않게(지도가 화면보다 작은 축은 가운데)
func _clamp_pan() -> void:
	var m := _map_size() * _base_scale() * zoom
	for axis in 2:
		if m[axis] <= VIEW.size[axis]:
			pan[axis] = VIEW.position[axis] + (VIEW.size[axis] - m[axis]) / 2.0
		else:
			pan[axis] = clampf(pan[axis], VIEW.end[axis] - m[axis], VIEW.position[axis])


func _toggle_ow() -> void:
	overworld = not overworld
	_dirty = true


var _vis_cache: Array = []
var _vis_key := ""
var _dirty := true
var _targets_dirty := true
var _cached_targets: Array = []
var _booms_dirty := true
var _cached_boom_regions: Dictionary = {}


func _on_state_changed() -> void:
	_targets_dirty = true
	_booms_dirty = true
	_vis_key = ""
	_dirty = true


## 지금 할 일이 있는 거점들(지도가 닫혀 있어도 새로 센다)
func targets_now() -> Array:
	_targets_dirty = true
	return _get_targets()


func _get_targets() -> Array:
	if _targets_dirty:
		_targets_dirty = false
		_cached_targets = []
		var pq := GameState.tracked_quest_id
		if pq != "" and GameState.active_quests.has(pq):
			_cached_targets.append(DataDB.node_of(RouteQueue.current_target(pq)))
		elif not GameState.active_quests.is_empty():
			var first_q := String(GameState.active_quests.keys()[0])
			_cached_targets.append(DataDB.node_of(RouteQueue.current_target(first_q)))
		for eid in GameState.events_state.keys():
			if EventSystem.is_active(eid):
				_cached_targets.append(String(EventSystem.current_stage(eid).get("node", "")))
			elif EventSystem.is_offered(eid):
				_cached_targets.append(EventSystem.offer_node(eid))
	return _cached_targets


func _get_boom_regions() -> Dictionary:
	if _booms_dirty:
		_booms_dirty = false
		_cached_boom_regions = {}
		for b in GameState.market_booms:
			_cached_boom_regions[String(b.get("region", ""))] = true
		for f in MarketEventSystem.active_fairs(""):
			_cached_boom_regions[String(f.get("region", ""))] = true
	return _cached_boom_regions


func _visible_nodes() -> Array:  # [P4] 매 프레임 필터링 대신 키(권역·발견·'?' 수)가 바뀔 때만
	var key := "%s|%d|%d" % [region_view, GameState.discovered.size(), GameState.spotted.size()]
	if key != _vis_key:
		_vis_key = key
		_vis_cache = DataDB.nodes_in(region_view).filter(func(n): return GameState.node_visible(n["id"]) or HiddenSystem.is_spotted(n["id"]))
	return _vis_cache


var _ow_hover := ""  ## 전국 지도에서 마우스가 올라가 있는 권역


func _process(delta: float) -> void:
	_refresh_card()
	ow_btn.text = "고장 지도" if overworld else "전국 지도"
	var need_anim := (not path.is_empty()) or (free_pts.size() >= 2) or (traveler != null and traveler.moving)
	if need_anim:
		t += delta
		_dirty = false
		queue_redraw()
	elif _dirty:
		_dirty = false
		queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.pressed and not VIEW.has_point(ev.position):  # 테두리 위는 지도가 아니다
			accept_event()
			return
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var z: Array = DataDB.overview.get("movement", {}).get("zoom", [1.0, 3.0])
			var before := _to_map(ev.position)
			zoom = clampf(zoom * (1.1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), float(z[0]), float(z[1]))
			pan = ev.position - before * _base_scale() * zoom
			_clamp_pan()
			_dirty = true
			accept_event()
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed and not overworld:
			_right_click(ev.position)  # 오른쪽 클릭 = 그 자리로 바로 이동
			_dirty = true
			accept_event()
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				dragging = true
				drag_moved = 0.0
			else:
				var was := dragging  # 테두리에서 누르기 시작한 것은 고르기로 치지 않는다
				dragging = false
				if was and drag_moved < 8.0:
					_click(ev.position)
			_dirty = true
			accept_event()
	elif ev is InputEventMouseMotion:
		if dragging and not overworld:
			pan += ev.relative
			_clamp_pan()
			drag_moved += ev.relative.length()
			_dirty = true
		var prev_snap := snap_node
		_update_snap(ev.position)
		if snap_node != prev_snap:
			_dirty = true
		if overworld:  # 마우스를 올린 권역이 바뀌면 쌀값·고장 도장을 다시 그린다
			var hov := ""
			for r in DataDB.regions():
				if _ow_screen(r["id"]).distance_to(ev.position) < 36.0:
					hov = String(r["id"])
			if hov != _ow_hover:
				_ow_hover = hov
				_dirty = true


func _update_snap(mp: Vector2) -> void:
	snap_node = ""
	if overworld or not VIEW.has_point(mp):
		return
	var r := float(DataDB.overview.get("movement", {}).get("snap_radius_ratio", 0.038)) * size.x
	var best := r
	for n in _visible_nodes():
		var d := _to_screen(DataDB.node_pos(n["id"])).distance_to(mp)
		if d <= best:
			best = d
			snap_node = n["id"]


func _click(mp: Vector2) -> void:
	if overworld:
		for r in DataDB.regions():
			if _ow_screen(r["id"]).distance_to(mp) < 36:
				region_view = String(r["id"])
				overworld = false
				_select(String(r["hub"]))
				_center_on(String(r["hub"]))
				return
		return
	if snap_node != "":
		_select(snap_node)


## 오른쪽 클릭: 노드 가까이면 그 노드로, 아니면 클릭한 땅으로 지형 길찾기 후 곧바로 행군
func _right_click(mp: Vector2) -> void:
	if region_view != GameState.current_region:
		if snap_node != "":  # 다른 권역은 길(간선)로
			_select(snap_node)
			_go()
		return
	var target := DataDB.node_pos(snap_node) if snap_node != "" else _to_map(mp)
	var go_node := snap_node
	if snap_node != "" and HiddenSystem.is_spotted(snap_node):
		go_node = ""  # '?' 는 그 자리(들판)까지 걸어가 도착 시 발견 판정
	if snap_node == "" and not FreePath.walkable(region_view, target):
		info.text = "그곳은 바다·강·절벽이라 디딜 수 없습니다 (강은 다리·나루·여울목에서만 건넙니다)"
		return
	var pts := FreePath.find(region_view, _walk_from(), target)
	if pts.size() < 2:
		if snap_node != "":  # 지형 길이 없으면(섬 건너기 등) 기존 길·뱃길로
			_select(snap_node)
			_go()
		else:
			info.text = "강·바다에 막혀 걸어갈 길이 없습니다 — 지도의 다리·나루·여울목 표시를 찾으세요"
		return
	free_pts = pts
	free_target = target
	dest = go_node
	path = []
	free_travel_requested.emit(pts, go_node)
	close()


## 왼쪽 클릭 미리보기(자유 이동 경로 계산만, 행군은 [행군 시작])
func _preview_free(target: Vector2, nid: String) -> void:
	free_pts = FreePath.find(region_view, _walk_from(), target)
	free_target = target
	if free_pts.size() < 2:
		free_pts = PackedVector2Array()
		return
	var look := TravelSystem.route_outlook(region_view, free_pts)
	var li := float(look["li"])
	var eta := int(look["minutes"])
	var nm := "들판" if nid == "" else ("미발견 은닉지 (근처 탐색 필요)" if not GameState.node_visible(nid) else DataDB.display_name(nid))  # [M6]
	info.text = "목적지 %s │ 걸어서 약 %.0f리 │ 소요 약 %d시간 %d분 │ %s │ 오른쪽 클릭 = 바로 출발" % [nm, li, eta / 60, eta % 60, TravelSystem.route_note(float(look["mountain_li"]))]


## 지금 서 있는(걷는 중이면 걷고 있는) 자리
func _walk_from() -> Vector2:
	return traveler.pos if traveler and traveler.moving else GameState.here_pos()


var _mark: Control


## 안내 화살표가 가리킬 거점 자리. 지도가 닫혔거나 이미 그곳을 골랐으면 null (화면 밖이면 그쪽 가장자리)
func guide_mark(nid: String) -> Control:
	if not visible or overworld or dest == nid or DataDB.region_of_node(nid) != region_view:
		return null
	if _mark == null:
		_mark = Control.new()
		_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mark.size = Vector2(72, 72)
		add_child(_mark)
	var at := _to_screen(DataDB.node_pos(nid))
	_mark.position = at.clamp(VIEW.position + Vector2(40, 60), VIEW.end - Vector2(40, 30)) - _mark.size / 2.0
	return _mark


func _center_on(nid: String) -> void:
	pan = VIEW.get_center() - DataDB.node_pos(nid) * _base_scale() * zoom
	_clamp_pan()
	_dirty = true


func _select(nid: String) -> void:
	_dirty = true
	clue_at = ""
	pass_text = ""
	dest = nid
	if HiddenSystem.is_spotted(nid):  # '?' 는 이름 대신 조건
		_preview_free(DataDB.node_pos(nid), "")
		info.text = "「?」 %s │ 오른쪽 클릭 = 그곳으로 가기" % HiddenSystem.status_text(nid)
		dest = ""
		return
	free_pts = PackedVector2Array()
	if region_view == GameState.current_region and DataDB.region_of_node(nid) == GameState.current_region:
		_preview_free(DataDB.node_pos(nid), nid)  # 같은 권역은 지형을 따라 자유 이동
		if free_pts.size() >= 2:
			path = []
			return
	path = TravelSystem.find_path(GameState.current_node, dest)
	if path.is_empty() and dest != GameState.current_node:
		info.text = "%s — 가는 길이 없습니다 (아직 못 찾은 길이거나, 배가 있어야 하거나, 길이 막혔습니다)" % DataDB.display_name(dest)
		return
	var li := TravelSystem.path_li(path)
	var fare := TravelSystem.path_fare(path)
	var eta := TravelSystem.eta_minutes(path)
	info.text = "목적지 %s │ 예상 행군 %.0f리 │ 소요 약 %d시간 %d분 │ %s │ 뱃삯 %d냥 │ %d곳을 거쳐 감" % [DataDB.display_name(dest), li, eta / 60, eta % 60, TravelSystem.route_note(TravelSystem.legs_mountain_li(path)), fare, path.size()]
	pass_text = _pass_offer(eta)


## 고갯길로 질러가면 더 빠를 때 그 안내(거리·시간·길목의 적·채비), 아니면 ""
func _pass_offer(road_eta: int) -> String:
	var short := TravelSystem.find_path(GameState.current_node, dest, true)
	var ids := PassSystem.in_legs(short)
	var eta := TravelSystem.eta_minutes(short)
	if ids.is_empty() or eta >= road_eta:
		return ""
	var out := PackedStringArray(["지름길 %.0f리 · 약 %d시간 %d분 (%s 빠름)" % [TravelSystem.path_li(short), eta / 60, eta % 60, "%d시간" % ((road_eta - eta) / 60) if road_eta - eta >= 60 else "%d분" % (road_eta - eta)]])
	for id in ids:
		out.append_array(PassSystem.card_lines(id))
	return "\n".join(out)


func _go_pass() -> void:
	if dest == "" or pass_text == "":
		return
	travel_requested.emit(dest, true)
	close()


func _go() -> void:
	if free_pts.size() >= 2:
		var pts := FreePath.find(GameState.current_region, _walk_from(), free_target)  # 고른 뒤 걸어온 만큼 자리가 바뀌었을 수 있다
		if pts.size() >= 2:
			free_travel_requested.emit(pts, dest)
			close()
		return
	if dest == "" or path.is_empty():
		info.text = "지도에서 가고 싶은 곳을 먼저 누르세요"
		return
	travel_requested.emit(dest, false)
	close()


func _fast() -> void:
	if dest == "":
		return
	fast_travel_requested.emit(dest)
	close()


func _unhandled_key_input(ev: InputEvent) -> void:
	if visible and ev.pressed and (ev.keycode == KEY_M or ev.keycode == KEY_ESCAPE):
		close()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------ 그리기
func _draw() -> void:
	if overworld:
		_draw_overworld()
	else:
		_draw_region()
	_draw_frame()
	if overworld:
		_draw_ow_stamps()


var _frame_tex: Texture2D = UiKit.tex("map_frame")
var _brush: Font = UiKit.brush()


## 한지 여백과 머리글(붓으로 쓴 고장 이름 · 붉은 낙관 · 둘러본 곳 몇 % · 도장 몇 개), 아래 안내 한 줄
func _draw_frame() -> void:
	if _frame_tex:
		draw_texture_rect(_frame_tex, Rect2(Vector2.ZERO, size), false)
	else:
		for r in [Rect2(0, 0, size.x, VIEW.position.y), Rect2(0, VIEW.end.y, size.x, size.y - VIEW.end.y), Rect2(0, 0, VIEW.position.x, size.y), Rect2(VIEW.end.x, 0, size.x - VIEW.end.x, size.y)]:
			draw_rect(r, PAPER)
	var tf: Font = Assets.font_title if Assets.font_title else font
	var title := "전국 지도" if overworld else DataDB.display_name(region_view)
	var x := _written(_brush if _brush else tf, M, title, 78) + 24.0
	var mark := "팔도" if overworld else title.substr(0, 2)  # 낙관: 고장 이름 두 글자를 세로로
	draw_style_box(_seal_box, Rect2(x, HEAD_Y - 26, 48, 52))
	for i in mark.length():
		draw_string(tf, Vector2(x, HEAD_Y - 4 + i * 23), mark[i], HORIZONTAL_ALIGNMENT_CENTER, 48, 21, Color(0.99, 0.93, 0.8))
	x += 70.0
	if not overworld:
		x = _written(tf, x, "둘러본 곳 %d%%" % MapRecord.percent(region_view), 25) + 34.0
		x = _written(tf, x, "도장", 25) + 12.0
		var got := RegionStamps.earned(region_view)
		for i in 4:  # 고장 도장: 받은 만큼 붉게 찍힌다
			var c := Vector2(x + 14.0 + i * 36.0, HEAD_Y)
			if i < got:
				draw_circle(c, 14, INJU)
			_ring(c, 14, INJU if i < got else Color(INJU, 0.55), 2.0)
		if MapRecord.hidden_all_found(region_view):  # 숨은 곳까지 다 찾은 고장: 금빛 낙관
			var gx := x + 164.0
			draw_style_box(_gold_box, Rect2(gx, HEAD_Y - 20, 178, 40))
			draw_string(tf, Vector2(gx, HEAD_Y + 8), "숨은 곳 다 찾음", HORIZONTAL_ALIGNMENT_CENTER, 178, 22, UiKit.INK)
	if info.visible and info.text != "":
		return
	var tip := "고장을 누르면 그곳의 큰 고을까지 가는 길을 잡습니다 · 마우스를 올리면 도장이 보입니다" if overworld else "가고 싶은 곳을 누르세요 · 오른쪽 클릭 = 바로 출발 · 휠 = 크게 보기 · 끌기 = 옮겨 보기"
	if card.visible:
		tip = "[여기로 가기]를 누르면 떠납니다" if card_go.visible else "이 부근을 걸어서 찾아보세요"
	draw_string(font, Vector2(M + 4, 960), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiKit.INK)


## 머리글 한 토막을 먹빛으로 쓴다. 다음 글이 올 x 를 돌려준다
func _written(f: Font, x: float, text: String, fs: int) -> float:
	var y := HEAD_Y + (f.get_ascent(fs) - f.get_descent(fs)) / 2.0
	draw_string(f, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.INK)
	return x + f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


var _seal_box: StyleBoxFlat = UiKit.box(INJU, INJU.darkened(0.12), 1, 5, 0, 0)
var _gold_box: StyleBoxFlat = UiKit.box(Color("e3bd68"), Color("9a6f22"), 2, 5, 0, 0)


## 붓으로 돌린 동그라미: 두께와 반지름이 조금씩 흔들린다
func _ring(c: Vector2, r: float, col: Color, w: float) -> void:
	var n := maxi(24, int(r * 1.4))
	for pass_i in (2 if w >= 3.0 else 1):
		var pts := PackedVector2Array()
		for i in n + 1:
			var a := TAU * i / n
			var rr := r + sin(a * 3.0 + pass_i * 2.1 + r) * w * 0.22 + sin(a * 7.0 + pass_i) * w * 0.12
			pts.append(c + Vector2.from_angle(a) * rr)
		draw_polyline(pts, col, w * (1.0 if pass_i == 0 else 0.6), true)


func _draw_overworld() -> void:
	sheet.lay(Assets.tex(Assets.hanji_path("")), _ow_rect(), null, Vector2.ONE)
	for r in DataDB.regions():
		for nb in r["adjacent"]:
			if String(r["id"]) < String(nb):
				_draw_road(_ow_screen(r["id"]), _ow_screen(nb), ROADS["road"])
	var boom_regs := _get_boom_regions()
	var used: Array[Rect2] = []
	for r in DataDB.regions():
		used.append(Rect2(_ow_screen(r["id"]) - Vector2(16, 16), Vector2(32, 32)))
	var mouse := get_local_mouse_position()
	for r in DataDB.regions():
		var p := _ow_screen(r["id"])
		var cur: bool = r["id"] == GameState.current_region
		var boom := boom_regs.has(String(r["id"]))
		_ow_dot(p, cur, boom)
		# 쌀값은 현재 권역·장시 권역·마우스를 올린 곳만 — 모두 쓰면 이름이 겹쳐 못 읽음
		var detail: bool = cur or boom or p.distance_to(mouse) < 36.0
		var label := String(r["name"]) + (" · 쌀 %d냥" % int(r["rice_price"]) if detail else "") + (" ★장시" if boom else "")
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		var spot := p + Vector2(22, 8)
		for off in [Vector2(22, 8), Vector2(-w - 22, 8), Vector2(10, -22), Vector2(10, 40), Vector2(-w - 10, -22), Vector2(-w - 10, 40)]:
			var q := Rect2(p + off + Vector2(0, -22), Vector2(w, 28))
			if not used.any(func(u: Rect2): return u.intersects(q)):
				spot = p + off
				break
		used.append(Rect2(spot + Vector2(0, -22), Vector2(w, 28)))
		_inked(spot, label, 23)
	# 왼쪽 빈 바다: 표시 뜻
	var lx := VIEW.position.x + 60.0
	var ly := VIEW.position.y + 90.0
	for k in [[true, false, "지금 있는 고장"], [false, false, "다른 고장"], [false, true, "큰 장이 선 고장"]]:
		_ow_dot(Vector2(lx, ly), k[0], k[1])
		_inked(Vector2(lx + 36, ly + 9), k[2], 25)
		ly += 54.0


## 전국 지도의 고장 표시: 종이 빛 동그라미에 먹 테, 지금 있는 고장은 붉은 인주
func _ow_dot(p: Vector2, here: bool, boom: bool) -> void:
	draw_circle(p, 13, INJU if here else Color(1.0, 0.96, 0.86))
	_ring(p, 14, Color(0.29, 0.17, 0.08), 3.0)
	if not here:
		draw_circle(p, 5, Color(0.29, 0.17, 0.08))
	if here:
		_ring(p, 22, INJU, 3.5)
	if boom:
		_ring(p, 28 if here else 21, Color(0.88, 0.62, 0.1), 3.5)


## 종이에 쓴 먹 글씨. 둘레를 한지 빛으로 비워 그림 위에서도 읽힌다
func _inked(at: Vector2, text: String, fs: int, col := Color(0.17, 0.1, 0.05)) -> void:
	var f: Font = Assets.font_title if Assets.font_title else font
	draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(CREAM, 0.95))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw_ow_stamps() -> void:
	var mouse := get_local_mouse_position()
	for r in DataDB.regions():
		if _ow_screen(r["id"]).distance_to(mouse) < 36.0:
			_draw_stamps(String(r["id"]), _ow_screen(r["id"]) + Vector2(40, 40))
			break


func _draw_region() -> void:
	_draw_base_map()
	var vis := {}
	for n in _visible_nodes():
		vis[n["id"]] = n
	_draw_paths(vis)
	_draw_crossings()
	_draw_route_preview()
	var targets := _get_targets()
	for n in vis.values():
		_draw_node(n, targets)
	_draw_labels()
	var here := traveler.pos if traveler and traveler.moving else GameState.here_pos()
	if region_view == GameState.current_region:  # 지금 있는 곳: 붉은 인주 동그라미. 거점이 아닌 길 위면 점도 찍는다
		var hp := _to_screen(here)
		if not vis.values().any(func(n): return DataDB.node_pos(n["id"]).distance_to(here) < 6.0):
			draw_circle(hp, 9, INJU)
			_ring(hp, 17.0, INJU, 3.5)
		else:
			_ring(hp, _mark_r() + 13.0, INJU, 4.5)
	if snap_node != "":  # 흡착 깃발 커서
		var sp := _to_screen(DataDB.node_pos(snap_node))
		draw_line(sp, sp + Vector2(0, -42), Color(0.2, 0.1, 0.05), 3)
		draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -42), sp + Vector2(26, -34), sp + Vector2(0, -26)]), Color(0.85, 0.15, 0.1))


func _draw_base_map() -> void:
	var ms := _map_size()
	var tl := _to_screen(Vector2.ZERO)
	var br := _to_screen(ms)
	var tex := Assets.tex(Assets.hanji_path(region_view))
	sheet.lay(tex if tex else Assets.region_map(region_view), Rect2(tl, br - tl), _fog_texture(), (br - tl) * MapRecord.cover() / ms)


func _draw_paths(vis: Dictionary) -> void:
	for e in DataDB.edges_in(region_view):  # 권역 색인(전체 900여 간선을 매 프레임 훑지 않음)
		if vis.has(e["a"]) and vis.has(e["b"]):
			_draw_road(_to_screen(DataDB.node_pos(e["a"])), _to_screen(DataDB.node_pos(e["b"])), ROADS.get(String(e["terrain"]), ROADS["road"]))  # 자유 이동: 옛 길은 참고용 점선


func _draw_crossings() -> void:
	# 강 건널 곳(다리·나루·여울목) — 강은 여기서만 건넘
	for cr in FreePath.crossings(region_view):
		var cp := _to_screen(cr["pos"])
		var ckind := String(cr["kind"])
		var nm := String(cr.get("name", ""))
		var bev := _bridge_event(String(cr.get("node", "")))  # 이벤트 동안 놓인 배다리
		if not bev.is_empty():
			ckind = "다리"
			nm = String(bev.get("label", "배다리"))
		_crossing_mark(cp, ckind)
		_spots.append([cp, 12.0])
		if nm != "":
			_labels.append([4, cp, nm, "", Color(0.17, 0.1, 0.05), 12.0])
		elif zoom >= 1.4:
			_labels.append([6, cp, ckind, "", Color(0.12, 0.3, 0.4), 12.0])


## 강 건널 곳의 붓 그림: 다리 = 두 줄에 널, 나루 = 조각배, 여울 = 물결 두 줄
func _crossing_mark(c: Vector2, kind: String) -> void:
	var ink := Color(0.27, 0.15, 0.07)
	var lines := PackedVector2Array()
	match kind:
		"다리":
			lines = PackedVector2Array([c + Vector2(-15, -5), c + Vector2(15, -5), c + Vector2(-15, 5), c + Vector2(15, 5)])
			for x in [-10, -3, 4, 11]:
				lines.append_array(PackedVector2Array([c + Vector2(x, -5), c + Vector2(x, 5)]))
		"나루":
			lines = PackedVector2Array([c + Vector2(-14, 0), c + Vector2(-7, 7), c + Vector2(-7, 7), c + Vector2(8, 7), c + Vector2(8, 7), c + Vector2(15, 0), c + Vector2(-14, 0), c + Vector2(15, 0), c + Vector2(0, 0), c + Vector2(0, -13), c + Vector2(0, -13), c + Vector2(8, -4)])
		_:
			ink = Color(0.12, 0.36, 0.46)
			for y in [-4, 4]:
				for i in 6:
					lines.append_array(PackedVector2Array([c + Vector2(-15 + i * 5, y + sin(i * 1.6) * 2.5), c + Vector2(-10 + i * 5, y + sin((i + 1) * 1.6) * 2.5)]))
	draw_multiline(lines, Color(CREAM, 0.9), 7.0, true)
	draw_multiline(lines, ink, 2.6, true)


func _draw_route_preview() -> void:
	# 경로 미리보기: 목적지 쪽으로 천천히 흐르는 주황 점선. 밝기는 그대로 두고, 점선 무늬는 구간이 바뀌어도 이어진다
	_route_px = 0.0
	for leg in path:
		if DataDB.region_of_node(String(leg["from"])) != region_view and DataDB.region_of_node(String(leg["to"])) != region_view:
			continue
		var a := _to_screen(DataDB.node_pos(String(leg["from"])))
		var b := _to_screen(DataDB.node_pos(String(leg["to"])))
		if DataDB.region_of_node(String(leg["from"])) != DataDB.region_of_node(String(leg["to"])):
			b = a + (b - a).normalized() * 60.0
			_route_dash(a, b, Color(1.0, 0.55, 0.1, 0.9))
			continue
		_dashed_terrain(DataDB.node_pos(String(leg["from"])), DataDB.node_pos(String(leg["to"])))
	if free_pts.size() >= 2 and region_view == GameState.current_region:
		for i in range(1, free_pts.size()):
			_dashed_terrain(free_pts[i - 1], free_pts[i])
		if free_target != Vector2.INF:
			var ft := _to_screen(free_target)
			draw_line(ft, ft + Vector2(0, -34), Color(0.3, 0.15, 0.05), 3)
			draw_colored_polygon(PackedVector2Array([ft + Vector2(0, -34), ft + Vector2(22, -27), ft + Vector2(0, -20)]), Color(0.95, 0.4, 0.1))


## 길 미리보기 한 구간: 관도·평지는 주황, 실제로 산길인 곳은 붉은색(그림의 산과 지형이 조금 다를 수 있어 지형대로 칠한다)
func _dashed_terrain(a: Vector2, b: Vector2) -> void:
	var key := "%s|%s|%s" % [region_view, a, b]
	if not _runs.has(key):
		if _runs.size() > 200:
			_runs.clear()
		_runs[key] = TravelSystem.terrain_runs(region_view, a, b)
	for r in _runs[key]:
		_route_dash(_to_screen(r[0]), _to_screen(r[1]), Color(0.85, 0.12, 0.08, 0.9) if r[2] else Color(1.0, 0.55, 0.1, 0.9))
		if r[2]:
			_hill_marks(_to_screen(r[0]), _to_screen(r[1]))


var _route_px := 0.0  ## 이번 그리기에서 지금까지 이어 온 길 길이(화면 px)


## 길 미리보기 점선 한 토막. 앞 토막에서 이어지는 무늬라 짧은 토막이 켜졌다 꺼졌다 하지 않는다
func _route_dash(a: Vector2, b: Vector2, col: Color) -> void:
	_dashed(a, b, col, 6.0, fposmod(_route_px - t * 24.0, 24.0))
	_route_px += a.distance_to(b)


## 산길 토막 위에 작은 산 모양(∧)을 놓는다: 색을 가리기 어려워도 산길을 안다
func _hill_marks(a: Vector2, b: Vector2) -> void:
	var n := maxi(1, int(a.distance_to(b) / 56.0))
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n) + Vector2(0, -8)
		var pts := PackedVector2Array([p + Vector2(-9, 0), p + Vector2(0, -13), p + Vector2(9, 0)])
		draw_polyline(pts, Color(1, 0.96, 0.86), 7.0)
		draw_polyline(pts, Color(0.55, 0.08, 0.04), 3.5)


## 거점 표시의 반지름(px): 크게 볼수록 조금 커진다
func _mark_r() -> float:
	return 27.0 * clampf(zoom / OPEN_ZOOM, 0.7, 1.2)


func _draw_node(n: Dictionary, targets: Array) -> void:
	var p := _to_screen(DataDB.node_pos(n["id"]))
	var mr := _mark_r()
	_spots.append([p, mr])
	if HiddenSystem.is_spotted(n["id"]):  # 가까이 가서 본 은닉지: 물음표
		var ok := HiddenSystem.missing(n["id"]).is_empty()
		draw_circle(p, 18, Color(0.95, 0.75, 0.2) if ok else Color(0.78, 0.72, 0.62))
		_ring(p, 18, Color(0.29, 0.17, 0.08), 3.0)
		if ok:  # 갖출 것을 다 갖춘 은닉지는 테가 두 겹
			_ring(p, 24, Color(0.29, 0.17, 0.08), 3.0)
		draw_string(font, p + Vector2(-18, 9), "?", HORIZONTAL_ALIGNMENT_CENTER, 36, 26, Color(0.2, 0.1, 0.02))
		return
	var mk := Assets.round_marker(String(n["type"]))
	if mk:  # 먹 테를 두른 둥근 그림. 가운데가 거점 자리
		var half := mr * 32.0 / 27.0
		draw_circle(p + Vector2(1, 4), mr + 2.0, Color(0.27, 0.16, 0.06, 0.28))
		draw_texture_rect(mk, Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0), false)
	else:
		draw_circle(p, mr * 0.6, _type_color(String(n["type"])))
	if n.get("hidden", false):
		_inked(p + Vector2(mr * 0.5, -mr * 0.5), "?", 21)
	if n["id"] in targets:
		_ring(p, mr + 5.0 + sin(t * 4.0) * 2.0, Color(0.95, 0.62, 0.05), 4.0)
	if filter_mode == "heritage":
		var has_unvis := false
		for h in DataDB.heritages_at(String(n["id"])):
			if not GameState.heritage_state.has(h["id"]):
				has_unvis = true
				break
		if has_unvis:
			_ring(p, mr + 5.0, Color(0.13, 0.55, 0.32), 4.0)
	elif filter_mode == "quest" and n["id"] in targets:
		_ring(p, mr + 9.0, Color(0.9, 0.3, 0.12), 4.0)
	elif filter_mode == "market":
		var fac: Array = n.get("facilities", [])
		if "market" in fac or "market5" in fac or not MarketEventSystem.active_fairs(String(n["id"])).is_empty():
			_ring(p, mr + 5.0, Color(0.88, 0.62, 0.1), 4.0)
	if n["id"] == dest:
		_ring(p, mr + 6.0, Color(0.93, 0.42, 0.08), 4.0)
	if n["id"] == clue_at:  # 방향 단서의 기준 고을
		_ring(p, mr + 9.0, Color(0.15, 0.4, 0.62), 4.5)
	var show_name: bool = zoom >= NAMES_ZOOM or String(n["type"]) in ["city", "station"] or n["id"] == snap_node or n["id"] == dest or n["id"] in targets
	if show_name:
		var tag := ""
		var tc := Color(0.45, 0.26, 0.1)
		if n.has("crossing"):  # v3 실제 나루·다리: 이름 아래 작은 표찰(강은 여기서만 건넘)
			var ck := String(n["crossing"].get("kind", ""))
			if not _bridge_event(String(n["id"])).is_empty():
				ck = "배다리"
			tag = "%s · %s" % [ck, String(n["crossing"].get("river", ""))]
			if ck == "나루":
				tc = Color(0.1, 0.34, 0.45)
		var pri := 3
		if n["id"] == dest or n["id"] == snap_node:
			pri = 0
		elif n["id"] in targets:
			pri = 1
		elif String(n["type"]) in ["city", "station"]:
			pri = 2
		_labels.append([pri, p, String(n["name"]), tag, tc, mr])
	if n.has("border_to"):
		_labels.append([5, p, "→ " + ", ".join(PackedStringArray(n["border_to"].map(func(r): return DataDB.display_name(String(r))))), "", Color(0.5, 0.1, 0.1), mr])


var _spots: Array = []  ## 이번에 그린 거점·건널 곳 표시 [자리, 반지름]


## 이름표를 중요한 것부터 놓는다. 아래가 겹치면 위·오른쪽·왼쪽, 다 겹치면 생략(마우스를 올리면 맨 먼저 놓임)
func _draw_labels() -> void:
	_labels.sort_custom(func(x, y): return x[0] < y[0])
	var used: Array[Rect2] = []
	var tf: Font = Assets.font_title if Assets.font_title else font
	for s in _spots:  # 표시 그림 위에는 글을 쓰지 않는다(이름이 안 보이는 표시도)
		var half: float = s[1] * 0.8
		used.append(Rect2(Vector2(s[0]) - Vector2(half, half), Vector2(half, half) * 2.0))
	_spots.clear()
	for l in _labels:
		var p: Vector2 = l[1]
		var nm: String = l[2]
		var tag: String = l[3]
		var fs := 28 if int(l[0]) == 0 else (23 if int(l[0]) < 4 else 19)
		var w := tf.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 12 if tag != "" else 0.0
		var box := Vector2(maxf(w, tw), fs + 6 + (24 if tag != "" else 0))
		var here := region_view == GameState.current_region and p.distance_to(_to_screen(_walk_from())) < 3.0
		var out: float = l[5] + (18.0 if here else 5.0)  # 붉은 동그라미가 있으면 그 밖에
		var r := Rect2(p + Vector2(-box.x / 2.0, out), box)
		var free := func(q: Rect2) -> bool: return not used.any(func(u: Rect2): return u.intersects(q))
		var put := false
		for at in [r.position, Vector2(r.position.x, p.y - out - box.y), Vector2(p.x + out + 3.0, p.y - box.y / 2.0), Vector2(p.x - out - 3.0 - box.x, p.y - box.y / 2.0)]:
			if free.call(Rect2(at, box)):
				r.position = at
				put = true
				break
		if not put and int(l[0]) > 0:
			continue
		used.append(r)
		var mid := r.get_center().x
		_inked(Vector2(mid - w / 2.0, r.position.y + fs), nm, fs, l[4] if int(l[0]) >= 4 else Color(0.17, 0.1, 0.05))
		if tag != "":
			_inked(Vector2(mid - tf.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x / 2.0, r.position.y + fs + 23), tag, 18, l[4])
	_labels.clear()


## 붓으로 그은 길: 살짝 휜 붉은 점선. a·b 는 화면 좌표. 휘는 쪽은 길이의 비율로 정해 크게 보아도 모양이 같다
func _draw_road(a: Vector2, b: Vector2, col: Color) -> void:
	var length := a.distance_to(b)
	if length < 8.0 or not VIEW.grow(60).intersects(Rect2(a, Vector2.ZERO).expand(b).grow(1)):
		return
	var dir := (b - a) / length
	var seed_ := absf(sin(dir.angle() * 57.3 + _road_seed(a, b)))
	var bend := (1.0 if fmod(seed_ * 7.0, 1.0) < 0.5 else -1.0) * minf(46.0, length * 0.08)
	var side := dir.orthogonal()
	var pts := PackedVector2Array()
	var d := 4.0
	while d < length:  # 9px 긋고 6px 쉰다
		for q in [d, minf(length, d + 9.0)]:
			var k: float = q / length
			pts.append(a + dir * q + side * (sin(k * PI) * (bend + sin(q / 48.0 + seed_ * 6.0) * 3.2)))
		d += 15.0
	if pts.size() >= 2:
		draw_multiline(pts, col, 3.2, true)


## 어느 길인지에만 달린 수(확대·이동과 무관)
func _road_seed(a: Vector2, b: Vector2) -> float:
	var c := (a if overworld else _to_map(a)) + (b if overworld else _to_map(b))
	return roundf(c.x) * 0.37 + roundf(c.y) * 0.71


## 걸어 다닌 둘레만 걷힌 안개 그림(MapRecord 의 칸과 같다)
func _fog_texture() -> ImageTexture:
	if region_view == GameState.current_region:
		MapRecord.light(region_view, traveler.pos if traveler and traveler.moving else GameState.here_pos())
	MapRecord.seen(region_view)
	var key := "%s|%d|%s" % [region_view, hash(GameState.flags["map_seen"][region_view]), MapRecord.complete(region_view)]
	if key != _fog_key or _fog_tex == null:
		_fog_key = key
		_fog_tex = ImageTexture.create_from_image(MapRecord.fog_image(region_view, FOG_COLOR))
	return _fog_tex


## 고장 도장 네 칸(전국 지도에서 권역에 마우스를 올렸을 때)
func _draw_stamps(region: String, at: Vector2) -> void:
	if _stamp_key != region + str(GameState.minutes):
		_stamp_key = region + str(GameState.minutes)
		_stamp_st = RegionStamps.status(region)
	var box := Rect2(at, Vector2(440, 132))
	box.position = box.position.clamp(VIEW.position + Vector2(10, 10), VIEW.end - box.size - Vector2(10, 10))
	draw_rect(box, Color(0.97, 0.93, 0.83, 0.97))
	draw_rect(box, Color(0.55, 0.36, 0.18), false, 3)
	draw_string(font, box.position + Vector2(14, 30), "%s 도장" % DataDB.display_name(region), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color(0.3, 0.15, 0.05))
	for i in RegionStamps.KEYS.size():
		var k: String = RegionStamps.KEYS[i]
		var s: Dictionary = _stamp_st[k]
		var c := box.position + Vector2(62 + i * 106, 70)
		var ink := Color(0.75, 0.13, 0.1) if s["done"] else Color(0.55, 0.45, 0.35, 0.55)
		draw_rect(Rect2(c - Vector2(42, 24), Vector2(84, 40)), ink, s["done"], -1.0 if s["done"] else 2.0)
		draw_string(font, c + Vector2(-42, 6), String(RegionStamps.NAMES[k]), HORIZONTAL_ALIGNMENT_CENTER, 84, 22, Color.WHITE if s["done"] else ink)
		draw_string(font, c + Vector2(-50, 48), ("%d%%" % int(s["have"])) if k == "map" else "%d/%d" % [int(s["have"]), int(s["need"])], HORIZONTAL_ALIGNMENT_CENTER, 100, 21, Color(0.3, 0.15, 0.05))


func _dashed(a: Vector2, b: Vector2, col: Color, w: float, phase: float) -> void:
	var L := a.distance_to(b)
	if L < 1:
		return
	var dir := (b - a) / L
	var s := -phase
	while s < L:
		var s0 := maxf(0.0, s)
		var s1 := minf(L, s + 14.0)
		if s1 > s0:
			draw_line(a + dir * s0, a + dir * s1, col, w)
		s += 24.0


func _type_color(t_: String) -> Color:
	return {"city": Color(0.7, 0.1, 0.1), "town": Color(0.2, 0.3, 0.7), "station": Color(0.5, 0.3, 0.1), "temple": Color(0.8, 0.55, 0.1),
		"spring": Color(0.2, 0.6, 0.8), "fort": Color(0.3, 0.3, 0.3), "beacon": Color(0.95, 0.35, 0.05), "hazard": Color(0.5, 0.0, 0.3)}.get(t_, Color(0.55, 0.2, 0.6))


## 나루 노드에 이벤트 배다리가 놓여 있으면 그 정보({id, kind, label, note}), 아니면 {}
func _bridge_event(nid: String) -> Dictionary:
	if nid == "":
		return {}
	var ev: Dictionary = DataDB.get_row(nid).get("crossing", {}).get("event", {})
	if ev.is_empty() or not EventSystem.is_active(String(ev.get("id", ""))):
		return {}
	return ev
