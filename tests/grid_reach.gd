extends SceneTree
## 자유 이동 격자 도달성 점검: 권역마다 가장 큰 땅덩어리(4방향 연결)에서 걸어서 닿지 않는 공개 노드 수
## godot --headless --path . -s tests/grid_reach.gd
## 섬·바다 건너 노드는 원래 뱃길(간선)로 가므로 0 이 아닐 수 있음 — 바꾸기 전후 비교용

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var db = root.get_node("/root/DataDB")
	var FP = load("res://scripts/world/FreePath.gd")
	var total := 0
	for r in db.table("regions.json", "regions"):
		var rid := String(r["id"])
		var g: Dictionary = FP._grid(rid)
		if g.is_empty():
			continue
		var w := int(g["w"])
		var h := int(g["h"])
		var cost: PackedFloat32Array = g["cost"]
		var comp := PackedInt32Array()
		comp.resize(w * h)
		comp.fill(-1)
		var sizes := []
		for s in w * h:
			if cost[s] <= 0.0 or comp[s] >= 0:
				continue
			var id := sizes.size()
			var q := [s]
			comp[s] = id
			var n := 0
			while not q.is_empty():
				var c: int = q.pop_back()
				n += 1
				var cx := c % w
				var cy := c / w
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = cx + o.x
					var ny: int = cy + o.y
					if nx < 0 or ny < 0 or nx >= w or ny >= h:
						continue
					var nb := ny * w + nx
					if cost[nb] > 0.0 and comp[nb] < 0:
						comp[nb] = id
						q.append(nb)
			sizes.append(n)
		var big := 0
		for i in sizes.size():
			if sizes[i] > sizes[big]:
				big = i
		var cut := []
		for nd in db.nodes_in(rid):
			if nd.get("hidden", false):
				continue
			var p: Vector2 = db.node_pos(String(nd["id"]))
			var c: Vector2i = FP._nearest_open(g, FP._cell(g, p))
			var ci: int = c.y * w + c.x
			if ci < 0 or ci >= w * h or comp[ci] != big:
				cut.append(String(nd["name"]))
		total += cut.size()
		print("[REACH] %s 덩어리 %d · 끊긴 공개 노드 %d %s" % [rid, sizes.size(), cut.size(), str(cut.slice(0, 8)) if cut.size() > 0 else ""])
	print("[REACH] 합계 끊긴 공개 노드 ", total)
	quit()
