class_name FreePath
extends RefCounted
## 자유 이동 길찾기: 권역 지형 마스크(R 채널)를 CELL px 격자로 줄여 A* 로 경로를 찾는다.
##  R: 0–31 통행불가(바다·절벽) · 32–95 강·수계(원칙적으로 못 건넘) · 96–191 산악(느림) · 192–255 평지/관로
##  강은 건널 곳에서만 건넌다(v3): ① 여울목 = 마스크 B ≥ 128 ② 다리 = 길(간선)이 강을 지나는 칸
##  ③ 나루 = 나루터(ferry) 시설이 있는 거점의 길 ④ 거점 바로 옆(반경 LANDING 칸)은 선착장·둑으로 봄.
##  건널 곳 목록은 crossings() 로 지도에 표시. 마스크가 없으면 직선 경로.
## 결과: 지도 좌표(권역 지도 px) 점 목록. 시작·끝은 클릭한 위치 그대로.

const CELL := 16
const COST_PLAIN := 1.0
const COST_MOUNTAIN := 2.4
const COST_FORD := 1.6     ## 여울·다리·나루를 건너는 칸
const LANDING := 3         ## 거점 둘레 몇 칸까지 물가를 디딜 수 있나
const MAX_EXPAND := 60000

static var _grids: Dictionary = {}  ## region -> {w, h, cost: PackedFloat32Array (0 = 통행불가), crossings: [{pos, kind}]}


static func _map_size() -> Vector2:
	var ms: Array = DataDB.docs.get("regions.json", {}).get("map_size", [3840, 2160])
	return Vector2(float(ms[0]), float(ms[1]))


const GRID_CACHE_MAX := 4  ## [P2] 권역 격자 캐시 상한(오래된 권역부터 해제)


static func _grid(region: String) -> Dictionary:
	if _grids.has(region):
		var hit: Dictionary = _grids[region]
		if _grids.keys()[-1] != region:  # 최근 사용 순서로 맨 뒤에
			_grids.erase(region)
			_grids[region] = hit
		return hit
	var path := String(DataDB.get_row(region).get("mask_texture", ""))
	var g := {}
	var pre := _load_prebuilt(region)  # data/grids/<region>.bin (tools/gen_grids.py — 셀 16×16 전체로 강 판정)
	if not pre.is_empty() or (path != "" and ResourceLoader.exists(path)):
		var ms := _map_size()
		var w := int(ms.x) / CELL
		var h := int(ms.y) / CELL
		var cost := PackedFloat32Array()
		cost.resize(w * h)
		var water := {}  ## 아직 못 건너는 강 칸
		var ferry_cells := {}  ## 실제 나루로 건너는 칸 -> 나루 노드 id(뱃삯)
		var fords := {}
		if not pre.is_empty() and int(pre["w"]) == w and int(pre["h"]) == h:
			var cls: PackedByteArray = pre["cls"]
			for i in w * h:
				match cls[i]:
					4:
						cost[i] = COST_PLAIN
					3:
						cost[i] = COST_MOUNTAIN
					2:
						cost[i] = COST_FORD
						fords[i] = true
					1:
						water[i] = true
		else:  # 사전 격자가 없으면 셀 중심 1픽셀(가는 강을 놓칠 수 있음)
			var img: Image = (load(path) as Texture2D).get_image()
			var sx := float(img.get_width()) / ms.x
			var sy := float(img.get_height()) / ms.y
			for y in h:
				for x in w:
					var c := img.get_pixel(clampi(int((x + 0.5) * CELL * sx), 0, img.get_width() - 1), clampi(int((y + 0.5) * CELL * sy), 0, img.get_height() - 1))
					var r := c.r8
					var v := 0.0
					if r >= 192:
						v = COST_PLAIN
					elif r >= 96:
						v = COST_MOUNTAIN
					elif r >= 32:
						if c.b8 >= 128:
							v = COST_FORD
							fords[y * w + x] = true
						else:
							water[y * w + x] = true
					cost[y * w + x] = v
		var crossings := []
		# ② 다리 / ③ 나루: 길이 강 칸을 지나면 그 칸은 건널 수 있음
		for e in DataDB.edges_in(region):
			var a := DataDB.node_pos(String(e["a"]))
			var b := DataDB.node_pos(String(e["b"]))
			var ck := String(e.get("crossing", ""))  # v3 실제 나루·다리(build_world crossings)
			var ferry := ck == "나루" or (ck == "" and (String(e.get("terrain", "")) == "water" or DataDB.node_has(String(e["a"]), "ferry") or DataDB.node_has(String(e["b"]), "ferry")))
			var label := _crossing_label(e, ck)
			var cnode := _crossing_node(e) if ck == "나루" else _ferry_end(e)  # 실제 나루 노드에 닿는 다른 길도 그 나루의 배로 건넘(뱃삯)
			var steps := int(a.distance_to(b) / 8.0) + 1
			var run := []
			for i in steps + 1:
				var cc := _cell({"w": w, "h": h}, a.lerp(b, float(i) / steps))
				var ci := cc.y * w + cc.x
				var sea := ck == "나루" and cost[ci] <= 0.0 and not water.has(ci)  # 나루 길은 바다 칸도 배로 건넘
				if water.has(ci) or sea:
					cost[ci] = COST_FORD
					water.erase(ci)
					run.append(cc)
					if cnode != "":
						ferry_cells[ci] = cnode
				elif not run.is_empty():
					crossings.append({"pos": (Vector2(run[run.size() / 2]) + Vector2(0.5, 0.5)) * CELL, "kind": "나루" if ferry else "다리", "name": label, "real": ck != "", "node": _crossing_node(e) if ck != "" else ""})
					run = []
			if not run.is_empty():
				crossings.append({"pos": (Vector2(run[run.size() / 2]) + Vector2(0.5, 0.5)) * CELL, "kind": "나루" if ferry else "다리", "name": label, "real": ck != "", "node": _crossing_node(e) if ck != "" else ""})
		# ④ 거점 둘레 선착장·둑
		for n in DataDB.nodes_in(region):
			var nc := _cell({"w": w, "h": h}, DataDB.node_pos(String(n["id"])))
			var is_ferry := String(n.get("crossing", {}).get("kind", "")) == "나루"  # 실제 나루 앞 물가도 배로 건너는 칸
			for dy in range(-LANDING, LANDING + 1):
				for dx in range(-LANDING, LANDING + 1):
					var ci := clampi(nc.y + dy, 0, h - 1) * w + clampi(nc.x + dx, 0, w - 1)
					if water.has(ci):
						cost[ci] = COST_FORD
						if is_ferry:
							ferry_cells[ci] = String(n["id"])
		# ① 여울목: 이어진 여울 칸 덩어리마다 표시 1개
		var seen := {}
		for k in fords:
			if seen.has(k):
				continue
			var q := [k]
			seen[k] = true
			var sum := Vector2.ZERO
			var cnt := 0
			while not q.is_empty():
				var cur: int = q.pop_back()
				sum += Vector2(cur % w, cur / w)
				cnt += 1
				var cx: int = cur % w
				var cy: int = cur / w
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = cx + o.x
					var ny: int = cy + o.y
					if nx < 0 or nx >= w or ny < 0 or ny >= h:  # [M5] 행 경계 랩어라운드 방지
						continue
					var nb: int = ny * w + nx
					if fords.has(nb) and not seen.has(nb):
						seen[nb] = true
						q.append(nb)
			if cnt >= 2:
				crossings.append({"pos": (sum / cnt + Vector2(0.5, 0.5)) * CELL, "kind": "여울"})
		# 거점 바로 옆 물가(선착장)는 표시하지 않음 — 들판 한가운데의 다리·나루·여울목만
		var shown := []
		for cr in crossings:
			var near := false
			for n in DataDB.nodes_in(region):
				if Vector2(cr["pos"]).distance_to(DataDB.node_pos(String(n["id"]))) < (LANDING + 2) * CELL:
					near = true
					break
			if not near or bool(cr.get("real", false)):
				shown.append(cr)
		g = {"w": w, "h": h, "cost": cost, "crossings": shown, "ferry_cells": ferry_cells}
	_grids[region] = g
	while _grids.size() > GRID_CACHE_MAX:
		_grids.erase(_grids.keys()[0])
	return g


## tools/gen_grids.py 가 만든 사전 격자: b"KMG1" + uint16 w + uint16 h + w*h 바이트(0 불가·1 강·2 여울·3 산·4 평지)
static func _load_prebuilt(region: String) -> Dictionary:
	var p := "res://data/grids/%s.bin" % region
	if not FileAccess.file_exists(p):
		return {}
	var buf := FileAccess.get_file_as_bytes(p)
	if buf.size() < 8 or buf.slice(0, 4).get_string_from_ascii() != "KMG1":
		return {}
	var w := buf.decode_u16(4)
	var h := buf.decode_u16(6)
	if buf.size() < 8 + w * h:
		return {}
	return {"w": w, "h": h, "cls": buf.slice(8, 8 + w * h)}


static func _crossing_node(e: Dictionary) -> String:
	for id in [String(e["a"]), String(e["b"])]:
		if not DataDB.get_row(id).get("crossing", {}).is_empty():
			return id
	return ""


static func _ferry_end(e: Dictionary) -> String:
	for id in [String(e["a"]), String(e["b"])]:
		if String(DataDB.get_row(id).get("crossing", {}).get("kind", "")) == "나루":
			return id
	return ""


## 이 자리가 실제 나루로 건너는 물 위인가 → 나루 노드 id("" = 아님)
static func ferry_at(region: String, p: Vector2) -> String:
	var g := _grid(region)
	if g.is_empty():
		return ""
	var c := _cell(g, p)
	return String(g.get("ferry_cells", {}).get(c.y * int(g["w"]) + c.x, ""))


static func _crossing_label(e: Dictionary, ck: String) -> String:
	if ck == "":
		return ""
	for id in [String(e["a"]), String(e["b"])]:
		var c: Dictionary = DataDB.get_row(id).get("crossing", {})
		if not c.is_empty():
			return String(c.get("label", ""))
	return ""


## 지도에 그릴 강 건널 곳 [{pos, kind: 다리/나루/여울, name: 실제 이름(있으면), real}]
static func crossings(region: String) -> Array:
	return _grid(region).get("crossings", [])


## 클릭 지점이 걸을 수 있는 땅인지(바다·절벽이면 false)
static func walkable(region: String, p: Vector2) -> bool:
	var g := _grid(region)
	if g.is_empty():
		return true
	var c := _cell(g, p)
	return float(g["cost"][c.y * int(g["w"]) + c.x]) > 0.0


static func _cell(g: Dictionary, p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / CELL), 0, int(g["w"]) - 1), clampi(int(p.y / CELL), 0, int(g["h"]) - 1))


## 가장 가까운 걸을 수 있는 칸(해안 노드처럼 바다 칸 위에 찍힌 점 보정)
static func _nearest_open(g: Dictionary, c: Vector2i) -> Vector2i:
	var w := int(g["w"])
	var h := int(g["h"])
	var cost: PackedFloat32Array = g["cost"]
	if cost[c.y * w + c.x] > 0.0:
		return c
	for r in range(1, 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var x := c.x + dx
				var y := c.y + dy
				if x >= 0 and y >= 0 and x < w and y < h and cost[y * w + x] > 0.0:
					return Vector2i(x, y)
	return c


## from → to 경로(지도 좌표). 길이 없으면 빈 배열
static func find(region: String, from: Vector2, to: Vector2) -> PackedVector2Array:
	var g := _grid(region)
	if g.is_empty():
		return PackedVector2Array([from, to])
	var w := int(g["w"])
	var h := int(g["h"])
	var cost: PackedFloat32Array = g["cost"]
	var s := _nearest_open(g, _cell(g, from))
	var e := _nearest_open(g, _cell(g, to))
	if cost[e.y * w + e.x] <= 0.0 or cost[s.y * w + s.x] <= 0.0:
		return PackedVector2Array()
	var si := s.y * w + s.x
	var ei := e.y * w + e.x
	var gsc := {si: 0.0}
	var came := {}
	var heap := [[0.0, si]]
	var closed := {}
	var expand := 0
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	while heap.size() > 0:
		var cur: int = TravelSystem._heap_pop(heap)[1]
		if cur == ei:
			break
		if closed.has(cur):
			continue
		closed[cur] = true
		expand += 1
		if expand > MAX_EXPAND:
			return PackedVector2Array()
		var cx := cur % w
		var cy := cur / w
		for d in dirs:
			var nx: int = cx + d.x
			var ny: int = cy + d.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var ni := ny * w + nx
			var cc := cost[ni]
			if cc <= 0.0:
				continue
			if d.x != 0 and d.y != 0 and (cost[cy * w + nx] <= 0.0 or cost[ny * w + cx] <= 0.0):
				continue  # 대각선으로 해안선 모서리를 뚫지 않음
			var step: float = cc * (1.4142 if d.x != 0 and d.y != 0 else 1.0)
			var nd: float = float(gsc[cur]) + step
			if not gsc.has(ni) or nd < float(gsc[ni]):
				gsc[ni] = nd
				came[ni] = cur
				var hx: float = absf(nx - e.x)
				var hy: float = absf(ny - e.y)
				TravelSystem._heap_push(heap, [nd + (hx + hy - 0.5858 * minf(hx, hy)), ni])
	if not came.has(ei) and si != ei:
		return PackedVector2Array()
	var cells: Array[int] = [ei]
	var c := ei
	while c != si:
		c = came[c]
		cells.push_front(c)
	return _smooth(g, from, to, cells)


## 격자 경로 → 시야가 트인 구간은 직선으로 합쳐 자연스러운 길로
static func _smooth(g: Dictionary, from: Vector2, to: Vector2, cells: Array[int]) -> PackedVector2Array:
	var w := int(g["w"])
	var pts := PackedVector2Array([from])
	var anchor := from
	var last_ok := from
	for i in range(1, cells.size()):
		var p := Vector2((cells[i] % w + 0.5) * CELL, (cells[i] / w + 0.5) * CELL)
		if _clear(g, anchor, p):
			last_ok = p
		else:
			pts.append(last_ok)
			anchor = last_ok
			last_ok = p
	if last_ok != anchor:
		pts.append(last_ok)
	pts.append(to)
	return pts


## 두 점 사이가 같은 지형 비용 이하로만 이어지는지(바다·더 험한 땅을 가로지르지 않음)
static func _clear(g: Dictionary, a: Vector2, b: Vector2) -> bool:
	var w := int(g["w"])
	var cost: PackedFloat32Array = g["cost"]
	var n := int(a.distance_to(b) / (CELL * 0.5)) + 1
	var base := cost[_cell(g, a).y * w + _cell(g, a).x]
	for i in n + 1:
		var c := _cell(g, a.lerp(b, float(i) / n))
		var v := cost[c.y * w + c.x]
		if v <= 0.0 or v > maxf(base, COST_PLAIN) + 0.01:
			return false
	return true


static func length_li(pts: PackedVector2Array) -> float:
	var d := 0.0
	for i in range(1, pts.size()):
		d += pts[i - 1].distance_to(pts[i])
	return d / float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0))
