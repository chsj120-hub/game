extends SceneTree
## 빠른 테스트(QuickStart) 점검: 주인공 3명 × 시작 지점 3곳이 알맞게 갖춰지고, 엔딩이 제때 나오고, 저장이 실제 여정과 섞이지 않는다.

const HEROES := ["cls_merchant", "cls_eosa", "cls_dosa"]

var gs
var db
var QS
var ES
var SS
var NG
var main
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[QUICK] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _hash(p: String) -> String:
	return FileAccess.get_md5(p) if FileAccess.file_exists(p) else "없음"


func _run() -> void:
	for i in 4:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	QS = load("res://scripts/systems/QuickStart.gd")
	ES = load("res://scripts/systems/EventSystem.gd")
	SS = load("res://scripts/systems/SaveSystem.gd")
	NG = load("res://scripts/systems/NewGamePlusSystem.gd")
	for cls in HEROES:
		for mode in ["rich", "ending", "true"]:
			_check_start(cls, mode)
	_check_save()
	quit(1 if fail else 0)


func _check_start(cls: String, mode: String) -> void:
	main._quick_start(cls, mode)
	var tag := "%s/%s" % [cls, mode]
	var ok: bool = QS.on() and gs.class_id == cls and gs.rank == 5 and gs.money >= 100000 and not main.title_active
	check(ok, "%s: 신분 %d · 엽전 %d" % [tag, gs.rank, gs.money])
	check(gs.party == QS.PARTY and gs.hp == gs.hp_max(), "%s: 일행 %s · 체력 %d" % [tag, gs.party, gs.hp])
	var worn := 0
	for id in QS.GEAR[cls] + QS.GEAR_ALL:
		if id in gs.equipped.values():
			worn += 1
	check(worn == 7, "%s: 장비 %d/7 착용" % [tag, worn])
	check(gs.weight_ratio() < 0.7, "%s: 짐 %d%%" % [tag, int(gs.weight_ratio() * 100)])
	check(gs.credits_due == "", "%s: 시작하자마자 크레딧이 나오지 않는다" % tag)
	var eid: String = QS.story_id()
	if mode == "rich":
		check(eid.begins_with("ev_main_") and int(ES.state(eid).get("chapter", 0)) == 0, "%s: 1장부터" % tag)
		check(gs.heritage_state.is_empty() and gs.discovered.is_empty(), "%s: 유산과 숨은 곳은 찾을 거리로 남는다" % tag)
		QS.jump()
		check(gs.current_node == String(ES.current_stage(eid)["node"]) and gs.inside_node, "%s: 다음 이야기 장소로 간다(%s)" % [tag, gs.current_node])
		var n := 0
		while not gs.ending_seen and n < 60:  # 5장까지 [다음 장소로]·[건너뛰기]만으로 닿는다
			QS.jump()
			QS.skip_stage(QS.story_id())
			n += 1
		check(gs.ending_seen and gs.credits_due == "ending", "%s: 건너뛰며 엔딩까지 %d대목" % [tag, n])
		check(gs.home_node != "", "%s: 거점이 선다" % tag)
		return
	check(gs.home_node != "", "%s: 거점이 서 있다" % tag)
	check(gs.current_node == String(ES.current_stage(eid)["node"]), "%s: 마지막 대목 장소(%s)" % [tag, gs.current_node])
	check(gs.ending_seen == (mode == "true") and not bool(gs.flags.get("ch6_completed", false)), "%s: 아직 끝나지 않았다" % tag)
	if mode == "true":
		var left: Array = ES.hero_6ch_status()["items"].filter(func(x): return not x["done"])
		check(left.size() == 1, "%s: 남은 조건은 마지막 이야기뿐 %s" % [tag, left.map(func(x): return x["label"])])
	ES.resolve_stage(eid, {"ok": true})
	check(gs.credits_due == ("true" if mode == "true" else "ending"), "%s: 마지막 대목을 마치면 크레딧(%s)" % [tag, gs.credits_due])
	check(bool(gs.flags.get("ch6_completed", false)) == (mode == "true"), "%s: 진엔딩 판정" % tag)


func _check_save() -> void:
	var before := [_hash(gs.SAVE_PATH), _hash(gs.SAVE_PATH + ".bak"), _hash(NG.META_PATH)]
	main._quick_start("cls_eosa", "ending")
	check(SS.save_path() == SS.QUICK_PATH and SS.backup_path() == SS.QUICK_PATH + ".bak", "시험 저장은 다른 파일")
	check(gs.save_game() and FileAccess.file_exists(SS.QUICK_PATH), "시험 저장이 써진다")
	ES.resolve_stage(QS.story_id(), {"ok": true})
	NG.retire_to_ngplus("")
	check(FileAccess.file_exists(NG.QUICK_META_PATH), "시험 회차 기록이 따로 써진다")
	main._title_screen()
	check(SS.save_path() == gs.SAVE_PATH and NG.meta_path() == NG.META_PATH, "시작 화면은 실제 여정을 본다")
	main.title_view._show_test()
	main._quick_start("", "load")
	check(QS.on() and gs.class_id == "cls_eosa" and not main.title_active and SS.save_path() == SS.QUICK_PATH, "시험 이어하기")
	check(NG.start_ng_plus("cls_dosa", "sc_main_dosa", []) == "" and QS.on(), "시험 다음 회차도 시험 저장을 쓴다")
	check(before == [_hash(gs.SAVE_PATH), _hash(gs.SAVE_PATH + ".bak"), _hash(NG.META_PATH)], "실제 저장·회차 기록은 그대로")
	gs.new_game("cls_eosa", "sc_main_eosa")
	check(not QS.on() and SS.save_path() == gs.SAVE_PATH and QS.menu_entries(main).is_empty(), "보통 새 게임에는 시험 항목이 없다")
	for p in [SS.QUICK_PATH, SS.QUICK_PATH + ".bak", NG.QUICK_META_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
