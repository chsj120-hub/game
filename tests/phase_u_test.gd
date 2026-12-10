extends SceneTree
## Phase U 통합 검증 테스트 (P0/P1/P2):
## 1) 원시 ID 미노출 · 상투구 제거 · hero_variants 3인(김만덕/박문수/전우치) 분기 동작
## 2) V12 탐험 의뢰 완료 시 권역 미발견 은닉지 '?' 해금(reveal_region_hidden) & 세시/탐험 현장 겨루기(step_minigame)
## 3) 동료 77명 전원 야영/명소 한마디(27_road_events.banter) · 23_tutorial.help 10편 최신화
## 4) P2 전용 효과음 se_illust_* 8종 28_audio.json 등록 및 .ogg 파일/AudioManager 로드

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_U] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	var am = root.get_node("/root/AudioManager")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. 대사 정제 및 hero_variants 분기 확인
	var narrs: Dictionary = db.docs.get("24_story.json", {}).get("narratives", {})
	var raw_leak := 0
	var old_phrase := 0
	var hv_cnt := 0
	var sample_ln := {}
	for k in narrs.keys():
		var nv: Dictionary = narrs[k]
		for part in ["intro", "outro"]:
			var pdict = nv.get(part, {})
			if typeof(pdict) != TYPE_DICTIONARY:
				continue
			for ln in pdict.get("lines", []):
				if typeof(ln) == TYPE_DICTIONARY:
					var txt := str(ln.get("text", ""))
					if txt.find("ND_") >= 0 or txt.find("함께 걸어온 시간 속에서") >= 0:
						old_phrase += 1
					if typeof(ln.get("hero_variants", null)) == TYPE_DICTIONARY:
						hv_cnt += 1
						if sample_ln.is_empty():
							sample_ln = ln
		for st in nv.get("steps", []):
			if typeof(st) != TYPE_DICTIONARY:
				continue
			for ln in st.get("lines", []):
				if typeof(ln) == TYPE_DICTIONARY:
					var txt2 := str(ln.get("text", ""))
					if txt2.find("ND_") >= 0 or txt2.find("이제 서로를 온전히 믿고") >= 0:
						raw_leak += 1
					if typeof(ln.get("hero_variants", null)) == TYPE_DICTIONARY:
						hv_cnt += 1
	check(raw_leak == 0 and old_phrase == 0 and hv_cnt >= 150,
		"대사 정제 완료 (원시ID/옛상투구 잔존=%d/%d, hero_variants=%d줄)" % [raw_leak, old_phrase, hv_cnt])

	gs.scenario_id = "sc_jeju_mandeok"
	gs.class_id = "cls_merchant"
	var t_m := String(DS.line_text(sample_ln))
	gs.scenario_id = "sc_nation_tongsinsa"
	gs.class_id = "cls_eosa"
	var t_e := String(DS.line_text(sample_ln))
	gs.scenario_id = "sc_nation_baekdu_halla"
	gs.class_id = "cls_dosa"
	var t_d := String(DS.line_text(sample_ln))
	check(t_m != t_e and t_e != t_d and t_m != t_d,
		"주인공 3인(김만덕/박문수/전우치) 성격별 hero_variants 분기 동작")

	# 2. V12 탐험 은닉지 단서 해금 + 세시 현장 겨루기 연동
	gs.new_game("cls_merchant")
	gs.current_region = "MAP_03"
	var hidden_before: int = gs.sighted.size()
	RQ.grant({"money": 100, "reveal_hidden_region": "MAP_03"}, 2, "exploration", "MAP_03")
	check(gs.sighted.size() > hidden_before, "탐험 의뢰 보상 시 권역 미발견 은닉지 '?' 단서 해금")

	gs.new_game("cls_merchant")
	gs.current_region = "MAP_02"
	gs.unlocked_quests["q_daily_01_yagwang_shoes"] = true
	var q_daily := {}
	for q in db.story_quests():
		if String(q.get("id", "")) == "q_daily_01_yagwang_shoes":
			q_daily = q
			break
	check(not q_daily.is_empty() and not (q_daily.get("step_minigame", {})).is_empty(),
		"q_daily_01_yagwang_shoes step_minigame 메타 존재")
	gs.current_node = String(q_daily["route"][0])
	var ok_start: bool = RQ.start_quest(q_daily)
	if not RQ.pending_minigames().is_empty():
		var m_before: int = gs.money
		RQ.claim_step_minigame("q_daily_01_yagwang_shoes", true)
		check(ok_start and gs.money > m_before and RQ.pending_minigames().is_empty(),
			"세시/탐험 현장 겨루기 보상 지급 및 완료 처리")
	else:
		# step_index가 두 번째 정류장인 경우 해당 노드로 이동 후 확인
		var sidx := int(q_daily["step_minigame"]["step_index"])
		gs.current_node = String(q_daily["route"][sidx])
		RQ.on_node_visited(gs.current_node)
		var pms: Array = RQ.pending_minigames()
		var m_before2: int = gs.money
		var had_pm := not pms.is_empty()
		if had_pm:
			RQ.claim_step_minigame("q_daily_01_yagwang_shoes", true)
		check(ok_start and had_pm and gs.money > m_before2 and RQ.pending_minigames().is_empty(),
			"세시/탐험 현장 겨루기 발동·보상 지급 및 완료 처리")

	# 3. 동료 77명 한마디 · 도움말 10편 · P2 전용 SFX 8종
	var road_doc: Dictionary = db.docs.get("27_road_events.json", {})
	var banter_comps := {}
	for b in road_doc.get("banter", []):
		banter_comps[String(b.get("companion", ""))] = true
	check(banter_comps.size() == 77, "27_road_events.banter 동료 77명 전원 커버 (%d/77)" % banter_comps.size())

	var help_rows: Array = db.table("23_tutorial.json", "help")
	var help_save_txt := ""
	for hr in help_rows:
		if String(hr.get("id", "")) == "help_save":
			help_save_txt = String(hr.get("text", ""))
	check(help_rows.size() == 10 and ("모든 거점" in help_save_txt),
		"23_tutorial.help 10편 최신화 확인")

	var sfx_cat: Dictionary = am.catalog().get("sfx", {})
	var v12_sfx := [
		"se_illust_chime_soft", "se_illust_heritage_resonance", "se_illust_folktale_chime",
		"se_illust_comic_pop", "se_illust_compass_chime", "se_illust_sesi_chime",
		"se_illust_craft_reuse", "se_illust_page_turn_chime",
	]
	var sfx_ok := 0
	for sk in v12_sfx:
		var srow = sfx_cat.get(sk, {})
		var path := String(srow.get("path", "")) if typeof(srow) == TYPE_DICTIONARY else ""
		if path != "" and FileAccess.file_exists(path):
			sfx_ok += 1
	check(sfx_ok == 8, "P2 전용 일러스트 효과음 8종 28_audio 등록·파일 존재 (%d/8)" % sfx_ok)

	print("[PHASE_U] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
