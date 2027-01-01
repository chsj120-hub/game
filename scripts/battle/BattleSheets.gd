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
static var _textures: Dictionary = {}  ## 이름 -> 원본을 도트 그대로 키워 그리는 그림(CanvasTexture)


static func info(key: String) -> Dictionary:
	if not _loaded:
		_loaded = true
		var text := FileAccess.get_file_as_string(DIR + "fx.json")
		if text != "":
			var parsed = JSON.parse_string(text)
			if parsed is Dictionary:
				_index = parsed
	return _index.get(key, {})


## 키운 사본을 만들지 않는다: 첫 기술마다 멈추고, 열네 장을 다 쓰면 그림 메모리를 117MB 먹었다
static func texture(key: String) -> Texture2D:
	if not _textures.has(key):
		var crisp: CanvasTexture = null
		var sheet := Assets.tex(DIR + key + ".png")
		if sheet != null:
			crisp = CanvasTexture.new()
			crisp.diffuse_texture = sheet
			crisp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_textures[key] = crisp
	return _textures[key]


## 미리 읽어 둘 그림(WarmUp)
static func paths() -> Array:
	info("")
	return _index.keys().map(func(k): return DIR + String(k) + ".png")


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
	var cell := Vector2(float(row["w"]), float(row["h"]))
	var cols := maxi(1, int(row.get("cols", 1)))
	var src := Rect2(Vector2(i % cols, floori(i / float(cols))) * cell, cell)
	var anchor := Vector2(float(row["anchor"][0]), float(row["anchor"][1])) * k
	var at: Vector2 = v["to_pos"]
	ci.draw_set_transform(at, 0.0, Vector2(-1.0 if v.get("flip", false) else 1.0, 1.0))
	ci.draw_texture_rect_region(tex, Rect2(-anchor, cell * k), src)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
