extends SceneTree
## v2 화풍 인게임 예시 캡처: 필드 → 거점 시설 메뉴 → 거점 대화 → 전투
## godot --path . --write-movie out.png --fixed-fps 4 --quit-after 70 -s tests/ui_v2_preview.gd
## 프레임: 10=필드  20=거점 메뉴  32=대화  60=전투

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
		3:
			main._close_menu()
			gs.weather = "clear"
			gs.stats_changed.emit()
			if main.traveler:
				main.traveler.moving = true
		14:
			if main.traveler:
				main.traveler.moving = false
			main._on_command("here")
		24:
			main._close_menu()
			gs.dialogue_queue.append({"dialogue": {
				"bg": "ND_17_CITY_JEJUMOKJEJUEUPSEONG", "title": "제주목 관아",
				"cast": ["hero", "npc:official:제주 목사"],
				"lines": [
					{"who": "npc:official:제주 목사", "text": "양인으로 돌아가 무엇을 하려느냐?"},
					{"who": "hero", "text": "포구에 객주를 열어 뭍과 섬을 잇겠습니다!"},
				]}})
			main._pump_dialogue()
		30:
			if main.dlg:
				main.dlg._finish_typing()
		40:
			if main.dlg:
				main.dlg._skip()
		44:
			main._begin_battle({"id": "preview", "name": "도채비 출몰", "waves": [["en_jeju_dochaebi", "en_jeju_yeonggam"]]}, "")
		50:
			var b = _find(main.battle, "건너뛰기")
			if b:
				b.pressed.emit()
	return false


func _find(n: Node, sub: String) -> Button:
	if n is Button and sub in n.text and n.is_visible_in_tree():
		return n
	for c in n.get_children():
		var r := _find(c, sub)
		if r:
			return r
	return null
