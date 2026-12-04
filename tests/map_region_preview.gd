extends SceneTree
## 권역 지도 캡처(다른 권역 보기): godot --path . --write-movie out.png --fixed-fps 4 --quit-after 8 -s tests/map_region_preview.gd -- MAP_08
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
		root.get_node("/root/Settings").data["tutorial"] = false
	if t == 3:
		main._close_menu()
		main._refresh_tutorial()
		main._on_command("map")
		var args := OS.get_cmdline_user_args()
		main.map_modal.region_view = args[0] if args.size() > 0 else "MAP_08"
		main.map_modal.overworld = false
		main.map_modal.queue_redraw()
	return false
