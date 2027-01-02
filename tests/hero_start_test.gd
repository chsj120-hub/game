extends SceneTree
## 주인공 3인 본편 시작: 시나리오·튜토리얼 13단계·시작 도시·메인 이야기 5장·김만덕 5장 확장(황진이)·흔적 플래그

var main: Control
var gs
var db
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[HERO] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _stage_nodes(eid: String, ch: int) -> Array:
	var d: Dictionary = db.get_row(eid)
	return Array(d["chapters"][ch]["stages"]).map(func(s): return String(s["node"]))


## 안내가 시키는 일을 그 자리에서 정말 할 수 있는가(답사할 곳이 보이고 잠겨 있지 않은가), 재미있는 일이 앞에 오는가
func _check_guide(cls: String, tid: String, TS) -> void:
	var HS = load("res://scripts/systems/HeritageSystem.gd")
	var steps: Array = TS.steps(tid)
	check(steps.size() <= 10, "%s: 길잡이 안내 %d단계(10단계 이하)" % [cls, steps.size()])
	var start: String = gs.current_node
	var at := {"heritage": -1, "battle": -1}
	for i in steps.size():
		var c: Dictionary = steps[i]["cond"]
		if c["type"] == "at_node":
			gs.current_node = String(c["node"])
		elif c["type"] == "counter" and c["key"] == "battle_win":
			at["battle"] = i
		elif c["type"] == "heritage":
			at["heritage"] = i
			gs.tutorial_step = i
			var her: Dictionary = db.get_row(String(c["id"]))
			check(HS.revealed(her) and HS.can_visit(String(c["id"])) == "", "%s: 안내한 유산 %s 을(를) 그 자리에서 답사할 수 있다 %s" % [cls, her["name"], HS.can_visit(String(c["id"]))])
			if HS.required_minigame(her) != "":
				HS.visit(String(c["id"]), false)
				check(HS.can_visit(String(c["id"])) == "", "%s: 첫 답사는 틀려도 바로 다시 한다" % cls)
	check(at["heritage"] >= 0 and at["heritage"] <= 4 and at["battle"] >= 0 and at["battle"] <= 5, "%s: 답사 %d번째 · 첫 싸움 %d번째" % [cls, at["heritage"] + 1, at["battle"] + 1])
	check(TS.quiet_roads(), "%s: 안내 중에는 돌발 사건이 없다" % cls)
	TS.skip_all()
	check(not TS.quiet_roads(), "%s: 안내를 끄면 돌발 사건이 나온다" % cls)
	gs.tutorial_step = 0
	gs.current_node = start


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	root.get_node("/root/Settings").data["tutorial"] = false
	var NG = load("res://scripts/systems/NewGameSetup.gd")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var TS = load("res://scripts/systems/TutorialSystem.gd")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var PS = load("res://scripts/systems/PeopleSystem.gd")

	var want := {
		"cls_merchant": ["sc_jeju_mandeok", "tut_jeju", "ev_main_mandeok", "ND_17_TOWN_JOCHEON"],
		"cls_eosa": ["sc_main_eosa", "tut_eosa", "ev_main_eosa", "ND_02_TOWN_JINWIHYEONCHISOPYEONGTAEK"],
		"cls_dosa": ["sc_main_dosa", "tut_dosa", "ev_main_dosa", "ND_09_TOWN_YEONGCHEON"],
	}
	for cls in want.keys():
		var w: Array = want[cls]
		NG.new_game(cls, NG.hero_scenario(cls))
		ES.check_triggers()
		check(gs.scenario_id == w[0] and gs.tutorial_id == w[1], "%s: 시나리오 %s · 튜토리얼 %s" % [cls, gs.scenario_id, gs.tutorial_id])
		_check_guide(cls, w[1], TS)
		check(gs.current_node == w[3], "%s: 시작 도시 %s" % [cls, gs.current_node])
		check(gs.events_state.has(w[2]), "%s: 메인 이야기 %s 시작됨" % [cls, w[2]])
		var op: Dictionary = db.get_row(w[2]).get("opening_dialogue", {})
		var op_lines: Array = op.get("lines", [])
		check(op_lines.size() >= 4 and bool(op_lines[0].get("illust", {}).get("needed", false)), "%s: 오프닝 일러스트 대화(%d줄)" % [cls, op_lines.size()])
		check(gs.home_node == "", "%s: 거점은 1장 뒤에 세운다(시작엔 없음)" % cls)
		var ch1: Array = db.get_row(w[2])["chapters"][0]["stages"]
		check(bool(ch1[-1].get("effects", {}).get("homestead", false)) and String(ch1[-1]["node"]) == String(load("res://scripts/systems/OutpostSystem.gd").start_home(cls)), "%s: 1장 마지막 단계에서 거점 개설(%s)" % [cls, String(ch1[-1]["node"])])
		# 직업만 주고 시작해도(옛 경로) 그 주인공의 메인이 열린다
		NG.new_game(cls)
		ES.check_triggers()
		check(gs.events_state.has(w[2]), "%s: 직업만 주고 시작해도 %s 시작" % [cls, w[2]])
		check(not db.get_row("ev_main_merchant").size() > 0, "일반 상인 줄기 ev_main_merchant 폐기")
		var mid := String(w[2])
		check(Array(db.get_row(mid)["chapters"]).size() == 5, "%s: 5장 구성" % mid)

	# 박문수: 3장에 남원·제주, 5장 끝은 한양 마무리
	var e3 := _stage_nodes("ev_main_eosa", 2)
	check("ND_07_CITY_NAMWONDOHOBU" in e3 and "ND_17_CITY_JEJUMOKJEJUEUPSEONG" in e3, "박문수 3장: 남원·제주목 포함")
	var e5 := _stage_nodes("ev_main_eosa", 4)
	check(e5[e5.size() - 1] == "ND_02_CITY_HANYANGGYEONGJO", "박문수 5장 마지막 = 한양 어사 출두")
	# 전우치: 3장 한양 5단계, 5장 끝은 한라
	var d3 := _stage_nodes("ev_main_dosa", 2)
	check(d3.size() == 5 and d3[0] == "ND_02_CITY_HANYANGGYEONGJO", "전우치 3장: 한양 5단계")
	var d5 := _stage_nodes("ev_main_dosa", 4)
	check(d5[d5.size() - 1] == "ND_17_STUPA_HANRASANBAEKROKDAMMAAEMYEONGMUN", "전우치 5장 마지막 = 한라산 백록담")
	for eid in ["en_imjin_waebyeong_ghost", "en_byeongja_cheonggun_ghost", "en_japan_oni"]:
		var r: Dictionary = db.get_row(eid)
		check(not r.is_empty() and Array(r["spawn_conditions"]["regions"]).is_empty(), "신규 적 %s: 이야기 전용(무작위 조우 제외)" % eid)

	# 김만덕 5장 확장: 황진이 영입 · 북방 전투 · 금강산 뒤 전라 복귀
	var m5 := _stage_nodes("ev_main_mandeok", 4)
	check(m5.has("ND_11_CITY_HWANGJUMOK") and m5.has("ND_13_CITY_PYEONGYANGBU"), "만덕 5장: 북방(황주·평양) 포함")
	check(m5.find("ND_03_SCENIC_GEUMGANGSANGURYONGPOK") > m5.find("ND_13_CITY_PYEONGYANGBU"), "만덕 5장: 금강산은 북방 뒤")
	check(m5[m5.size() - 1] == "ND_07_CITY_JEONJUJEONRAGAMYEONG", "만덕 5장 마지막 = 전라 복귀")
	NG.new_game("cls_merchant", "sc_jeju_mandeok")
	var recruit_ok := false
	for s in db.get_row("ev_main_mandeok")["chapters"][4]["stages"]:
		if Array(s.get("effects", {}).get("recruit", [])).has("cp_hwangjini"):
			DS.apply_effects(s["effects"])
			recruit_ok = true
	check(recruit_ok and gs.companions.has("cp_hwangjini"), "만덕 5장 개성에서 황진이 영입")

	# 흔적 플래그: 박문수 3장 제주(만덕 객주 터), 전우치 3장 한양(낙인 장부·봉서 사본)
	var found := 0
	for eid in ["ev_main_eosa", "ev_main_dosa", "ev_main_mandeok"]:
		for ch in db.get_row(eid)["chapters"]:
			for s in ch["stages"]:
				for f in Array(s.get("effects", {}).get("flag", [])):
					if String(f).begins_with("trace_"):
						found += 1
						DS.apply_effects({"flag": [f]})
	check(found >= 7, "이야기 단계의 흔적 플래그 %d건" % found)
	check(PS.trace_progress().x == PS.trace_progress().y, "흔적 %d/%d 전부 발견 가능" % [PS.trace_progress().x, PS.trace_progress().y])

	# 신규 튜토리얼 조건 3종 검증(has_companion, donate, commission)
	NG.new_game("cls_eosa", NG.hero_scenario("cls_eosa"))
	check(not TS.met({"type": "has_companion", "n": 1}), "has_companion: 동료 0명 미충족")
	gs.party.append("cp_c43")
	check(TS.met({"type": "has_companion", "n": 1}), "has_companion: 동료 1명 충족")
	check(not TS.met({"type": "counter", "key": "donate", "n": 1}), "donate 카운터 초기 미충족")
	gs.bump("donate")
	check(TS.met({"type": "counter", "key": "donate", "n": 1}), "donate 카운터 충족")
	gs.bump("commission")
	check(TS.met({"type": "counter", "key": "commission", "n": 1}), "commission 카운터 충족")
	check(not Array(db.get_row("ev_main_eosa")["chapters"][0]["stages"][0].get("dialogue", {}).get("choices", [])).is_empty(), "박문수 1장 선택지 존재")
	check(not Array(db.get_row("ev_main_dosa")["chapters"][0]["stages"][0].get("dialogue", {}).get("choices", [])).is_empty(), "전우치 1장 선택지 존재")

	print("[HERO] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
