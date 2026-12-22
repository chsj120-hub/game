extends SceneTree
## 김만덕 시나리오 단계 대화 캡처: 2장 서귀포(잠녀) — 프레임 14
var main: Control
var t := 0
func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
func _process(_d: float) -> bool:
	t += 1
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	if t == 2:
		main._new_game("merchant", "sc_jeju_mandeok")
		gs.dialogue_queue.clear()
	if t == 4:
		main._close_menu()
		var ev: Dictionary = {}
		for e in db.table("20_events.json", "main_scenarios"):
			if e["id"] == "ev_main_mandeok":
				ev = e
		var st: Dictionary = ev["chapters"][1]["stages"][1]
		gs.current_node = String(st["node"])
		var d: Dictionary = load("res://scripts/systems/DialogueSystem.gd").from_stage("ev_main_mandeok", st)
		gs.dialogue_queue.append({"dialogue": d})
		main._pump_dialogue()
	if t == 10 and main.dlg:
		main.dlg._finish_typing()
	return false
