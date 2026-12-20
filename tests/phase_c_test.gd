extends SceneTree
## Phase C 통합 검증 테스트:
## 1) 511건 국가유산 설명(desc)·지정(designation) 100% 완비
## 2) 24_story mg_variants 다양화(편중 완화 · 전/후 18종+ 활성화 · 시그니처 보존)
## 3) CodexSystem 누적 마일스톤(7단계) · 6대 분류 · 《답사록》(rec_*) 패시브 & GameState 반영
## 4) lore_gate_alt 비파괴 OR 해금(전설 전용 보존 · knowledge · landmark · heritage)
## 5) CodexQuestModal 개편 UI([패시브] 탭 · 상세 카드 · 전체 보기/힌트 토글 · 용어 사전 호환)

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_C] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var HER = load("res://scripts/systems/HeritageSystem.gd")
	var CSX = load("res://scripts/systems/CodexSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("cls_eosa")

	# 1. 511건 설명 100% 완비 검증
	var her_list: Array = db.heritage_list()
	var empty_desc := 0
	var short_desc := 0
	var empty_des := 0
	for h in her_list:
		var d := String(h.get("desc", "")).strip_edges()
		if d == "":
			empty_desc += 1
		elif d.length() < 25:
			short_desc += 1
		if String(h.get("designation", "")).strip_edges() == "":
			empty_des += 1
	check(her_list.size() >= 511 and empty_desc == 0 and short_desc == 0, "유산 %d건 desc 100%% 완비(모두 25자 이상, 누락 %d, 단문 %d)" % [her_list.size(), empty_desc, short_desc])
	check(empty_des == 0, "유산 511건 지정 구분(designation) 100%% 완비(누락 %d)" % empty_des)
	check("김대성" in String(db.get_row("her_001").get("desc", "")) and "인년" in String(db.get_row("her_011").get("desc", "")), "공식 사료(불국사·사인참사검) 설명 반영")
	check("마이산" in String(db.get_row("her_jeolla_02").get("desc", "")) and "압록강" in String(db.get_row("her_138").get("desc", "")), "퀘스트·창작 유산(마이산·압록강 침몰선) 설명 반영")

	# 2. 미니게임 다양화 검증
	var mv: Dictionary = db.docs.get("24_story.json", {}).get("mg_variants", {})
	var mg_counts := {}
	for hid in mv.keys():
		var mgid := String(mv[hid].get("minigame", ""))
		mg_counts[mgid] = int(mg_counts.get(mgid, 0)) + 1
	var quiz_n := int(mg_counts.get("mg_heritage_quiz", 0))
	var quiz_ratio := float(quiz_n) / maxf(1.0, float(mv.size()))
	check(mv.size() >= 345, "mg_variants 총 건수 증가 (%d건)" % mv.size())
	check(mg_counts.size() >= 18, "활성 미니게임 18종 이상 다양화 (%d종)" % mg_counts.size())
	check(quiz_ratio < 0.25, "mg_heritage_quiz 편중 25%% 미만으로 분산 (%d/%d = %.1f%%)" % [quiz_n, mv.size(), quiz_ratio * 100.0])
	check(HER.required_minigame(db.get_row("her_005")) == "mg_janggyeong_vent" and HER.required_minigame(db.get_row("her_013")) == "mg_hangul_jamo", "시그니처 유산 미니게임(장경판전·훈민정음) 유지")
	var missing_t3 := 0
	for h in her_list:
		if int(h.get("tier", 1)) >= 3 and HER.required_minigame(h) == "":
			missing_t3 += 1
	check(missing_t3 == 0, "3등급 이상 유산 전원 미니게임 배정(미배정 %d)" % missing_t3)

	# 3. CodexSystem 누적 마일스톤 · 분류 · rec_* 패시브 & GameState 반영
	check(CSX.discovered_count() == 0 and CSX.bonus_totals().is_empty(), "초기 도감 발견 0건 · 보너스 없음")
	gs.heritage_state["_collect_MAP_01"] = "done"
	check(CSX.discovered_count() == 0, "내부 _collect_* 키는 도감 발견 수에서 제외")

	var base_hp: float = gs.hp_max()
	# rec_* 유산 15개 + 추가 유산 25개 = 40개 등록 테스트
	var rec_ids := []
	var other_ids := []
	for h in her_list:
		if String(h.get("reward", "")).begins_with("rec_"):
			rec_ids.append(String(h["id"]))
		else:
			other_ids.append(String(h["id"]))
	for i in 15:
		gs.heritage_state[rec_ids[i]] = "use"
		gs.codex_add(rec_ids[i], String(db.get_row(rec_ids[i]).get("lore", "역사")))
	check(CSX.discovered_count() == 15 and String(CSX.current_milestone()["title"]) == "초보 답사가", "15건 누적 마일스톤 '초보 답사가' 달성")
	var rp: Dictionary = CSX.rec_progress()
	check(int(rp["have"]) == 15 and int(rp["steps"]) == 1, "《답사록》 15권 수집 → 1단계(10권) 패시브 활성")
	var bt15: Dictionary = gs.buff_totals()
	check(float(bt15.get("codex_flat_hp", 0.0)) >= 1.0 and float(bt15.get("reputation_gain", 0.0)) >= 0.0349, "GameState.buff_totals() 캐시 무효화 후 마일스톤+답사록 보너스 즉시 합산 (rep=%.4f, hp=+%.0f)" % [float(bt15.get("reputation_gain", 0.0)), float(bt15.get("codex_flat_hp", 0.0))])
	check(gs.hp_max() > base_hp, "《답사록》 최대체력 +1이 GameState.hp_max()에 반영 (%.1f -> %.1f)" % [base_hp, gs.hp_max()])

	for i in 15:
		gs.heritage_state[other_ids[i]] = "donate"
	for i in range(15, 25):
		gs.heritage_state[rec_ids[i]] = "use"
	check(CSX.discovered_count() == 40 and String(CSX.current_milestone()["title"]) == "팔도 기록자", "40건 누적 마일스톤 '팔도 기록자' 승격")
	var bt40: Dictionary = gs.buff_totals()
	check(float(bt40.get("knowledge_xp", 0.0)) >= 0.05, "지식 XP 패시브 +5%% 이상 활성화 (%.2f)" % float(bt40.get("knowledge_xp", 0.0)))

	# 4. lore_gate_alt 3단 OR 해금 검증
	main._new_game("cls_eosa")
	gs.knowledge = {"yu": 10, "bul": 10, "seon": 10, "sa": 10, "nong": 10, "gong": 10, "sang": 10}
	check(HER.lore_lock("her_001") != "", "핵심 국보(불국사)는 지식 10이어도 전설 퀘스트 잠금 유지")
	gs.completed_quests.append(db.lore_gate("her_001"))
	check(HER.lore_lock("her_001") == "", "불국사 전설 퀘스트 완료 시 잠금 해제")

	gs.heritage_state["her_001"] = "donate"
	check(HER.lore_lock("her_n082") == "", "연쇄 해금(heritage): 불국사 답사 후 다보탑 자동 해금")
	check(HER.lore_lock("her_n206") != "", "명소 해금 전: 원각사지 십층석탑 잠금 유지")
	gs.visit_landmark("lm_hanyang_gyujanggak")
	check(HER.lore_lock("her_n206") == "", "명소 해금(landmark): 규장각 방문 시 원각사지 십층석탑 해금")

	# knowledge 대체 해금 동적 검증
	var alt_doc: Dictionary = db.docs.get("24_story.json", {}).get("lore_gate_alt", {})
	var know_hid := ""
	var know_rule := {}
	for k in alt_doc.keys():
		if String(alt_doc[k].get("type", "")) == "knowledge":
			know_hid = String(k)
			know_rule = alt_doc[k]
			break
	check(know_hid != "", "지식 대체 해금 대상 유산 존재 (%s)" % know_hid)
	if know_hid != "":
		var kk := String(know_rule["key"])
		var lv := int(know_rule["level"])
		gs.knowledge[kk] = lv - 1
		check(HER.lore_lock(know_hid) != "", "지식 부족(%s %d < %d) 시 잠금 유지" % [kk, lv - 1, lv])
		gs.knowledge[kk] = lv
		check(HER.lore_lock(know_hid) == "", "지식 충족(%s %d) 시 퀘스트 없이 대체 해금" % [kk, lv])

	# 5. CodexQuestModal UI 개편 검증
	gs.codex_add("her_001", "역사")
	main.codex_quest_modal.show_all_codex = false
	main.codex_quest_modal.open_codex("역사")
	await process_frame
	var cards := func() -> Array:
		var out := []
		for g in main.codex_quest_modal.gallery._groups:
			out.append_array(g["cards"])
		return out
	var found_cards: Array = cards.call()
	check(found_cards.size() >= 1, "도감 [역사] 탭 발견 유산 카드 렌더링")
	found_cards[0][0].pressed.emit()
	var card_text: String = main.codex_quest_modal.detail_text.text
	check("김대성" in card_text and "보상:" in card_text, "도감 유산 카드를 누르면 상세 설명 및 보상·출처 표시")

	main.codex_quest_modal._toggle_show_all()
	await process_frame
	check(cards.call().size() > 20, "전체 보기(힌트) 토글 시 미발견 유산 힌트 목록 표시 (%d건)" % cards.call().size())

	main.codex_quest_modal.open_codex("패시브")
	await process_frame
	check(main.codex_quest_modal.body_box.get_child_count() >= 15, "도감 [패시브] 탭 누적 마일스톤·답사록·6카테고리 카드 렌더링 (%d건)" % main.codex_quest_modal.body_box.get_child_count())

	main.codex_quest_modal.open_codex("용어 사전")
	await process_frame
	var gfl2 = main.codex_quest_modal.body_box.get_node_or_null("GlossFlow")
	check(gfl2 != null and gfl2.get_child_count() >= 26, "도감 [용어 사전] 기존 탭 정상 유지")
	main.codex_quest_modal.close()

	print("[PHASE_C] FAIL=", fail)
	quit(1 if fail else 0)
