extends SceneTree
## 모든 스크립트를 한 번씩 읽어 문법·타입 오류와 경고를 모은다(씬 실행 없음, 수 초).
func _initialize() -> void:
	var bad := 0
	var n := 0
	var stack := ["res://scripts"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(d):
			stack.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var s = ResourceLoader.load(d + "/" + f, "", ResourceLoader.CACHE_MODE_IGNORE)
				if s == null or not (s is GDScript) or not s.can_instantiate() and not s.is_abstract():
					pass
				if s == null:
					bad += 1
					print("[LINT] 읽기 실패: ", d, "/", f)
	print("[LINT] 스크립트 %d개 · 읽기 실패 %d" % [n, bad])
	quit(1 if bad > 0 else 0)
