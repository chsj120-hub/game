class_name SeaVoyage
extends Control
## 뱃길 장면: 배가 물결을 타고 건너간다. 몇 초 뒤 저절로 닫히고, 누르면 바로 닫힌다.

const SECONDS := 6.0
const INK := Color("20303f")

var _t := 0.0
var _boat: Texture2D
var _title := ""
var _sub := ""
var _night := false
var _on_close := Callable()
var _closing := false


static func open(host, e: Dictionary, on_close: Callable) -> void:
	var v := SeaVoyage.new()
	v._on_close = on_close
	v._title = "%s → %s" % [DataDB.display_name(String(e["from"])), DataDB.display_name(String(e["to"]))]
	v._sub = "뱃길 %d일" % int(e["days"])
	v._boat = Assets.tex("res://assets/ui/boats/%s.png" % ("joun" if String(e.get("boat", "")) == "mt_joun_ship" else "hwangpo"))
	v._night = GameState.is_night()
	host.overlay.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	v.move_to_front()
	AudioManager.play_sfx("ferry_water")


func _process(d: float) -> void:
	_t += d
	modulate.a = minf(1.0, minf(_t * 3.0, (SECONDS - _t) * 3.0 + 0.05))
	queue_redraw()
	if _t >= SECONDS:
		_close()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var sea_y := h * 0.6
	var top := Color("1d2b4a") if _night else Color("8ec5e6")
	var low := Color("4b5b86") if _night else Color("f6e3bd")
	for i in 12:
		draw_rect(Rect2(0, sea_y * i / 12.0, w, sea_y / 12.0 + 1), top.lerp(low, i / 11.0))
	draw_circle(Vector2(w * 0.78, h * 0.2), 54, Color("f5efd8") if _night else Color("ffd98a"))
	for k in 2:  # 멀어지는 섬 그림자
		var pts := PackedVector2Array([Vector2(0, sea_y)])
		var shift := _t * (14.0 + 18.0 * k)
		for x in range(0, int(w) + 41, 40):
			pts.append(Vector2(x, minf(sea_y - 3, sea_y - 26 - 22 * k - 26 * sin((x + shift) * 0.004 + k * 2.1) - 12 * sin((x + shift) * 0.011))))
		pts.append(Vector2(pts[-1].x, sea_y))
		draw_colored_polygon(pts, low.lerp(Color("3f6f86"), 0.45 + 0.2 * k))
	var deep := Color("16304f") if _night else Color("2f7f9f")
	draw_rect(Rect2(0, sea_y, w, h - sea_y), deep)
	_waves(sea_y, deep.lightened(0.18), 0)
	if _boat != null:
		var bw := w * 0.42
		var bh := bw * _boat.get_height() / _boat.get_width()
		var x := lerpf(w * 0.08, w * 0.5, _t / SECONDS)
		draw_set_transform(Vector2(x + bw * 0.5, sea_y + 74 + 7 * sin(_t * 1.9)), 0.022 * sin(_t * 1.5))
		draw_texture_rect(_boat, Rect2(-bw * 0.5, -bh, bw, bh), false)
		draw_set_transform(Vector2.ZERO)
	for i in range(1, 6):
		_waves(sea_y + 34 + i * 46, deep.lightened(0.14 - 0.03 * i), i)
	var f: Font = Assets.font_bold if Assets.font_bold != null else get_theme_default_font()
	draw_string_outline(f, Vector2(0, h * 0.14), _title, HORIZONTAL_ALIGNMENT_CENTER, w, 46, 10, Color(1, 1, 1, 0.85))
	draw_string(f, Vector2(0, h * 0.14), _title, HORIZONTAL_ALIGNMENT_CENTER, w, 46, INK)
	draw_string_outline(f, Vector2(0, h * 0.2), _sub, HORIZONTAL_ALIGNMENT_CENTER, w, 28, 8, Color(1, 1, 1, 0.85))
	draw_string(f, Vector2(0, h * 0.2), _sub, HORIZONTAL_ALIGNMENT_CENTER, w, 28, INK)


## 바다 싸움의 배경: 수평선과 다가온 배, 그 앞에 우리 배의 갑판. ground = 발이 닿는 줄
static func paint_deck(ci: CanvasItem, area: Vector2, ground: float, night: bool) -> void:
	var sea_y := area.y * 0.46
	var top := Color("1d2b4a") if night else Color("8ec5e6")
	var low := Color("4b5b86") if night else Color("f6e3bd")
	for i in 12:
		ci.draw_rect(Rect2(0, sea_y * i / 12.0, area.x, sea_y / 12.0 + 1), top.lerp(low, i / 11.0))
	ci.draw_circle(Vector2(area.x * 0.2, area.y * 0.2), 40, Color("f5efd8") if night else Color("ffd98a"))
	var deep := Color("16304f") if night else Color("2f7f9f")
	ci.draw_rect(Rect2(0, sea_y, area.x, area.y - sea_y), deep)
	var foe := Assets.tex("res://assets/ui/boats/joun.png")
	if foe != null:  # 맞은편에 바짝 붙은 배
		var fw := area.x * 0.36
		var fh := fw * foe.get_height() / foe.get_width()
		ci.draw_texture_rect(foe, Rect2(area.x * 0.6, sea_y + 66 - fh, -fw, fh), false, Color(0.5, 0.55, 0.75) if night else Color(0.82, 0.82, 0.88))
	for k in 5:  # 물결
		var y := sea_y + 24.0 + k * 30.0
		for x in range(-60 * (k % 2), int(area.x), 150):
			ci.draw_rect(Rect2(x + 37 * k, y, 74, 4), deep.lightened(0.24 - 0.03 * k))
	var wood := Color("4a3a34") if night else Color("9a6b42")
	var rail := ground - 74.0
	ci.draw_rect(Rect2(0, rail + 26, area.x, area.y - rail - 26), wood)
	for x in range(40, int(area.x), 210):  # 난간 기둥
		ci.draw_rect(Rect2(x, rail, 20, 60), wood.darkened(0.25))
	ci.draw_rect(Rect2(0, rail, area.x, 16), wood.darkened(0.12))
	ci.draw_rect(Rect2(0, rail + 26, area.x, 6), wood.darkened(0.45))
	for k in 5:  # 갑판 널
		var y2 := rail + 58.0 + k * 30.0
		ci.draw_rect(Rect2(0, y2, area.x, 3), wood.darkened(0.32))
		for x in range(90 + 130 * (k % 2), int(area.x), 390):
			ci.draw_rect(Rect2(x, y2, 3, 30), wood.darkened(0.32))


func _waves(y: float, c: Color, seed_i: int) -> void:
	var pts := PackedVector2Array([Vector2(0, size.y)])
	for x in range(0, int(size.x) + 25, 24):
		pts.append(Vector2(x, y + (5.0 + seed_i) * sin((x + _t * (60 + 26 * seed_i)) * 0.018 + seed_i * 1.7)))
	pts.append(Vector2(pts[-1].x, size.y))
	draw_colored_polygon(pts, c)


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
