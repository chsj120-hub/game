class_name StampMap
extends Control
## 답사 도록의 도장 지도: 전국 지도 한 장에 고장마다 도장 네 개(지도·유산·이야기·우호)를 찍어 보여 준다

const INK := Color(0.75, 0.13, 0.1)
const SEAL := 21.0

var _marks := []  ## [{pos, name, done[4]}]


## 아직 발을 들이지 않은 고장은 셈하지 않는다(지도 칸을 세는 일이 무겁다)
static func marks() -> Array:
	var gs := GameState
	var out := []
	for r in DataDB.regions():
		var id := String(r["id"])
		var been: bool = gs.flags.get("map_seen", {}).has(id) or RegionStamps.earned(id) > 0
		var st := RegionStamps.status(id) if been else {}
		out.append({"region": id, "pos": r.get("overworld_pos", [0.5, 0.5]), "name": String(RegionStamps.TITLES[id]) if RegionStamps.earned(id) >= 4 else String(r["name"]),
			"done": RegionStamps.KEYS.map(func(k): return been and bool(st[k]["done"]))})
	return out


static func total(list: Array) -> int:
	var n := 0
	for m in list:
		n += m["done"].count(true)
	return n


func setup(width: float) -> void:
	var ow := Assets.overworld()
	custom_minimum_size = Vector2(width, width * (float(ow.get_height()) / ow.get_width() if ow else 1.43))
	_marks = marks()
	queue_redraw()


func _draw() -> void:
	var ow := Assets.overworld()
	if ow:
		draw_texture_rect(ow, Rect2(Vector2.ZERO, size), false)
	var font := get_theme_default_font()
	for m in _marks:
		var c := Vector2(float(m["pos"][0]) * size.x, clampf(float(m["pos"][1]) * size.y, 24, size.y - 42))
		for i in 4:
			var q := Rect2(c + Vector2((i % 2) * SEAL - SEAL, floorf(i / 2.0) * SEAL - SEAL), Vector2(SEAL - 2, SEAL - 2))
			var done: bool = m["done"][i]
			draw_rect(q, INK if done else Color(0.98, 0.94, 0.84, 0.75))
			draw_rect(q, INK if done else Color(0.45, 0.33, 0.2, 0.7), false, 1.5)
			draw_string(font, q.position + Vector2(0, 15), String(RegionStamps.NAMES[RegionStamps.KEYS[i]]).left(1), HORIZONTAL_ALIGNMENT_CENTER, SEAL - 2, 14, Color.WHITE if done else Color(0.45, 0.33, 0.2))
		var at := c + Vector2(-60, SEAL + 14)
		draw_string_outline(font, at, m["name"], HORIZONTAL_ALIGNMENT_CENTER, 120, 15, 5, Color(0.98, 0.94, 0.84, 0.95))
		draw_string(font, at, m["name"], HORIZONTAL_ALIGNMENT_CENTER, 120, 15, INK if false not in m["done"] else Color(0.2, 0.12, 0.05))
