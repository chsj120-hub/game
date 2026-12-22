extends SceneTree
## 실제 나루·다리가 강·바다 건너편과 이어지는지: 건널 곳 노드 → links 거점까지 자유 이동 길이 있는가
## godot --headless --path . -s tests/crossing_check.gd   (실패 시 exit 1)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	await process_frame
	var db = root.get_node("/root/DataDB")
	var FP = load("res://scripts/world/FreePath.gd")
	var fail := false
	for e in db.docs["regions.json"]["edges"]:
		if String(e.get("kind", "")) != "crossing":
			continue
		var r := String(db.region_of_node(String(e["a"])))
		var pts: PackedVector2Array = FP.find(r, db.node_pos(String(e["a"])), db.node_pos(String(e["b"])))
		var ok := pts.size() >= 2
		print("[CROSS] %s %s ↔ %s : %s" % ["✓" if ok else "✗", db.display_name(String(e["a"])), db.display_name(String(e["b"])), ("%.0f리" % FP.length_li(pts)) if ok else "길 없음"])
		fail = fail or not ok
	for r in ["MAP_01", "MAP_02", "MAP_08"]:
		var names := []
		for c in FP.crossings(r):
			if String(c.get("name", "")) != "":
				names.append("%s(%s)" % [c["name"], c["kind"]])
		print("[CROSS] %s 지도 표시: %s" % [r, ", ".join(PackedStringArray(names))])
	quit(1 if fail else 0)
