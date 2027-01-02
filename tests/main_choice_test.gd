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


## "장/단계" 의 대화, 또는 "장/단계/battle_dialogue/victory" 같은 상황 대사
func spot_text(eid: String, spot: String) -> String:
	var p := spot.split("/")
	if p.size() == 2:
		return lines_at(eid, int(p[0]), int(p[1]))
	return text_of(DS.situational(put(eid, int(p[0]), int(p[1])), p[2], p[3]))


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

	# 나중에 넣은 일곱 장: [이야기, 장, 단계, 고른 답, 드는 시간, {뒤의 자리: 그때만 나오는 말}] — 자리는 "장/단계/상황"
	var later := [
		[e, 1, 1, "tell", 0, {"3/2/battle_dialogue/victory": "다시 쓰면 된다 하셨소", "4/3": "두 글자를 손수"}],
		[e, 1, 1, "wait", 0, {"3/2/battle_dialogue/victory": "차마 못 했소", "4/3": "다 알면서 기다렸다오"}],
		[e, 2, 4, "seal", 0, {"4/2": "목사 하나를 끌어내리더니"}],
		[e, 2, 4, "trail", 0, {"4/2": "봉투째 보내 온 편지"}],
		[e, 4, 1, "copy", 8, {"4/3": "베껴 오신 것과"}],
		[e, 4, 1, "original", 0, {"4/3": "손가락 자국을 하나하나"}],
		[d, 1, 0, "stay", 8, {"1/1/minigame_dialogue/on_success": "웃다가 잠들었다"}],
		[d, 1, 0, "leave", 0, {"1/1/minigame_dialogue/on_success": "강아지가 맨 먼저"}],
		[d, 2, 4, "carry", 0, {"3/1": "품속의 실이", "3/1/battle_dialogue/victory": "훌쩍이던 실도"}],
		[d, 2, 4, "release", 0, {"3/1": "한강에서 실을 풀어 준"}],
		[d, 3, 2, "show", 0, {"4/3/battle_dialogue/victory": "노인들이 적어 준 종이"}],
		[d, 3, 2, "keep", 0, {"4/3/battle_dialogue/victory": "화엄사부터 들러야겠군"}],
		[m, 3, 1, "stay", 24, {"4/8": "아낙 둘이 장터에"}],
		[m, 3, 1, "go", 0, {"4/8": "이야기해 준다고 했잖아요"}],
	]
	for a in later:
		var others: Array = later.filter(func(b): return b != a).map(func(b): return b[5])
		for spot in a[5]:  # 아무것도 고르지 않은 이야기에는 나오지 않는다
			gs.flags.clear()
			check(not (String(a[5][spot]) in spot_text(a[0], spot)), "%s %s: 고르기 전에는 안 나온다" % [a[0], spot])
		gs.fatigue = 0.0
		var t0: int = gs.minutes
		pick(a[0], a[1], a[2], a[3], 2000)
		var tired: float = gs.fatigue
		var kept: Dictionary = gs.flags.duplicate()
		await process_frame  # 시간은 단계가 매듭지어진 다음에 흐른다
		gs.flags = kept
		check((gs.minutes - t0) / 60 == a[4] and is_equal_approx(tired, 15.0 if a[4] == 8 else 0.0), "%s: 드는 시간 %d시간, 피로 %.0f" % [a[3], (gs.minutes - t0) / 60, tired])
		for spot in a[5]:
			check(String(a[5][spot]) in spot_text(a[0], spot), "%s → %s 에서 돌아온다" % [a[3], spot])
			for o in others:
				if o.has(spot):
					check(not (String(o[spot]) in spot_text(a[0], spot)), "%s: %s 에 다른 답의 말은 없다" % [a[3], spot])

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
