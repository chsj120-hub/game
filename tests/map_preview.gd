extends SceneTree
## 지도 화면 캡처(자유 이동 경로 미리보기 포함) — 프레임 8
var main: Control
var t := 0
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	t += 1
	if t == 2:
		main._new_game("merchant", "sc_jeju_mandeok")
		root.get_node("/root/GameState").dialogue_queue.clear()
	if t == 3:
		main._close_menu()
		main._on_command("map")
	if t == 4:
		var db = root.get_node("/root/DataDB")
		var gs2 = root.get_node("/root/GameState")
		gs2.spotted["ND_17_SHRINE_SAMSEONGHYEOL"] = true  # 지도 '?' 는 가까이 가서 본 곳(spotted)만
		gs2.spotted["ND_17_SEOWON_CHUSAYUBAEJI"] = true
		main.map_modal._select("ND_17_SHRINE_SAMSEONGHYEOL")
	return false
