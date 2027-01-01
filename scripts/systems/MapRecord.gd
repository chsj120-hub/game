class_name MapRecord
extends RefCounted
## 지도 채우기: 걸어 다닌 둘레가 밝아지고, 걸어서 닿는 땅을 모두 밝히면 그 권역 지도가 완성된다.
## 화면의 안개와 백분율은 같은 칸(64px)을 쓴다. 밝힌 칸은 flags["map_seen"][권역]에 글자로 담아 저장한다.

const CELL := 64
const RADIUS := 520.0
const HALF_REWARD := {"rep": 40, "sa": 20, "days": 1.0}
const FULL_REWARD := {"rep": 120, "sa": 60, "days": 2.5}
const DAY_COIN := [28, 43, 90, 163, 216]  ## 신분별 하루 벌이(냥)

static var _land := {}   ## 권역 -> {cells: PackedByteArray(1 = 걸어서 닿는 땅), n}
static var _seen := {}   ## 권역 -> {raw: String, cells: PackedByteArray}


static func _dims() -> Vector2i:
	var ms: Array = DataDB.docs.get("regions.json", {}).get("map_size", [3840, 2160])
	return Vector2i(ceili(float(ms[0]) / CELL), ceili(float(ms[1]) / CELL))


## 공개된 거점에서 걸어서(다리·나루·여울 포함) 닿는 땅이 조금이라도 든 칸
static func land(region: String) -> Dictionary:
	if _land.has(region):
		return _land[region]
	var dim := _dims()
	var cells := PackedByteArray()
	cells.resize(dim.x * dim.y)
	var g: Dictionary = FreePath._grid(region)
	var count := 0
	if not g.is_empty():
		var w := int(g["w"])
		var h := int(g["h"])
		var cost: PackedFloat32Array = g["cost"]
		var done := PackedByteArray()
		done.resize(w * h)
		var todo := PackedInt32Array()
		for n in DataDB.nodes_in(region):
			if n.get("hidden", false):
				continue
			var p := DataDB.node_pos(String(n["id"])) / FreePath.CELL
			var i := clampi(int(p.y), 0, h - 1) * w + clampi(int(p.x), 0, w - 1)
			if cost[i] > 0.0 and done[i] == 0:
				done[i] = 1
				todo.append(i)
		var per := CELL / FreePath.CELL
		var at := 0
		while at < todo.size():
			var i := todo[at]
			at += 1
			var x := i % w
			var y := i / w
			var c := (y / per) * dim.x + x / per
			if cells[c] == 0:
				cells[c] = 1
				count += 1
			# 네 이웃을 하나씩 적는다: 칸이 3만 개라 묶음으로 돌리면 지도를 열 때 걸린다
			if x + 1 < w and done[i + 1] == 0 and cost[i + 1] > 0.0:
				done[i + 1] = 1
				todo.append(i + 1)
			if x > 0 and done[i - 1] == 0 and cost[i - 1] > 0.0:
				done[i - 1] = 1
				todo.append(i - 1)
			if y + 1 < h and done[i + w] == 0 and cost[i + w] > 0.0:
				done[i + w] = 1
				todo.append(i + w)
			if y > 0 and done[i - w] == 0 and cost[i - w] > 0.0:
				done[i - w] = 1
				todo.append(i - w)
	_land[region] = {"cells": cells, "n": count}
	return _land[region]


## 밝힌 칸. 저장된 글자와 다르면(새 게임·불러오기) 다시 읽는다. 기록이 없으면 이제까지 들른 곳과 걸은 길로 채운다
static func seen(region: String) -> PackedByteArray:
	var all: Dictionary = GameState.flags.get("map_seen", {})
	var raw := String(all.get(region, ""))
	if raw != "" and _seen.has(region) and String(_seen[region]["raw"]) == raw:
		return _seen[region]["cells"]
	var dim := _dims()
	var cells := PackedByteArray()
	if raw != "":
		cells = Marshalls.base64_to_raw(raw)
	if cells.size() != dim.x * dim.y:
		cells = PackedByteArray()
		cells.resize(dim.x * dim.y)
		for nid in GameState.visited_nodes.keys():
			if DataDB.region_of_node(String(nid)) == region:
				_light(cells, DataDB.node_pos(String(nid)))
		for k in GameState.walked_edges.keys():
			var ab := String(k).split("|")
			if ab.size() == 2 and DataDB.region_of_node(ab[0]) == region and DataDB.region_of_node(ab[1]) == region:
				var a := DataDB.node_pos(ab[0])
				var b := DataDB.node_pos(ab[1])
				var steps := maxi(1, int(a.distance_to(b) / CELL))
				for s in steps + 1:
					_light(cells, a.lerp(b, float(s) / steps))
	_store(region, cells)
	return cells


static func _store(region: String, cells: PackedByteArray) -> void:
	var all: Dictionary = GameState.flags.get("map_seen", {})
	var raw := Marshalls.raw_to_base64(cells)
	all[region] = raw
	GameState.flags["map_seen"] = all
	_seen[region] = {"raw": raw, "cells": cells}


static func _light(cells: PackedByteArray, pos: Vector2) -> bool:
	var dim := _dims()
	var changed := false
	var r := int(RADIUS / CELL) + 1
	var cx := int(pos.x / CELL)
	var cy := int(pos.y / CELL)
	for y in range(maxi(0, cy - r), mini(dim.y, cy + r + 1)):
		for x in range(maxi(0, cx - r), mini(dim.x, cx + r + 1)):
			var i := y * dim.x + x
			if cells[i] == 0 and Vector2((x + 0.5) * CELL, (y + 0.5) * CELL).distance_to(pos) <= RADIUS:
				cells[i] = 1
				changed = true
	return changed


## 지나간 자리 둘레를 밝힌다. 새로 밝은 칸이 있으면 절반·완성 보답까지 챙긴다
static func light(region: String, pos: Vector2) -> void:
	if DataDB.get_row(region).is_empty():
		return
	var before := percent(region)
	var cells := seen(region).duplicate()
	if not _light(cells, pos):
		return
	_store(region, cells)
	if before < 100:
		_milestones(region, percent(region))


## 밝힌 땅 백분율(버림). 남은 칸이 하나라도 있으면 100 이 되지 않는다
static func percent(region: String) -> int:
	var l := land(region)
	if int(l["n"]) == 0:
		return 0
	var cells: PackedByteArray = l["cells"]
	var s := seen(region)
	var k := 0
	for i in cells.size():
		if cells[i] == 1 and s[i] == 1:
			k += 1
	return int(floor(100.0 * k / float(l["n"])))


static func complete(region: String) -> bool:
	return int(GameState.flags.get("map_done", {}).get(region, 0)) >= 100


static func hidden_all_found(region: String) -> bool:
	var hid: Array = DataDB.nodes_in(region).filter(func(n): return n.get("hidden", false))
	return not hid.is_empty() and hid.all(func(n): return GameState.discovered.has(n["id"]))


static func _milestones(region: String, pct: int) -> void:
	var gs := GameState
	var done: Dictionary = gs.flags.get("map_done", {})
	var got := int(done.get(region, 0))
	var nm := DataDB.display_name(region)
	if pct >= 50 and got < 50:
		done[region] = 50
		gs.flags["map_done"] = done
		var line := _reward(region, HALF_REWARD)
		gs.note("【%s 지도 절반】 관아 화원에게 그린 데까지 보냈습니다. %s" % [nm, line])
	if pct >= 100 and got < 100:
		done[region] = 100
		gs.flags["map_done"] = done
		var line := _reward(region, FULL_REWARD)
		gs.note("【%s 지도 완성】 %s" % [nm, line])
		gs.reveal_queue.append({"kind": "plain", "kicker": "지도 완성", "title": "%s 지도를 그려 냈다" % nm,
			"tex": String(DataDB.get_row(region).get("map_texture", "")),
			"lines": ["발로 밟은 길이 모두 종이 위에 남았다. 이제 이 고장에 빈 곳은 없다.", "관아 화원이 지도를 받아 들고 한참을 들여다보았다. %s" % line]})
		RegionStamps.check(region)


static func _reward(region: String, r: Dictionary) -> String:
	var gs := GameState
	var coin := int(round(float(DAY_COIN[clampi(gs.rank - 1, 0, 4)]) * float(r["days"])))
	gs.add_money(coin)
	gs.add_knowledge_xp("sa", int(r["sa"]))
	var rep: int = gs.add_reputation(int(r["rep"]), region)
	return "노자 %d냥 · 명성 +%d · 사(士) 배움 +%d" % [coin, rep, int(r["sa"])]


# ------------------------------------------------------------ 안개 그림
## 안개 그림(칸마다 한 점, 부드럽게 늘린다). 그릴 때는 cover() 크기로 늘려야 칸이 맞는다
static func fog_image(region: String, color: Color) -> Image:
	var dim := _dims()
	var img := Image.create(dim.x, dim.y, false, Image.FORMAT_RGBA8)
	var clear := complete(region)
	var s := seen(region)
	for i in s.size():
		var c := color
		c.a = 0.0 if clear or s[i] == 1 else color.a
		img.set_pixel(i % dim.x, i / dim.x, c)
	img.resize(dim.x * 4, dim.y * 4, Image.INTERPOLATE_BILINEAR)
	return img


## 안개 그림이 덮는 지도 크기(px)
static func cover() -> Vector2:
	return Vector2(_dims() * CELL)
