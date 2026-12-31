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
const FOG_COLOR := Color(0.90, 0.83, 0.66, 0.88)  ## 아직 안 가 본 곳 = 빈 한지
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
var filter_btn: Button
var buttons: HBoxContainer
var info: Label
var card: PanelContainer      ## 목적지 카드(고르면 오른쪽에 뜸)
var card_title: Label
var card_body: Label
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
	buttons = HBoxContainer.new()
	buttons.position = Vector2(20, 1014)
	buttons.add_theme_constant_override("separation", 10)
	add_child(buttons)
	info = Label.new()
	info.position = Vector2(20, 972)
	info.add_theme_font_size_override("font_size", 25)
	info.add_theme_color_override("font_color", Color(1, 0.9, 0.65))  # 어두운 아래 띠 위 밝은 글씨
	add_child(info)
	_btn("행군 시작 ▶", _go)
	_btn("역참 쾌속 이동", _fast)
	_btn("전국 지도 ↔ 권역 지도", _toggle_ow)
	filter_btn = _btn("필터: 전체", _cycle_filter)
	_btn("현 위치로", _center_here)
	_btn("닫기 (M)", close)
	_build_card()
	GameState.stats_changed.connect(_on_state_changed)
	close()


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 56)
	b.add_theme_font_size_override("font_size", 23)
	b.pressed.connect(cb)
	buttons.add_child(b)
	return b


func _build_card() -> void:
	card = PanelContainer.new()
	card.position = Vector2(1440, 90)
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
	card_body = Label.new()
	card_body.add_theme_font_size_override("font_size", 24)
	card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_body.custom_minimum_size = Vector2(350, 0)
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
	if not has:
		return
	var parts := info.text.split(" │ ")
	card_title.text = DataDB.display_name(dest) if dest != "" else parts[0].trim_prefix("목적지 ")
	var body := PackedStringArray()
	for i in range(1, parts.size()):
		if not parts[i].begins_with("오른쪽 클릭"):
			body.append(parts[i])
	card_body.text = "\n".join(body)
	card_go.text = "관도로 돌아가기 ▶" if by_pass else "여기로 가기 ▶"
	card_pass_body.visible = by_pass
	card_pass_go.visible = by_pass
	card_pass_body.text = pass_text
	card.reset_size()


func _cycle_filter() -> void:
	var order := ["all", "heritage", "quest", "market"]
	filter_mode = order[(order.find(filter_mode) + 1) % order.size()]
	var labels := {"all": "필터: 전체", "heritage": "필터: 미답사 유산", "quest": "필터: 퀘스트", "market": "필터: 장터·장시"}
	if filter_btn:
		filter_btn.text = String(labels.get(filter_mode, "필터: 전체"))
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
	Assets.preload_region(region_view)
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
	return minf(size.x / ms.x, (size.y - 120) / ms.y)


func _to_screen(p: Vector2) -> Vector2:
	return p * _base_scale() * zoom + pan


func _to_map(s: Vector2) -> Vector2:
	return (s - pan) / maxf(0.0001, _base_scale() * zoom)


func _ow_screen(region_id: String) -> Vector2:
	var p: Array = DataDB.get_row(region_id).get("overworld_pos", [0.5, 0.5])
	var h := size.y - 140
	return Vector2(size.x / 2.0 - h * 0.35 + float(p[0]) * h * 0.7, 20 + float(p[1]) * h)


func _center_here() -> void:
	zoom = float(DataDB.overview.get("movement", {}).get("open_zoom", OPEN_ZOOM))
	region_view = GameState.current_region
	var here := traveler.pos if traveler and traveler.moving else GameState.here_pos()
	pan = size / 2.0 - here * _base_scale() * zoom
	_clamp_pan()
	_dirty = true


## 확대한 지도가 화면 밖 빈 곳을 보이지 않게(지도가 화면보다 작은 축은 가운데)
func _clamp_pan() -> void:
	var m := _map_size() * _base_scale() * zoom
	var view := Vector2(size.x, size.y - 120)
	for axis in 2:
		if m[axis] <= view[axis]:
			pan[axis] = (view[axis] - m[axis]) / 2.0
		else:
			pan[axis] = clampf(pan[axis], view[axis] - m[axis], 0.0)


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
				dragging = false
				if drag_moved < 8.0:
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
	if overworld:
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
	var at := _to_screen(DataDB.node_pos(nid)) + Vector2(0, -20)  # 핀 그림의 가운데
	_mark.position = at.clamp(Vector2(50, 100), Vector2(size.x - 50, 900)) - _mark.size / 2.0
	return _mark


func _center_on(nid: String) -> void:
	pan = size / 2.0 - DataDB.node_pos(nid) * _base_scale() * zoom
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
		info.text = "%s — 경로 없음 (미발견 노드·수로(선박 필요)·봉쇄·검문 확인)" % DataDB.display_name(dest)
		return
	var li := TravelSystem.path_li(path)
	var fare := TravelSystem.path_fare(path)
	var eta := TravelSystem.eta_minutes(path)
	info.text = "목적지 %s │ 예상 행군 %.0f리 │ 소요 약 %d시간 %d분 │ %s │ 뱃삯 %d냥 │ 노드 %d곳 경유" % [DataDB.display_name(dest), li, eta / 60, eta % 60, TravelSystem.route_note(TravelSystem.legs_mountain_li(path)), fare, path.size()]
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.06, 0.04, 0.96))
	if overworld:
		_draw_overworld()
	else:
		_draw_region()
	draw_rect(Rect2(0, 960, size.x, 120), Color(0.1, 0.07, 0.04, 0.95))


func _draw_overworld() -> void:
	var ow := Assets.overworld()
	if ow:
		var h := size.y - 140
		draw_texture_rect(ow, Rect2(size.x / 2.0 - h * 0.35, 20, h * 0.7, h), false)
	for r in DataDB.regions():
		for nb in r["adjacent"]:
			if String(r["id"]) < String(nb):
				draw_line(_ow_screen(r["id"]), _ow_screen(nb), Color(0.6, 0.45, 0.3), 2)
	var boom_regs := _get_boom_regions()
	var used: Array[Rect2] = []
	for r in DataDB.regions():
		used.append(Rect2(_ow_screen(r["id"]) - Vector2(16, 16), Vector2(32, 32)))
	var mouse := get_local_mouse_position()
	for r in DataDB.regions():
		var p := _ow_screen(r["id"])
		var cur: bool = r["id"] == GameState.current_region
		var boom := boom_regs.has(String(r["id"]))
		draw_circle(p, 16, Color(0.85, 0.2, 0.15) if cur else Color(0.3, 0.22, 0.15))
		if boom:
			draw_arc(p, 21, 0, TAU, 24, Color(1.0, 0.82, 0.2), 3)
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
		draw_string_outline(font, spot, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, 8, Color(0.15, 0.08, 0.02, 0.95))
		draw_string(font, spot, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color(1, 0.93, 0.75))
	draw_rect(Rect2(0, 0, size.x, 52), Color(0.1, 0.07, 0.04, 0.85))
	draw_string(font, Vector2(30, 36), "전국 지도 — 권역을 클릭하면 그 권역 대표 거점으로 경로를 잡습니다 · 마우스를 올리면 고장 도장", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)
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
	if region_view == GameState.current_region:
		var hp := _to_screen(here)
		draw_circle(hp, 12, Color(0.9, 0.1, 0.1))
		draw_arc(hp, 18, 0, TAU, 24, Color.WHITE, 2)
	if snap_node != "":  # 흡착 깃발 커서
		var sp := _to_screen(DataDB.node_pos(snap_node))
		draw_line(sp, sp + Vector2(0, -42), Color(0.2, 0.1, 0.05), 3)
		draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -42), sp + Vector2(26, -34), sp + Vector2(0, -26)]), Color(0.85, 0.15, 0.1))
	var head := "%s  ·  지도 %d%%  ·  도장 %d/4  ·  장소를 누르면 목적지  ·  오른쪽 클릭 = 바로 출발  ·  휠 = 확대" % [DataDB.display_name(region_view), MapRecord.percent(region_view), RegionStamps.earned(region_view)]
	draw_rect(Rect2(0, 0, size.x, 52), Color(0.1, 0.07, 0.04, 0.85))
	draw_string_outline(font, Vector2(20, 36), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(0.1, 0.06, 0.02, 0.95))
	draw_string(font, Vector2(20, 36), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.9, 0.7))


func _draw_base_map() -> void:
	var ms := _map_size()
	var tl := _to_screen(Vector2.ZERO)
	var br := _to_screen(ms)
	var tex := Assets.region_map(region_view)
	if tex:
		draw_texture_rect(tex, Rect2(tl, br - tl), false)
	else:
		draw_rect(Rect2(tl, br - tl), Color(0.9, 0.85, 0.72))
		for i in range(1, 20):  # 방안(10리 눈금 = 200px)
			var gx := tl.x + (br.x - tl.x) * i / 19.2
			var gy := tl.y + (br.y - tl.y) * i / 10.8
			draw_line(Vector2(gx, tl.y), Vector2(gx, br.y), Color(0.6, 0.5, 0.35, 0.18))
			if i < 11:
				draw_line(Vector2(tl.x, gy), Vector2(br.x, gy), Color(0.6, 0.5, 0.35, 0.18))
	var fog := _fog_texture()
	if fog:
		draw_texture_rect(fog, Rect2(tl, (br - tl) * MapRecord.cover() / ms), false)
	if MapRecord.hidden_all_found(region_view):  # 숨은 곳까지 다 찾은 고장은 금테를 두른다
		draw_rect(Rect2(tl, br - tl).grow(-4), Assets.BRASS, false, 8)


func _draw_paths(vis: Dictionary) -> void:
	for e in DataDB.edges_in(region_view):  # 권역 색인(전체 900여 간선을 매 프레임 훑지 않음)
		if vis.has(e["a"]) and vis.has(e["b"]):
			var col: Color = {"road": Color(0.28, 0.14, 0.06), "mountain": Color(0.45, 0.28, 0.1), "water": Color(0.1, 0.3, 0.65), "trail": Color(0.45, 0.32, 0.2)}.get(String(e["terrain"]), Color.BLACK)
			col.a = 0.55  # 자유 이동: 옛 길은 참고용 점선
			_draw_road(DataDB.node_pos(e["a"]), DataDB.node_pos(e["b"]), col)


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
		var kc: Color = {"다리": Color(0.55, 0.35, 0.15), "나루": Color(0.15, 0.4, 0.75), "여울": Color(0.3, 0.65, 0.7)}.get(ckind, Color.WHITE)
		draw_rect(Rect2(cp - Vector2(13, 6), Vector2(26, 12)), kc)
		draw_rect(Rect2(cp - Vector2(13, 6), Vector2(26, 12)), Color(0.15, 0.08, 0.02), false, 2.0)
		if nm != "":
			draw_string_outline(font, cp + Vector2(-30, -12), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 4, Color(0.1, 0.06, 0.02))
			draw_string(font, cp + Vector2(-30, -12), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 0.95, 0.8))
		elif zoom >= 1.4:
			draw_string(font, cp + Vector2(-14, -10), String(cr["kind"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.95, 0.8))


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


func _draw_node(n: Dictionary, targets: Array) -> void:
	var p := _to_screen(DataDB.node_pos(n["id"]))
	if HiddenSystem.is_spotted(n["id"]):  # 가까이 가서 본 은닉지: 물음표 핀
		var qp := _to_screen(DataDB.node_pos(n["id"]))
		var ok := HiddenSystem.missing(n["id"]).is_empty()
		draw_circle(qp + Vector2(0, -22), 18, Color(0.95, 0.75, 0.2) if ok else Color(0.55, 0.5, 0.45))
		draw_arc(qp + Vector2(0, -22), 18, 0, TAU, 24, Color(0.25, 0.15, 0.05), 3)
		if ok:  # 갖출 것을 다 갖춘 은닉지는 테가 두 겹
			draw_arc(qp + Vector2(0, -22), 24, 0, TAU, 28, Color(0.25, 0.15, 0.05), 3)
		draw_string(font, qp + Vector2(-7, -13), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.2, 0.1, 0.02))
		return
	var mk := Assets.node_marker(String(n["type"]))
	var col := _type_color(String(n["type"]))
	if mk:  # v2 핀 마커: 핀 끝이 노드 위치에 오도록, 크게
		var pin := 52.0 * clampf(zoom, 0.8, 1.4)
		draw_texture_rect(mk, Rect2(p - Vector2(pin / 2.0, pin * 0.92), Vector2(pin, pin)), false)
	else:
		draw_circle(p, 9 * clampf(zoom, 1, 1.6), col)
	if n.get("hidden", false):
		draw_string(font, p + Vector2(-5, -12), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 1, 0.5))
	if n["id"] in targets:
		draw_arc(p, 16 + sin(t * 4.0) * 2.0, 0, TAU, 24, Color(1, 0.8, 0.1), 3)
	if filter_mode == "heritage":
		var has_unvis := false
		for h in DataDB.heritages_at(String(n["id"])):
			if not GameState.heritage_state.has(h["id"]):
				has_unvis = true
				break
		if has_unvis:
			draw_arc(p, 22, 0, TAU, 24, Color(0.3, 0.9, 0.45), 3)
	elif filter_mode == "quest" and n["id"] in targets:
		draw_arc(p, 24, 0, TAU, 24, Color(1.0, 0.35, 0.25), 4)
	elif filter_mode == "market":
		var fac: Array = n.get("facilities", [])
		if "market" in fac or "market5" in fac or not MarketEventSystem.active_fairs(String(n["id"])).is_empty():
			draw_arc(p, 22, 0, TAU, 24, Color(0.95, 0.78, 0.2), 3)
	if n["id"] == dest:
		draw_arc(p, 20, 0, TAU, 24, Color(1, 0.5, 0.1), 3)
	if n["id"] == clue_at:  # 방향 단서의 기준 고을
		draw_arc(p, 24, 0, TAU, 24, Color(0.2, 0.45, 0.85), 4)
	var show_name: bool = zoom >= NAMES_ZOOM or String(n["type"]) in ["city", "station"] or n["id"] == snap_node or n["id"] == dest or n["id"] in targets
	if show_name:
		var tag := ""
		var tc := Color(0.55, 0.35, 0.15)
		if n.has("crossing"):  # v3 실제 나루·다리: 이름 아래 작은 표찰(강은 여기서만 건넘)
			var ck := String(n["crossing"].get("kind", ""))
			if not _bridge_event(String(n["id"])).is_empty():
				ck = "배다리"
			tag = "%s · %s" % [ck, String(n["crossing"].get("river", ""))]
			if ck == "나루":
				tc = Color(0.15, 0.4, 0.75)
		var pri := 3
		if n["id"] == dest or n["id"] == snap_node:
			pri = 0
		elif n["id"] in targets:
			pri = 1
		elif String(n["type"]) in ["city", "station"]:
			pri = 2
		_labels.append([pri, p, String(n["name"]), tag, tc])
	if n.has("border_to"):
		draw_string(font, p + Vector2(12, 24), "→ " + ", ".join(PackedStringArray(n["border_to"].map(func(r): return DataDB.display_name(String(r))))), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.5, 0.1, 0.1))


## 이름표를 중요한 것부터 놓는다. 아래가 겹치면 아이콘 위에, 그것도 겹치면 생략(마우스를 올리면 맨 먼저 놓임)
func _draw_labels() -> void:
	_labels.sort_custom(func(x, y): return x[0] < y[0])
	var used: Array[Rect2] = []
	for l in _labels:
		var p: Vector2 = l[1]
		var nm: String = l[2]
		var tag: String = l[3]
		var fs := 28 if int(l[0]) == 0 else 23
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 12 if tag != "" else 0.0
		var box := Vector2(maxf(w, tw), fs + 6 + (24 if tag != "" else 0))
		var r := Rect2(p + Vector2(-box.x / 2.0, 8), box)
		var free := func(q: Rect2) -> bool: return not used.any(func(u: Rect2): return u.intersects(q))
		if not free.call(r):
			r.position.y = p.y - 52 - box.y
			if not free.call(r) and int(l[0]) > 0:
				continue
		used.append(r)
		var tp := Vector2(p.x - w / 2.0, r.position.y + fs)
		draw_string_outline(font, tp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(1, 1, 1, 0.95))
		draw_string(font, tp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.15, 0.1, 0.05))
		if tag != "":
			var bx := Rect2(Vector2(p.x - tw / 2.0, r.position.y + fs + 7), Vector2(tw, 23))
			draw_rect(bx, l[4])
			draw_string(font, bx.position + Vector2(6, 18), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.97, 0.9))
	_labels.clear()


## 대동여지도처럼 길에 10리마다 눈금(거리를 지도에서 바로 읽음). a·b 는 지도 좌표
func _draw_road(a: Vector2, b: Vector2, col: Color) -> void:
	var sa := _to_screen(a)
	var sb := _to_screen(b)
	_dashed(sa, sb, col, 2.0, 0.0)
	var length := a.distance_to(b)
	var step := 10.0 * float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0))
	if length <= step:
		return
	var side := (sb - sa).normalized().orthogonal() * 6.0
	var d := step
	while d < length - 20.0:
		var q := sa.lerp(sb, d / length)
		draw_line(q - side, q + side, col, 3.0)
		d += step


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
	box.position.x = clampf(box.position.x, 10, size.x - box.size.x - 10)
	box.position.y = clampf(box.position.y, 60, size.y - box.size.y - 150)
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
