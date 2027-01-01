class_name SeaVoyage
extends Control
## 뱃길 장면: 일행을 태운 배가 물결을 타고 건너간다. 몇 초 뒤 저절로 닫히고, 누르면 바로 닫힌다.
## 풍경은 걷기 화면의 강 그림을 쓴다(Landscape).

const SECONDS := 6.0
## 배 그림마다 사람이 설 자리: [뱃전이 시작하는 높이(그림 높이 비율), 일행 자리 x, 주인공 자리 x]
const DECK := {"joun": [0.765, 0.4, 0.78], "hwangpo": [0.705, 0.4, 0.72]}

var _t := 0.0
var _boat: Texture2D
var _kind := "hwangpo"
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
	v._kind = "joun" if String(e.get("boat", "")) == "mt_joun_ship" else "hwangpo"
	v._boat = Assets.tex("res://assets/ui/boats/%s.png" % v._kind)
	v._night = GameState.is_night()
	v.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	var scroll := _t * 150.0
	var sea_y := size.y * 0.56
	Landscape.sea(self, size, sea_y, scroll, _night)
	if _boat != null:
		var bw := w * 0.52
		var bh := bw * _boat.get_height() / _boat.get_width()
		var foot := Vector2(lerpf(w * 0.34, w * 0.56, _t / SECONDS), sea_y + 210.0 + 7.0 * sin(_t * 1.9))
		draw_set_transform(foot, 0.018 * sin(_t * 1.5))
		_crew(bw, bh)
		var c := Landscape.tint(_night)
		draw_texture_rect(_boat, Rect2(-bw * 0.5, -bh, bw, bh), false, c)
		draw_set_transform(Vector2.ZERO)
		_foam(foot + Vector2(0, -26), bw)
		Landscape.water(self, size, foot.y - 20.0, scroll * 0.5, _night, sea_y)  # 뱃바닥은 물에 잠긴다
	UiKit.draw_head(self, _title, _sub)


## 뱃전 뒤에 선 주인공과 일행(배 그림보다 먼저 그려 다리가 뱃전에 가린다)
func _crew(bw: float, bh: float) -> void:
	var at: Array = DECK[_kind]
	var deck := -bh * (1.0 - float(at[0])) + 34.0
	var gs := GameState
	var c := Landscape.tint(_night)
	var k := 1.5
	for i in range(mini(gs.party.size(), 3) - 1, -1, -1):
		var crew := Assets.sprite_sheet("crew_" + gs.class_id, str(i + 1))
		if crew:
			var cs := crew.get_size() * k
			draw_texture_rect(crew, Rect2(Vector2(bw * (float(at[1]) - 0.5 + 0.11 * (2 - i)) - cs.x / 2.0, deck - cs.y), cs), false, c)
	var hero := Assets.sprite_sheet("hero_" + gs.class_id, "idle")
	if hero:
		var hs := 128.0 * k * 1.02
		draw_texture_rect_region(hero, Rect2(Vector2(bw * (float(at[2]) - 0.5) - hs / 2.0, deck - hs), Vector2(hs, hs)), Rect2(0, 0, 128, 128), c)


## 배 둘레에 이는 흰 물거품
func _foam(at: Vector2, bw: float) -> void:
	for i in 26:
		var k := fposmod(_t * 0.55 + i / 26.0, 1.0)
		var x := at.x + bw * (0.46 - k * 1.05)
		var y := at.y + 4.0 * sin(i * 2.4 + _t * 3.0)
		draw_rect(Rect2(snappedf(x, 3.0), snappedf(y, 3.0), 18.0 + 9.0 * (i % 4), 6.0), Color(Color(0.95, 0.98, 1.0) * Landscape.tint(_night), 0.75 * (1.0 - k * 0.7)))


## 바다 싸움의 배경: 수평선과 다가온 배, 그 앞에 우리 배의 갑판. ground = 발이 닿는 줄
static func paint_deck(ci: CanvasItem, area: Vector2, ground: float, night: bool) -> void:
	var sea_y := area.y * 0.46
	Landscape.sea(ci, area, sea_y, 300.0, night)
	var foe := Assets.tex("res://assets/ui/boats/joun.png")
	if foe != null:  # 맞은편에 바짝 붙은 배
		var fw := area.x * 0.36
		var fh := fw * foe.get_height() / foe.get_width()
		ci.draw_texture_rect(foe, Rect2(area.x * 0.6, sea_y + 66 - fh, -fw, fh), false, Color(0.5, 0.55, 0.75) if night else Color(0.82, 0.82, 0.88))
		Landscape.water(ci, area, sea_y + 54.0, 150.0, night, sea_y)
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
