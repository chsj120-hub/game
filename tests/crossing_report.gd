extends SceneTree
## 권역별 강 건널 곳 수(다리·나루·여울목) — godot --headless --path . -s tests/crossing_report.gd
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	await process_frame
	var db = root.get_node("/root/DataDB")
	var FP = load("res://scripts/world/FreePath.gd")
	for r in db.regions():
		var k := {}
		for c in FP.crossings(String(r["id"])):
			k[c["kind"]] = int(k.get(c["kind"], 0)) + 1
		print("[CROSS] %s %s %s" % [r["id"], r["name"], k])
	quit()
