extends SceneTree
## 엔딩 크레딧 예약(본편 완결 → credits_due)과 기록 뜨기, 파견 엽전 보상, 세 주인공 말투 확인
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("  ✓ " if ok else "  ✗ ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var NG = load("res://scripts/systems/NewGameSetup.gd")
	var CR = load("res://scripts/ui/CreditsRoll.gd")
	var OS_ = load("res://scripts/systems/OutpostSystem.gd")
	var CS = load("res://scripts/systems/CompanionSystem.gd")
	for pair in [["cls_merchant", "sc_jeju_mandeok"], ["cls_eosa", "sc_main_eosa"], ["cls_dosa", "sc_main_dosa"]]:
		NG.new_game(pair[0], pair[1])
		var mid := String(db.get_row(pair[1]).get("main", ""))
		if not gs.events_state.has(mid):
			ES.start(mid)
		check(gs.credits_due == "", "%s: 시작할 때 크레딧 예약 없음" % mid)
		var chapters: int = db.get_row(mid).get("chapters", []).size()
		for i in chapters - 1:
			ES.complete(mid)
		check(gs.credits_due == "" and not gs.ending_seen, "%s: 마지막 장 전에는 예약 없음" % mid)
		ES.complete(mid)
		check(gs.ending_seen and gs.credits_due in ["ending", "true"], "%s: 완결하면 크레딧 예약(%s)" % [mid, gs.credits_due])
		var snap: Dictionary = CR.snapshot()
		check(String(snap["class"]) == pair[0] and String(snap["name"]) != "" and snap["stats"].size() == 5, "%s: 여정 기록" % mid)
		var pics: Array = CR.PICTURES[pair[0]]
		check(pics.all(func(p): return ResourceLoader.exists("res://assets/illust/%s.png" % p)), "%s: 결말 그림 파일" % mid)
		check(not JSON.stringify(gs.serialize_state()).contains("credits_due"), "%s: 예약은 저장하지 않음" % mid)
	var called := [false]
	CR.roll(root, "ending", CR.snapshot(), func(): called[0] = true)
	check(called[0] and not CR.active(), "화면 없는 환경에서는 바로 끝남")
	NG.new_game("cls_eosa", "sc_main_eosa")
	check(gs.credits_due == "", "새 게임이면 예약이 지워짐")

	CS.add_companion("cp_bobusang", false)
	gs.home_node = OS_.start_home("cls_eosa")
	gs.outpost_lv = 1
	gs.money = 0
	OS_._settle("cp_bobusang", {"type": "bobusang", "days": 7})
	var want := int(round((OS_.MONEY_BASE + 7.0 * CS.tier_of("cp_bobusang")) * 7 * (1.0 + 0.04 * OS_.home_dev())))
	check(gs.money == want, "보부상 파견 7일 엽전 %d냥(기대 %d냥)" % [gs.money, want])

	var same := 0
	for e in db.table("20_events.json", "events"):
		if String(e["id"]).begins_with("ev_her_"):
			same += _same(e)
	check(same <= 1, "유산 의뢰에서 세 주인공이 똑같이 하는 말 %d줄(1줄은 상황 설명)" % same)
	print("== 결과: %s ==" % ("전부 통과" if fails == 0 else "%d개 실패" % fails))
	quit(0 if fails == 0 else 1)


func _same(o) -> int:
	var n := 0
	if o is Dictionary:
		if String(o.get("who", "")).begins_with("hero") and o.has("text"):
			var hv: Dictionary = o.get("hero_variants", {})
			if hv.is_empty() or (hv.get("merchant") == hv.get("eosa") and hv.get("eosa") == hv.get("dosa")):
				n += 1
		for v in o.values():
			n += _same(v)
	elif o is Array:
		for v in o:
			n += _same(v)
	return n
