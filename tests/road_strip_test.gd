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
	_check(cls.kind_for("mountain", "", "town", 0) == "forest", "산길은 숲길")
	_check(cls.kind_for("mountain", "", "fort", 0) == "pass", "성·절 근처 산길은 고갯길")
	_check(cls.kind_for("road", "sea", "town", 0) == "sea", "바다 옆은 해안길")
	_check(cls.kind_for("road", "river", "town", 0) == "river", "강 옆은 강변길")
	_check(cls.kind_for("road", "", "city", 0) == "highway", "대도시 언저리는 관도")
	_check(cls.kind_for("road", "", "town", 0) == "wall", "마을 앞은 돌담길")
	_check(cls.kind_for("road", "", "scenic", 2, "MAP_07") == "paddy", "호남 가을 들길은 논둑길")
	_check(cls.kind_for("road", "", "scenic", 2, "MAP_09") == "dirt", "그 밖의 가을 들길은 흙길")
	_check(cls.kind_for("road", "", "scenic", 0, "MAP_09") == "grass", "봄 들길은 수풀길")
	_check(cls.kind_for("road", "", "scenic", 0, "MAP_17") == "basalt", "제주는 현무암 돌길")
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
