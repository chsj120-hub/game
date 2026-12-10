class_name MapModal
extends Control
## 대동여지도 인터랙티브 모달 (완전판 1.2)
##  · 마우스 휠 100~300% 줌(커서 기준) + 좌클릭 드래그 팬
##  · 거점 자석 흡착: 커서가 노드 반경 3.8%(화면 폭 기준) 이내면 가장 가까운 노드로 깃발 흡착
##  · 목적지 지정 시 주황 펄스 점선 경로 + 예상 행군 거리(리)·소요 시간·뱃삯 표시 → [행군 시작]
##  · [전국 지도] 토글: 17권역 조망, 권역 클릭 시 그 권역 대표 거점(hub)을 목적지로
## 닫혀 있을 때 visible=false · process_mode=DISABLED (완전판 11.3)

signal travel_requested(dest: String)
signal fast_travel_requested(dest: String)
signal free_travel_requested(pts: PackedVector2Array, dest_node: String)  ## 자유 이동(오른쪽 클릭)

var traveler: TravelController
var font: Font
var zoom := 1.0
var pan := Vector2.ZERO
var dragging := false
var drag_moved := 0.0
var snap_node := ""
var dest := ""
var path: Array = []
var free_pts: PackedVector2Array = PackedVector2Array()  ## 자유 이동 경로 미리보기
var free_target: Vector2 = Vector2.INF
var overworld := false
var t := 0.0
var region_view := ""
var filter_mode := "all"   ## all | heritage | quest | market
var filter_btn: Button
var buttons: HBoxContainer
var info: Label


func _ready() -> void:
	font = (Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	buttons = HBoxContainer.new()
	buttons.position = Vector2(20, 1020)
	buttons.add_theme_constant_override("separation", 10)
	add_child(buttons)
	info = Label.new()
	info.position = Vector2(20, 975)
	info.add_theme_font_size_override("font_size", 22)
	info.add_theme_color_override("font_color", Color(1, 0.9, 0.65))  # 어두운 아래 띠 위 밝은 글씨
	add_child(info)
	_btn("행군 시작 ▶", _go)
	_btn("역참 쾌속 이동", _fast)
	_btn("전국 지도 ↔ 권역 지도", _toggle_ow)
	filter_btn = _btn("필터: 전체", _cycle_filter)
	_btn("현 위치로", _center_here)
	_btn("닫기 (M)", close)
	GameState.stats_changed.connect(_on_state_changed)
	close()


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 44)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	buttons.add_child(b)
	return b


func _cycle_filter() -> void:
	var order := ["all", "heritage", "quest", "market"]
	filter_mode = order[(order.find(filter_mode) + 1) % order.size()]
	var labels := {"all": "필터: 전체", "heritage": "필터: 미답사 유산", "quest": "필터: 퀘스트", "market": "필터: 장터·장시"}
	if filter_btn:
		filter_btn.text = String(labels.get(filter_mode, "필터: 전체"))
	_dirty = true


func focus_node(nid: String) -> void:
	if nid == "" or not DataDB.has(nid):
		open()
		return
	var reg := DataDB.region_of_node(nid)
	open()
	overworld = false
	if reg != "":
		region_view = reg
	_vis_key = ""
	_select(nid)
	_center_on(nid)


func open() -> void:
	_vis_key = ""
	_targets_dirty = true
	_booms_dirty = true
	_dirty = true
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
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
	return (s - pan) / (_base_scale() * zoom)


func _ow_screen(region_id: String) -> Vector2:
	var p: Array = DataDB.get_row(region_id).get("overworld_pos", [0.5, 0.5])
	var h := size.y - 140
	return Vector2(size.x / 2.0 - h * 0.35 + float(p[0]) * h * 0.7, 20 + float(p[1]) * h)


func _center_here() -> void:
	zoom = 1.0
	region_view = GameState.current_region
	var here := traveler.pos if traveler and traveler.moving else GameState.here_pos()
	pan = size / 2.0 - here * _base_scale() * zoom
	pan.y = minf(pan.y, 20)
	_dirty = true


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
	var key := "%s|%d|%d" % [region_view, GameState.discovered.size(), GameState.sighted.size()]
	if key != _vis_key:
		_vis_key = key
		_vis_cache = DataDB.nodes_in(region_view).filter(func(n): return GameState.node_visible(n["id"]) or HiddenSystem.is_sighted(n["id"]))
	return _vis_cache


func _process(delta: float) -> void:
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
			drag_moved += ev.relative.length()
			_dirty = true
		var prev_snap := snap_node
		_update_snap(ev.position)
		if snap_node != prev_snap:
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
			if _ow_screen(r["id"]).distance_to(mp) < 22:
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
	if snap_node != "" and HiddenSystem.is_sighted(snap_node):
		go_node = ""  # '?' 는 그 자리(들판)까지 걸어가 도착 시 발견 판정
	if snap_node == "" and not FreePath.walkable(region_view, target):
		info.text = "그곳은 바다·강·절벽이라 디딜 수 없습니다 (강은 다리·나루·여울목에서만 건넙니다)"
		return
	var start := traveler.pos if traveler and traveler.moving else GameState.here_pos()
	var pts := FreePath.find(region_view, start, target)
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
	free_pts = FreePath.find(region_view, GameState.here_pos(), target)
	free_target = target
	if free_pts.size() < 2:
		free_pts = PackedVector2Array()
		return
	var li := FreePath.length_li(free_pts)
	var per_sec := float(DataDB.overview.get("movement", {}).get("game_minutes_per_walk_second", 24))
	var eta := int(li * float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0)) / maxf(SurvivalSystem.speed_now("road"), 1.0) * per_sec)
	var nm := "들판" if nid == "" else ("미발견 은닉지 (근처 탐색 필요)" if HiddenSystem.is_sighted(nid) or not GameState.node_visible(nid) else DataDB.display_name(nid))  # [M6]
	info.text = "목적지 %s │ 걸어서 약 %.0f리 │ 소요 약 %d시간 %d분 │ 오른쪽 클릭 = 바로 출발" % [nm, li, eta / 60, eta % 60]


func _center_on(nid: String) -> void:
	pan = size / 2.0 - DataDB.node_pos(nid) * _base_scale() * zoom
	_dirty = true


func _select(nid: String) -> void:
	_dirty = true
	dest = nid
	if HiddenSystem.is_sighted(nid):  # '?' 는 이름 대신 조건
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
	info.text = "목적지 %s │ 예상 행군 %.0f리 │ 소요 약 %d시간 %d분 │ 뱃삯 %d냥 │ 노드 %d곳 경유" % [DataDB.display_name(dest), li, eta / 60, eta % 60, fare, path.size()]


func _go() -> void:
	if free_pts.size() >= 2:
		free_travel_requested.emit(free_pts, dest)
		close()
		return
	if dest == "" or path.is_empty():
		return
	travel_requested.emit(dest)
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
	for r in DataDB.regions():
		var p := _ow_screen(r["id"])
		var cur: bool = r["id"] == GameState.current_region
		var boom := boom_regs.has(String(r["id"]))
		draw_circle(p, 16, Color(0.85, 0.2, 0.15) if cur else Color(0.3, 0.22, 0.15))
		if boom:
			draw_arc(p, 21, 0, TAU, 24, Color(1.0, 0.82, 0.2), 3)
		draw_string(font, p + Vector2(20, 7), "%s (쌀 %d냥)%s" % [r["name"], int(r["rice_price"]), " ★장시/시세" if boom else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.9, 0.7))
	draw_string(font, Vector2(30, 40), "전국 지도 — 권역을 클릭하면 그 권역 대표 거점으로 경로를 잡습니다", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)


func _draw_region() -> void:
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
	var vis := {}
	for n in _visible_nodes():
		vis[n["id"]] = n
	for e in DataDB.edges_in(region_view):  # 권역 색인(전체 900여 간선을 매 프레임 훑지 않음)
		if vis.has(e["a"]) and vis.has(e["b"]):
			var col: Color = {"road": Color(0.15, 0.1, 0.05), "mountain": Color(0.35, 0.25, 0.1), "water": Color(0.2, 0.35, 0.7), "trail": Color(0.4, 0.3, 0.2)}.get(String(e["terrain"]), Color.BLACK)
			col.a = 0.22  # v2 자유 이동: 옛 길(간선)은 참고용으로 희미하게
			draw_line(_to_screen(DataDB.node_pos(e["a"])), _to_screen(DataDB.node_pos(e["b"])), col, 2.0)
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
			draw_string_outline(font, cp + Vector2(-30, -12), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0.1, 0.06, 0.02))
			draw_string(font, cp + Vector2(-30, -12), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.95, 0.8))
		elif zoom >= 1.4:
			draw_string(font, cp + Vector2(-14, -10), String(cr["kind"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.95, 0.8))
	# 경로 미리보기: 주황 펄스 점선
	var pulse := 0.6 + 0.4 * sin(t * 5.0)
	for leg in path:
		if DataDB.region_of_node(String(leg["from"])) != region_view and DataDB.region_of_node(String(leg["to"])) != region_view:
			continue
		var a := _to_screen(DataDB.node_pos(String(leg["from"])))
		var b := _to_screen(DataDB.node_pos(String(leg["to"])))
		if DataDB.region_of_node(String(leg["from"])) != DataDB.region_of_node(String(leg["to"])):
			b = a + (b - a).normalized() * 60.0
		_dashed(a, b, Color(1.0, 0.55, 0.1, pulse), 6.0, fmod(t * 60.0, 24.0))
	if free_pts.size() >= 2 and region_view == GameState.current_region:
		for i in range(1, free_pts.size()):
			_dashed(_to_screen(free_pts[i - 1]), _to_screen(free_pts[i]), Color(1.0, 0.55, 0.1, pulse), 6.0, fmod(t * 60.0, 24.0))
		if free_target != Vector2.INF:
			var ft := _to_screen(free_target)
			draw_line(ft, ft + Vector2(0, -34), Color(0.3, 0.15, 0.05), 3)
			draw_colored_polygon(PackedVector2Array([ft + Vector2(0, -34), ft + Vector2(22, -27), ft + Vector2(0, -20)]), Color(0.95, 0.4, 0.1))
	var targets := _get_targets()
	for n in vis.values():
		var p := _to_screen(DataDB.node_pos(n["id"]))
		if HiddenSystem.is_sighted(n["id"]):  # 위치만 아는 은닉지: 물음표 핀
			var qp := _to_screen(DataDB.node_pos(n["id"]))
			var ok := HiddenSystem.missing(n["id"]).is_empty()
			draw_circle(qp + Vector2(0, -22), 18, Color(0.95, 0.75, 0.2) if ok else Color(0.55, 0.5, 0.45))
			draw_arc(qp + Vector2(0, -22), 18, 0, TAU, 24, Color(0.25, 0.15, 0.05), 3)
			draw_string(font, qp + Vector2(-7, -13), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.2, 0.1, 0.02))
			continue
		var mk := Assets.node_marker(String(n["type"]))
		var col := _type_color(String(n["type"]))
		if mk:  # v2 핀 마커: 핀 끝이 노드 위치에 오도록, 크게
			var pin := 52.0 * clampf(zoom, 0.8, 1.4)
			draw_texture_rect(mk, Rect2(p - Vector2(pin / 2.0, pin * 0.92), Vector2(pin, pin)), false)
		else:
			draw_circle(p, 9 * clampf(zoom, 1, 1.6), col)
		if n.get("hidden", false):
			draw_string(font, p + Vector2(-5, -12), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 0.5))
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
		if zoom >= 0.9 or String(n["type"]) == "city" or n["id"] == snap_node:  # v2: 이름은 늘 보이게, 흰 테두리 글씨
			var nm := String(n["name"])
			var lp := p + Vector2(-nm.length() * 8.0, 26)
			draw_string_outline(font, lp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(1, 1, 1, 0.95))
			draw_string(font, lp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.15, 0.1, 0.05))
		if n.has("crossing"):  # v3 실제 나루·다리: 이름 아래 작은 표찰(강은 여기서만 건넘)
			var ck := String(n["crossing"].get("kind", ""))
			if not _bridge_event(String(n["id"])).is_empty():
				ck = "배다리"
			var tag := "%s · %s" % [ck, String(n["crossing"].get("river", ""))]
			var tp := p + Vector2(-tag.length() * 6.5, 46)
			var tc: Color = Color(0.15, 0.4, 0.75) if ck == "나루" else Color(0.55, 0.35, 0.15)
			draw_rect(Rect2(tp + Vector2(-6, -15), Vector2(tag.length() * 13.0 + 12, 20)), tc)
			draw_string(font, tp, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.97, 0.9))
		if n.has("border_to"):
			draw_string(font, p + Vector2(12, 24), "→ " + ", ".join(PackedStringArray(n["border_to"].map(func(r): return DataDB.display_name(String(r))))), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.5, 0.1, 0.1))
	var here := traveler.pos if traveler and traveler.moving else GameState.here_pos()
	if region_view == GameState.current_region:
		var hp := _to_screen(here)
		draw_circle(hp, 12, Color(0.9, 0.1, 0.1))
		draw_arc(hp, 18, 0, TAU, 24, Color.WHITE, 2)
	if snap_node != "":  # 흡착 깃발 커서
		var sp := _to_screen(DataDB.node_pos(snap_node))
		draw_line(sp, sp + Vector2(0, -42), Color(0.2, 0.1, 0.05), 3)
		draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -42), sp + Vector2(26, -34), sp + Vector2(0, -26)]), Color(0.85, 0.15, 0.1))
		var n2 := DataDB.get_row(snap_node)
		draw_string(font, sp + Vector2(30, -30), "%s [%s]" % [n2["name"], n2.get("type_label", "")], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.1, 0.05, 0.0))
	draw_string(font, Vector2(20, 36), "%s — 줌 %d%% (휠) · 드래그 이동 · 오른쪽 클릭 = 그곳으로 이동 · 왼쪽 클릭 = 경로 보기" % [DataDB.display_name(region_view), int(zoom * 100)], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.9, 0.7))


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
