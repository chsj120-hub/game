extends SceneTree
## 거점 화면 캡처: 프레임 8 = 거점 전경(왼쪽 시설 메뉴), 16 = 주막 선택(배경·사람·모달)
## godot --path . --write-movie out.png --fixed-fps 4 --quit-after 18 -s tests/city_preview.gd
var main: Control
var t := 0
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	t += 1
	var gs = root.get_node("/root/GameState")
	match t:
		2:
			main._new_game("merchant", "sc_jeju_mandeok")
			gs.dialogue_queue.clear()
			root.get_node("/root/Settings").data["tutorial"] = false
		3:
			main._close_menu()
			main._refresh_tutorial()
			main._enter_node()
		12:
			main._open_facility("jumak")
	return false
