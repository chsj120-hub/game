extends SceneTree
## 저장 안전 회귀 검사: 빈/손상 세이브가 진행을 지우지 않고, 쓰기·교체 실패에도 기존 저장이 남고, 본 파일 손상 시 .bak 으로 복구된다.
## 실제 user://save.json 은 검사 전에 따로 빼 두었다가 끝나면 되돌린다.

var gs
var SS
var NGS
var fail := false
var _hold := {}


func _initialize() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[SAVE] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _stash_real() -> void:
	for p in [gs.SAVE_PATH, SS.backup_path()]:
		if FileAccess.file_exists(p):
			_hold[p] = FileAccess.get_file_as_string(p)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_real() -> void:
	for p in [gs.SAVE_PATH, SS.backup_path(), gs.SAVE_PATH + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for p in _hold.keys():
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_string(_hold[p])
		f.close()


func _write_raw(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("GameState")
	SS = load("res://scripts/systems/SaveSystem.gd")
	NGS = load("res://scripts/systems/NewGameSetup.gd")
	_stash_real()

	# 1) 검증: 빈 객체·배열·필수 칸 누락·자료형 손상은 거른다
	check(SS.validate({}) != "", "빈 JSON 객체는 거부")
	check(SS.validate([]) != "", "배열은 거부")
	check(SS.validate({"class_id": "cls_eosa"}) != "", "버전 없는 세이브는 거부")
	check(SS.validate({"class_id": "cls_eosa", "save_version": 3, "inventory": []}) != "", "inventory 가 배열이면 거부")
	check(SS.validate({"class_id": "cls_eosa", "save_version": 3, "money": 10}) == "", "최소 세이브는 허용")

	# 2) 빈 세이브로는 현재 진행 상태가 초기화되지 않는다
	NGS.new_game("cls_eosa", "")
	gs.money = 4321
	check(not gs.deserialize_state({}), "deserialize_state({}) 는 false")
	check(gs.money == 4321, "거부된 불러오기는 현재 상태를 건드리지 않음")

	# 3) 정상 저장 → 불러오기
	gs.current_node = "ND_17_TOWN_JOCHEON"
	gs.inside_node = true
	var d: Dictionary = gs.serialize_state(false)
	var err: String = SS._write_safely(JSON.stringify(d, "\t"))
	check(err == "", "정상 저장 성공 (%s)" % err)
	check(SS.load_game(), "정상 불러오기")
	check(gs.money == 4321, "불러오기 후 값 유지")

	# 4) 두 번째 저장 때 .bak 이 만들어진다
	gs.money = 7777
	err = SS._write_safely(JSON.stringify(gs.serialize_state(false), "\t"))
	check(err == "" and FileAccess.file_exists(SS.backup_path()), "재저장 시 직전 기록이 .bak 으로 남음")

	# 5) 본 파일이 손상되면 .bak 으로 복구
	_write_raw(gs.SAVE_PATH, "{ 손상된 내용")
	gs.money = 1
	check(SS.load_game(), "본 파일 손상 시 .bak 에서 복구")
	check(gs.money == 4321, ".bak 의 기록(직전 저장)이 복원됨")

	# 6) 본 파일·백업 모두 손상이면 false, 상태는 그대로
	_write_raw(gs.SAVE_PATH, "{}")
	_write_raw(SS.backup_path(), "not json")
	gs.money = 55
	check(not SS.load_game(), "둘 다 손상이면 불러오기 실패")
	check(gs.money == 55, "실패해도 현재 상태 유지")

	# 7) 손상본으로 좋은 백업을 덮지 않는다
	_write_raw(SS.backup_path(), JSON.stringify(d, "\t"))
	_write_raw(gs.SAVE_PATH, "garbage")
	err = SS._write_safely(JSON.stringify(gs.serialize_state(false), "\t"))
	check(err == "" and SS.validate(JSON.parse_string(FileAccess.get_file_as_string(SS.backup_path()))) == "", "손상된 본 파일은 백업을 덮지 않음")

	# 8) 저장·불러오기 50회 반복해도 값이 유지된다
	var ok_loop := true
	for i in 50:
		gs.money = 1000 + i
		if SS._write_safely(JSON.stringify(gs.serialize_state(false), "\t")) != "":
			ok_loop = false
			break
		gs.money = 0
		if not SS.load_game() or gs.money != 1000 + i:
			ok_loop = false
			break
	check(ok_loop, "저장·불러오기 50회 반복 무손실")

	_restore_real()
	print("[SAVE] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
