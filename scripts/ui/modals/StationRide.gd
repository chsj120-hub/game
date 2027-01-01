class_name StationRide
extends Control
## 역참 쾌속 이동 장면: 좋은 말을 타고 길을 내달린다. 몇 초 뒤 저절로 닫히고, 누르면 바로 닫힌다.
## 그림은 걷는 화면의 하늘·산·길과 탈것·주인공 도트를 그대로 쓴다(Landscape).

const SECONDS := 4.0
const ROAD_Y := 864.0          ## 길이 시작하는 줄
const GROUND := 935.0          ## 말발굽이 닿는 줄
const SPEED := 2300.0          ## 가장 빠를 때 길이 흐르는 속도(px/초)
## 말 그림마다 안장이 놓인 자리(도트 좌표). 여기 없는 탈것이면 역참의 준마를 탄다
const SADDLE := {"mt_junma": Vector2(84, 30), "mt_warhorse": Vector2(84, 32), "mt_cheonma": Vector2(82, 48)}

var _t := 0.0
var _scroll := 0.0
var _title := ""
var _sub := ""
var _regions := []             ## [떠난 권역, 닿는 권역]
var _mount := "mt_junma"
var _night := false
var _on_close := Callable()
var _closing := false


static func open(host, e: Dictionary, on_close: Callable) -> void:
	var v := StationRide.new()
	v._on_close = on_close
	v._title = "%s → %s" % [DataDB.display_name(String(e["from"])), DataDB.display_name(String(e["to"]))]
	v._sub = "%s %.0f리 · %s" % ["하늘길" if String(e.get("mount", "")) == "mt_cheonma" else "역말로", float(e["li"]), FieldReport.fmt_minutes(int(e["minutes"]))]
	v._regions = [DataDB.region_of_node(String(e["from"])), DataDB.region_of_node(String(e["to"]))]
	v._mount = String(e.get("mount", "mt_junma"))
	v._night = GameState.is_night()
	v.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.overlay.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	v.move_to_front()
	AudioManager.play_sfx("horse")


## 이번에 탈 말: 천마로 날면 천마, 타고 있는 말이 좋은 말이면 그 말, 아니면 역참의 준마
static func pick_mount(flying: bool) -> String:
	if flying:
		return "mt_cheonma"
	var mine := String(GameState.equipped.get("mount", ""))
	return mine if GameState.mounted() and SADDLE.has(mine) else "mt_junma"


func _process(d: float) -> void:
	_t += d
	_scroll += d * SPEED * clampf(_t * 1.6 + 0.25, 0.0, 1.0)  # 출발하며 점점 빨라진다
	modulate.a = clampf(minf(_t * 4.0, (SECONDS - _t) * 4.0 + 0.05), 0.0, 1.0)
	queue_redraw()
	if _t >= SECONDS:
		_close()


func _draw() -> void:
	var tint := Landscape.tint(_night)
	Landscape.sky(self, size, 840.0, _scroll, _night)
	Landscape.land(self, size, String(_regions[0]), ROAD_Y, _scroll, _night)
	if _regions[1] != _regions[0]:  # 가는 동안 풍경이 다음 고장으로 바뀐다
		var k := clampf((_t / SECONDS - 0.4) * 4.0, 0.0, 1.0)
		if k > 0.0:
			Landscape.land(self, size, String(_regions[1]), ROAD_Y, _scroll, _night, k)
	_dust(tint)
	_rider(tint)
	for i in 14:  # 옆으로 스치는 바람
		var y := 150.0 + float((i * 137) % 760)
		var x := size.x - fposmod(_scroll * (1.2 + 0.09 * (i % 5)) + i * 431.0, size.x + 500.0)
		draw_rect(Rect2(x, y, 150.0 + 40.0 * (i % 4), 3.0), Color(1, 1, 1, 0.28))
	UiKit.draw_head(self, _title, _sub)


func _rider(tint: Color) -> void:
	var horse := Assets.sprite_sheet(_mount, "walk")
	if horse == null:
		return
	var fly := _mount == "mt_cheonma"
	var beat := _t * (7.0 if fly else 15.0)
	var hop := (sin(beat) * 16.0 + 120.0) if fly else absf(sin(beat)) * 22.0
	var px := 3.0  # 도트 한 칸
	var hs := horse.get_size() * px
	var foot := Vector2(size.x * lerpf(0.34, 0.52, _t / SECONDS), GROUND)
	if not fly:
		draw_colored_polygon(_ellipse(foot + Vector2(0, -12), hs.x * 0.36 - hop, 11.0), Color(0, 0, 0, 0.26))
	draw_set_transform(foot + Vector2(0, -hop), 0.05 * sin(beat * 1.0 + 0.8))
	draw_texture_rect(horse, Rect2(-hs.x * 0.5, -hs.y, hs.x, hs.y), false, tint)
	var hero := Assets.sprite_sheet("hero_" + GameState.class_id, "idle")
	if hero != null:  # 신발을 뺀 윗몸을 안장 위에 앉힌다
		var cut := 112.0
		var seat: Vector2 = (SADDLE[_mount] as Vector2) * px - Vector2(hs.x * 0.5, hs.y)
		var sway := 4.0 * sin(beat + 1.2)
		draw_texture_rect_region(hero, Rect2(seat.x - 64.0 * px, seat.y - 90.0 * px + sway, 128.0 * px, cut * px), Rect2(0, 0, 128, cut), tint)
	draw_set_transform(Vector2.ZERO)


func _dust(tint: Color) -> void:
	if _mount == "mt_cheonma":
		return
	var x0 := size.x * lerpf(0.34, 0.52, _t / SECONDS) - 200.0
	for i in 16:
		var k := fposmod(_t * 1.9 + i / 16.0, 1.0)
		var c := Color(0.86, 0.78, 0.64, 0.5 * (1.0 - k)) * tint
		draw_circle(Vector2(x0 - k * 420.0 + 26.0 * sin(i * 2.3), GROUND - 6.0 - k * (30.0 + 9.0 * (i % 5))), 10.0 + 30.0 * k, c)


func _ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 16:
		pts.append(center + Vector2(cos(TAU * k / 16.0) * rx, sin(TAU * k / 16.0) * ry))
	return pts


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_close()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey):
		return
	get_viewport().set_input_as_handled()  # 떠 있는 동안 지도(M) 같은 전역 단축키가 뒤에서 먹지 않게
	if ev.pressed and not ev.echo and ev.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	queue_free()
	if _on_close.is_valid():
		_on_close.call()
