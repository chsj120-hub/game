class_name BattleSheets
extends RefCounted
## 도트 전투 이펙트 시트 (assets/fx — tools/art/export_fx.mjs 로 뽑는다). 시트가 없으면 선·원 그리기로 남는다.

const DIR := "res://assets/fx/"
## 왼쪽→오른쪽 방향이 있어 적이 쓸 때 뒤집는 것
const DIRECTIONAL := ["slash", "wood", "shield"]
const BY_ELEMENT := {"weapon": "slash", "none": "slash", "fire": "fire", "water": "water", "wind": "wind",
	"earth": "earth", "wood": "wood", "metal": "metal", "holy": "holy", "yin": "dark"}

static var _index: Dictionary = {}
static var _loaded := false
static var _textures: Dictionary = {}  ## 이름 -> 정수배 확대본(흐려지지 않게)


static func info(key: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		var text := FileAccess.get_file_as_string(DIR + "fx.json")
		if text != "":
			var parsed = JSON.parse_string(text)
			if parsed is Dictionary:
				_index = parsed
	return _index.get(key, {})


static func texture(key: String) -> Texture2D:
	if not _textures.has(key):
		var big: Texture2D = null
		var path := DIR + key + ".png"
		if ResourceLoader.exists(path):
			var loaded := load(path) as Texture2D
			var img: Image = loaded.get_image() if loaded != null else null
			if img != null:
				if img.is_compressed():
					img.decompress()
				var k := maxi(1, int(info(key).get("scale", 1)))
				img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
				big = ImageTexture.create_from_image(img)
		_textures[key] = big
	return _textures[key]


## 이펙트 하나 추가. 발밑에 붙는 것은 feet, 몸에 붙는 것은 body 위치. 시트가 없으면 false.
static func add(list: Array, key: String, feet: Vector2, body: Vector2, by_enemy: bool) -> bool:
	var row := info(key)
	if row.is_empty() or texture(key) == null:
		return false
	list.append({"kind": "sheet", "sheet": key, "to_pos": feet if String(row["at"]) == "feet" else body,
		"flip": by_enemy and key in DIRECTIONAL, "t": 0.0, "dur": float(row["dur"]), "col": Color.WHITE})
	return true


static func draw(ci: CanvasItem, v: Dictionary) -> void:
	var key := String(v["sheet"])
	var row := info(key)
	var tex := texture(key)
	if tex == null or row.is_empty():
		return
	var frames := maxi(1, int(row.get("frames", 1)))
	var dur := maxf(0.01, float(v.get("dur", 0.4)))
	var i := clampi(int(float(v["t"]) / dur * frames), 0, frames - 1)
	var k := float(row.get("scale", 1.0))
	var cell := Vector2(float(row["w"]), float(row["h"])) * k
	var cols := maxi(1, int(row.get("cols", 1)))
	var src := Rect2(Vector2(i % cols, floori(i / float(cols))) * cell, cell)
	var anchor := Vector2(float(row["anchor"][0]), float(row["anchor"][1])) * k
	var at: Vector2 = v["to_pos"]
	ci.draw_set_transform(at, 0.0, Vector2(-1.0 if v.get("flip", false) else 1.0, 1.0))
	ci.draw_texture_rect_region(tex, Rect2(-anchor, cell), src)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
