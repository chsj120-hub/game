extends SceneTree
## 본편 고비의 선택: 돈이 실제로 나가고 여비는 남는가, 고른 길이 뒤의 대사·보답·싸움에 돌아오는가
## 실행: godot --headless --path . -s tests/main_choice_test.gd

var gs
var db
var ES
var DS
var fail := false  ## 하나라도 어긋나면 종료 코드 1


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[MAIN] ", ("✓ " if ok else "FAIL ") + what)
	if not ok:
		fail = true


## 장·단계 번호는 0부터
func put(eid: String, chapter: int, i: int) -> Dictionary:
	gs.events_state[eid] = {"status": "active", "chapter": chapter, "stage": i, "started": gs.day(), "money_mult": 1.0}
	var s: Dictionary = ES.current_stage(eid)
	gs.current_node = String(s["node"])
	return s


func text_of(lines: Array) -> String:
	return "\n".join(PackedStringArray(lines.map(func(l): return String(l["text"]))))


func pick(eid: String, chapter: int, i: int, cid: String, money: int) -> void:
	gs.flags.clear()
	gs.inventory.clear()
	gs.money = money
	put(eid, chapter, i)
	ES.resolve_stage(eid, {"ok": true, "choice": cid})
	var st: Dictionary = gs.events_state[eid]  # 장의 마지막 단계면 다음 장 첫 단계로 넘어간다
	check(int(st["stage"]) == i + 1 or (int(st["chapter"]) == chapter + 1 and int(st["stage"]) == 0),"%s %s: 다음 단계로 간다" % [eid, cid])


func lines_at(eid: String, chapter: int, i: int) -> String:
	return text_of(DS.from_stage(eid, put(eid, chapter, i))["lines"])


func _run() -> void:
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	ES = load("res://scripts/systems/EventSystem.gd")
	DS = load("res://scripts/systems/DialogueSystem.gd")
	gs.rank = 5

	# 김만덕 3장
	var m := "ev_main_mandeok"
	pick(m, 2, 0, "all", 3000)
	check(gs.money == 600, "모두 쌀로: 3000냥 가운데 600냥만 남는다 (%d)" % gs.money)
	check(gs.count("food_rice") == 3, "구휼에 낼 쌀 세 섬이 배에 실린다")
	check("열두 개" in lines_at(m, 2, 2) and not ("여섯 개" in lines_at(m, 2, 2)), "모두 쌀로: 솥 열두 개")
	check("곳간을 지켜" in text_of(DS.situational(ES.current_stage(m), "deliver_dialogue", "on_complete")), "모두 쌀로: 섬사람들의 약속")
	check("길양식" in lines_at(m, 3, 0), "4장: 섬사람들이 길양식을 보낸다")
	ES.resolve_stage(m, {"ok": true})
	check(gs.count("sp_jeju_miyeok") == 12 and gs.count("sp_jeju_jeonbok") == 6, "4장: 길양식을 받는다")
	check("벌써 가득" in lines_at(m, 4, 8), "5장: 곳간이 채워졌다는 소식")
	pick(m, 2, 0, "all", 450)
	check(gs.money == 400, "가난해도 여비 400냥은 남는다 (%d)" % gs.money)
	pick(m, 2, 0, "all", 90)
	check(gs.money == 90 and gs.count("food_rice") == 3, "여비도 모자라면 더 걷지 않고, 쌀은 그대로 얻어 막히지 않는다")
	pick(m, 2, 0, "part", 3000)
	check(gs.money == 3000 and gs.count("food_rice") == 0, "밑천을 남기면 돈은 그대로, 쌀은 따로 산다")
	check("여섯 개" in lines_at(m, 2, 2) and "두 번째 쌀배" in text_of(DS.situational(ES.current_stage(m), "deliver_dialogue", "on_complete")), "밑천 남김: 솥 여섯 개와 두 번째 쌀배")
	check(not ("길양식" in lines_at(m, 3, 0)), "밑천 남김: 길양식은 오지 않는다")
	check("네 번이나" in lines_at(m, 4, 8), "5장: 밑천으로 띄운 배 소식")

	# 박문수 4장
	var e := "ev_main_eosa"
	pick(e, 3, 3, "named", 2000)
	var pay: int = root.get_node("/root/Balance").quest_reward(4, "main", "money")  # 4장의 마지막 단계라 장 보상이 함께 들어온다
	check(gs.money == 1400 + pay, "이름을 적으면 노잣돈 3할이 나간다 (%d)" % (gs.money - pay))
	check("모두 비어" in lines_at(e, 4, 2) and not ("누가 기억하느냐" in lines_at(e, 4, 2)), "의주: 빈집만 뒤진 부윤")
	check("산속 절" in lines_at(e, 4, 3) and not ("담장 밖" in lines_at(e, 4, 3)), "출두: 몸을 숨겼던 식구들")
	pick(e, 3, 3, "hidden", 2000)
	check(gs.money == 2000 + pay, "이름을 가리면 돈은 그대로다")
	check("누가 기억하느냐" in lines_at(e, 4, 2) and "담장 밖" in lines_at(e, 4, 3), "의주·출두: 아무도 몰랐던 이름")

	# 전우치 5장
	var d := "ev_main_dosa"
	pick(d, 4, 2, "open", 2000)
	check(gs.money == 1600, "바위를 풀면 죽값 2할이 나간다 (%d)" % gs.money)
	var s: Dictionary = ES.current_stage(d)
	check(ES.stage_waves(s)[0].size() == 1 and ES.stage_waves(s)[1] == ["en_yeokcheon"], "백록담: 앞선 적이 준다")
	check("등불이 줄지어" in text_of(DS.situational(s, "battle_dialogue", "victory")), "백록담: 섬사람들이 올라온다")
	pick(d, 4, 2, "alone", 2000)
	s = ES.current_stage(d)
	check(gs.money == 2000 and ES.stage_waves(s)[0].size() == 2, "섬을 재우면 적은 그대로다")
	check(is_equal_approx(float(gs.events_state[d]["money_mult"]), 1.3), "섬을 재우면 장을 마칠 때 엽전을 더 받는다")
	check("하나뿐이었다" in text_of(DS.situational(s, "battle_dialogue", "victory")), "백록담: 혼자 듣는 밤")

	# 어느 길이든 본편은 끝까지 간다
	for eid in [m, e, d]:
		for k in 2:
			gs.flags.clear()
			put(eid, 0, 0)
			var n := 0
			while ES.is_active(eid) and not ES.current_stage(eid).is_empty() and n < 60:
				var st: Dictionary = ES.current_stage(eid)
				gs.current_node = String(st["node"])
				var cs: Array = st.get("choices", [])
				ES.resolve_stage(eid, {"ok": true, "choice": String(cs[k]["id"])} if not cs.is_empty() else {"ok": true})
				n += 1
			check(n >= 20 and n < 60, "%s: %d번째 선택만 골라도 끝까지 간다 (%d단계)" % [eid, k + 1, n])
	print("[MAIN] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
