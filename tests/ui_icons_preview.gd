extends SceneTree
## 아이콘 표시 확인용: 제주 김만덕 편 시작 → 배낭 → 장터 화면을 차례로 띄움.
## godot --path . --write-movie out.png --fixed-fps 2 --quit-after 12 -s tests/ui_icons_preview.gd

var main: Control
var t := 0


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	t += 1
	match t:
		2:
			main._new_game("merchant", "sc_jeju_mandeok")
			for id in ["food_kongnamul", "sp_jeju_gamgyul", "sp_jeju_malchong", "sp_jeju_jeonbok", "mat_jang", "fr_kongnamul", "eq_her_n001"]:
				root.get_node("/root/GameState").add_item(id, 2)  # -s 스크립트는 오토로드 이름을 컴파일 때 모름
		4:
			main._open_bag()
		8:
			main._open_shop()
	return false
