extends SceneTree
## 유산 탐험 퀘스트: 대안 조건(any)·동료 계통(kin) 선택지, 이벤트가 푸는 유산 잠금, 기한 후 최소 보상 마무리.

var gs
var fail := false


func _initialize() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[EXPLORE] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("GameState")
	var NGS = load("res://scripts/systems/NewGameSetup.gd")
	var DLG = load("res://scripts/systems/DialogueSystem.gd")
	var HER = load("res://scripts/systems/HeritageSystem.gd")
	var EVS = load("res://scripts/systems/EventSystem.gd")
	NGS.new_game("cls_merchant", "")
	gs.party.clear()

	# 1) any: 직업·지식·동료 계통 중 하나만 맞아도 열리고, 모두 아니면 막힌다
	var req := {"any": [{"class": "cls_dosa"}, {"knowledge": {"seon": 2}}, {"kin": ["seon"]}]}
	check(DLG.check_req(req) != "", "상인·선 지식 없음·동료 없음 → 도사 전용 선택지 닫힘")
	gs.party.append("cp_chakho")  # 불(佛) 계통 동료
	check(DLG.check_req({"kin": ["bul"]}) == "", "불교 계통 동료가 동행하면 kin:bul 충족")
	check(DLG.check_req({"kin": ["seon"]}) != "", "다른 계통 동료만 있으면 kin:seon 불충족")
	gs.party.clear()
	NGS.new_game("cls_dosa", "")
	check(DLG.check_req(req) == "", "도사로 시작하면 같은 선택지가 열림")

	# 2) 유산 잠금: 탐험 이벤트가 끝나야(간소 마무리 포함) 풀린다
	check(HER.lore_lock("her_n033") != "", "미황사 유산은 이야기를 마치기 전에는 잠김")
	gs.events_state["ev_her_n033"] = {"status": "active", "stage": 0, "started": gs.day(), "money_mult": 1.0}
	check(HER.lore_lock("her_n033") != "", "이야기 진행 중에도 아직 잠김")
	gs.events_state["ev_her_n033"]["status"] = "done"
	check(HER.lore_lock("her_n033") == "", "이야기를 마치면 잠금이 풀림")

	# 3) 기한을 넘기면 가장 적은 보상으로 마무리되고 유산 길은 열린다
	gs.events_state.clear()
	gs.events_state["ev_her_jeolla_07"] = {"status": "active", "stage": 1, "started": gs.day() - 40, "money_mult": 1.0}
	var money0: int = gs.money
	EVS.daily(gs.day())
	var st: Dictionary = gs.events_state["ev_her_jeolla_07"]
	check(String(st.get("status", "")) == "done" and bool(st.get("low", false)), "기한 경과 → 간소 마무리(done+low)")
	check(not gs.has_item("rec_her_jeolla_07"), "간소 마무리는 보상 물품 없음")
	check(gs.money >= money0, "엽전은 절반만 받음(감소 없음)")
	check(HER.lore_lock("her_jeolla_07") == "", "실패해도 서석대 유산은 열림")

	print("[EXPLORE] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
