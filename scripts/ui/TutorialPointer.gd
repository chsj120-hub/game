class_name TutorialPointer
extends Control
## 튜토리얼 '여기를 누르세요' 표시: 실제 버튼 위에 깜빡이는 빨간 테두리와 손가락.
## keys: "portrait"(대시보드 주인공 초상) 또는 "t:<버튼 글자 일부>"(지금 화면에서 보이는 첫 버튼). 비우면 숨는다.

var keys: Array = []
var host: Node
var _rects: Array = []
var _t := 0.0
var _scan := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 100


func set_keys(k: Array) -> void:
	keys = k.duplicate()
	_rects.clear()
	_scan = 0.0
	visible = not keys.is_empty()
	queue_redraw()


func _process(delta: float) -> void:
	if keys.is_empty() or DisplayServer.get_name() == "headless":
		return
	_t += delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.25
		_rects.clear()
		for k in keys:  # 앞쪽 키가 우선: 가장 깊은 단계(예: [사기])가 보이면 그것만 가리킨다
			var c := _find(String(k))
			if c != null:
				_rects.append(c.get_global_rect())
				break
	queue_redraw()


func _find(key: String) -> Control:
	if key == "portrait":
		var d = host.get("dash") if host != null else null
		if d != null and d.get("portrait") is Control and (d.portrait as Control).is_visible_in_tree():
			return d.portrait
		return null
	if key.begins_with("t:") and host != null:
		return _search(host.get_tree().root, key.substr(2), false)
	if key.begins_with("e:") and host != null:  # 글자가 정확히 같은 버튼
		return _search(host.get_tree().root, key.substr(2), true)
	return null


## 맞는 버튼이 여럿이면 트리에서 가장 나중 것(상세 창의 결정 버튼처럼 깊은 쪽)을 고른다
func _search(n: Node, text: String, exact: bool) -> Control:
	var found: Control = null
	if n is Button and (n as Button).is_visible_in_tree() and not (n as Button).disabled:
		var bt := (n as Button).text.strip_edges()
		if ((bt == text) if exact else bt.contains(text)) and not _covered(n):
			found = n
	for ch in n.get_children():
		var r := _search(ch, text, exact)
		if r != null:
			found = r
	return found


## 미니게임·지도·도감 같은 창에 가려 누를 수 없는 버튼인가(그 창 안의 버튼은 가려진 것이 아니다)
func _covered(b: Control) -> bool:
	var at := b.get_global_rect().get_center()
	var tops: Array = []
	if host.get("mg_host") != null and host._mg_active():
		tops.append(host.mg_host)
	for nm in ["map_modal", "discovery_modal", "grid_modal", "ledger_modal", "expedition_modal", "barracks_modal", "codex_quest_modal", "journal_modal", "board_modal"]:
		var m = host.get(nm)
		if m != null and m.visible:
			tops.append(m)
	return tops.any(func(m): return not m.is_ancestor_of(b) and (m as Control).get_global_rect().has_point(at))


func _draw() -> void:
	if keys.is_empty():
		return
	var pulse := 0.5 + 0.5 * sin(_t * 7.0)
	for r in _rects:
		var rr: Rect2 = (r as Rect2).grow(6.0 + 4.0 * pulse)
		draw_rect(rr, Color(0.9, 0.12, 0.08, 0.10 + 0.12 * pulse), true)
		draw_rect(rr, Color(0.92, 0.14, 0.08, 0.55 + 0.45 * pulse), false, 5.0)
		var bob := 10.0 * sin(_t * 7.0)
		var p := Vector2(rr.get_center().x, rr.end.y + 34.0 + bob)
		if rr.end.y + 90.0 > size.y:  # 아래쪽 끝이면 위에서 아래로 가리킨다
			p = Vector2(rr.get_center().x, rr.position.y - 34.0 - bob)
		# 손가락 대신 눈에 띄는 화살표(글꼴에 이모지가 없어도 보이도록 직접 그림)
		var up := p.y > rr.get_center().y
		var tip := Vector2(p.x, p.y - 30.0) if up else Vector2(p.x, p.y + 30.0)
		var s := -1.0 if up else 1.0
		var pts := PackedVector2Array([tip, tip + Vector2(-26, 46 * -s), tip + Vector2(-10, 46 * -s), tip + Vector2(-10, 100 * -s),
			tip + Vector2(10, 100 * -s), tip + Vector2(10, 46 * -s), tip + Vector2(26, 46 * -s)])
		draw_colored_polygon(pts, Color(1, 0.95, 0.4))
		draw_polyline(PackedVector2Array(pts + PackedVector2Array([pts[0]])), Color(0.8, 0.1, 0.05), 5.0)
