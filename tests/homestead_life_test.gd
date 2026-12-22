extends SceneTree
## 거점 살림 검증: 그간 소식 한 줄 · 동료 안부(하루 1회·친밀도 상승) · 장 마무리 보고(보답)

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[HLIFE] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	var HL = load("res://scripts/systems/HomesteadLife.gd")
	var OS_ = load("res://scripts/systems/OutpostSystem.gd")
	var FS_ = load("res://scripts/systems/FacilitySystem.gd")
	var CS_ = load("res://scripts/systems/CompanionSystem.gd")
	main._new_game("cls_merchant")
	await create_timer(0.3).timeout
	gs.scenario_id = "sc_jeju_mandeok"
	load("res://scripts/systems/DialogueSystem.gd").apply_effects({"homestead": true})
	gs.current_node = gs.home_node
	# 소식
	var n: String = HL.news_line()
	check(n.begins_with("복순:") and n.length() > 10, "소식 한 줄(안내인 복순): " + n)
	# 안부
	check(HL.chat_open_count() == gs.companions.size(), "동료 수만큼 안부 가능")
	var cid := "cp_c01"
	if not gs.companions.has(cid):
		gs.companions[cid] = {"star": 1, "dupes": 0, "bond": 0}
	var b0: int = CS_.bond_of(cid)
	check(HL.chat(cid) == "", "안부 나누기 성공")
	check(CS_.bond_of(cid) > b0, "친밀도 상승 (%d → %d)" % [b0, CS_.bond_of(cid)])
	check(HL.chat(cid) != "", "같은 날 두 번은 안 됨")
	gs.minutes += 24 * 60
	check(HL.chat(cid) == "", "다음 날에는 다시 가능")
	var acts: Array = FS_.actions("homestead").map(func(a): return String(a["id"]))
	check("home_chat" in acts, "거점 메뉴에 [안부] 있음")
	# 보고
	check(HL.report_due() == 0 and not ("home_report" in acts), "처음에는 보고 없음")
	var cap0: int = OS_.stash_capacity()
	HL.on_chapter_done("ev_main_mandeok", 1)
	check(HL.report_due() == 0, "1장 끝은 보고 대상이 아님(거점을 세우는 장)")
	HL.on_chapter_done("ev_main_mandeok", 2)
	check(HL.report_due() == 2, "2장 끝 → 보고 대기")
	check(HL.news_line().find("2장") >= 0, "소식이 보고를 알림")
	acts = FS_.actions("homestead").map(func(a): return String(a["id"]))
	check(acts[0] == "home_report", "[★ 거점 보고]가 맨 위")
	gs.current_node = "ND_02_TOWN_JINWIHYEONCHISOPYEONGTAEK"
	check(HL.report() != "", "거점 밖에서는 보고 불가")
	gs.current_node = gs.home_node
	var rep0: int = gs.reputation
	check(HL.report() == "", "거점에서 보고")
	check(gs.reputation > rep0 and OS_.stash_capacity() == cap0 + 5, "명성 +, 보관함 칸 +5")
	check(HL.report_due() == 0, "보고 뒤 대기 해제")
	HL.on_chapter_done("ev_main_mandeok", 2)
	check(HL.report_due() == 0, "이미 한 장은 다시 안 뜸")
	quit(1 if fail else 0)
