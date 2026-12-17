extends SceneTree
## 지형별 길 조각: 종류 고르기와 이어 붙이기

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("[ROAD] %s %s" % ["✓" if ok else "✗", what])
	if not ok:
		fails += 1


func _run() -> void:
	var cls = load("res://scripts/ui/RoadStrip.gd")
	_check(cls.kind_for("mountain", false, "town", 0) == "forest", "산길은 숲길")
	_check(cls.kind_for("road", true, "town", 0) == "shore", "물가는 해안·강변길")
	_check(cls.kind_for("road", false, "city", 0) == "highway", "대도시 언저리는 관도")
	_check(cls.kind_for("road", false, "town", 2) == "dirt", "가을 들길은 흙길")
	var strip = cls.new()
	var a := PlaceholderTexture2D.new()
	var b := PlaceholderTexture2D.new()
	strip._variants = {"forest": [a, b], "dirt": [], "shore": []}
	var repeated := false
	for i in range(1, 40):
		if strip.segment(i, "forest") == strip.segment(i - 1, "forest"):
			repeated = true
	_check(not repeated, "같은 조각이 연달아 나오지 않음")
	_check(strip.segment(39, "forest") == strip.segment(39, "shore"), "이미 정한 조각은 지형이 바뀌어도 유지")
	var empty = cls.new()
	empty._variants = {"forest": [], "dirt": []}
	_check(empty.segment(0, "forest") == null, "그림이 없으면 기존 길")
	print("[ROAD] 결과: %s" % ("통과" if fails == 0 else "실패"))
	quit(1 if fails > 0 else 0)
