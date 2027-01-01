extends SceneTree
## Phase S 통합 검증 테스트:
## 1) 17권역×4계열 기초/심화 136강 · 장착 패시브 12종 · 77명 전용 유물/인연 퀘스트 · 16명 각성 스킬 데이터 검증
## 2) 권역별 기초→심화→완료 차단 · 다른 권역 수강 · 2강/6강 마일스톤 패시브 해금
## 3) 친밀도 50 정체 → 인연 퀘스트 완료 → 100 해방(+25)·전용 유물 보너스·각성 스킬 개방
## 4) 스킬 슬롯(기본1+액티브3[Rank4에4]+동료당1+패시브3) · BattleView 2단 메뉴 · 세이브/로드

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_S] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var CM = load("res://scripts/systems/CompanionSystem.gd")
	var FS = load("res://scripts/systems/FacilitySystem.gd")
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. 데이터 무결성 확인
	var cur: Dictionary = db.classes_doc.get("curriculum", {})
	var l_cnt := 0
	for rk in cur.keys():
		for tk in cur[rk].keys():
			l_cnt += cur[rk][tk].size()
	var eps: Array = db.classes_doc.get("equip_passives", [])
	check(cur.size() == 17 and l_cnt == 136 and eps.size() == 12,
		"팔도 강론 136강(%d) · 장착 패시브 12종(%d) 등록" % [l_cnt, eps.size()])

	var comps: Array = db.table("13_companions.json", "companions")
	var sig_ok := true
	var bq_cnt := 0
	var awk_cnt := 0
	for c in comps:
		if String(c.get("signature_item", "")).strip_edges() == "" or c.get("signature_bonus", {}).is_empty():
			sig_ok = false
		if not c.get("bond_quest", {}).is_empty():
			bq_cnt += 1
		if String(c.get("awakened_skill", "")) != "":
			awk_cnt += 1
	check(comps.size() == 79 and sig_ok and bq_cnt == comps.size() and awk_cnt >= 27,
		"동료 %d명 전원 전용유물/인연퀘스트(%d) · 각성스킬(%d)" % [comps.size(), bq_cnt, awk_cnt])

	# 2. 권역별 기초(1) → 심화(2) → 완료 차단 + 마일스톤 패시브
	gs.new_game("cls_eosa")
	gs.add_money(2000)
	gs.current_region = "MAP_02"
	var h1: String = FS.hyanggyo_study()
	var h_same_day: String = FS.hyanggyo_study()
	gs.advance_minutes(1440)  # 다음 날
	var h2: String = FS.hyanggyo_study()
	gs.advance_minutes(1440)  # 다다음 날
	var h3_blocked: String = FS.hyanggyo_study()
	check(h1 == "" and h_same_day != "" and h2 == "" and h3_blocked != "" and FS.lesson_tier_done("MAP_02", "hyanggyo") == 2,
		"권역별 기초→심화 2회 수료 후 추가 수강 차단 (2강 패시브=%s)" % str("pas_eq_hyanggyo_2" in gs.learned_passives))
	check("pas_eq_hyanggyo_2" in gs.learned_passives, "향교 2강 수료 마일스톤 패시브(사자소학 심득) 해금")
	gs.current_region = "MAP_09"
	var h_other: String = FS.hyanggyo_study()
	var t_ok: String = FS.temple_study()
	check(h_other == "" and t_ok == "", "타 권역(MAP_09) 이동 시 새 강론 수강 · 사찰 법문(temple_study) 작동")

	# 3. 친밀도 50 정체 → 인연 퀘스트 각성 → 100 해방(+25) · 전용 유물 · 각성 스킬(동료당 1스킬 선택)
	gs.new_game("cls_merchant")
	gs.companions["cp_hwangjini"] = {"star": 1, "dupes": 0, "tier": 2, "captured": false, "bond": 35}
	gs.party = ["cp_hwangjini"]
	CM.add_bond("cp_hwangjini", 40, "선물 테스트")
	check(CM.bond_of("cp_hwangjini") == 50 and CM.bond_cap("cp_hwangjini") == 50,
		"인연 퀘스트 전 친밀도 50 정체(cap=%d)" % CM.bond_cap("cp_hwangjini"))

	var bq_list: Array = RQ.available_quests().filter(func(q): return String(q.get("id", "")) == "q_bond_cp_hwangjini")
	check(bq_list.size() == 1, "친밀도 50 도달 시 인연 퀘스트(q_bond_cp_hwangjini) 노출")
	var bq: Dictionary = bq_list[0]
	gs.current_node = String(bq["trigger_node"])
	gs.current_region = db.region_of_node(gs.current_node)
	check(RQ.start_quest(bq), "인연 전용 퀘스트 수락 성공")
	for nd in bq.get("route", []):
		RQ.on_node_visited(String(nd))
	check(CM.is_awakened("cp_hwangjini") and CM.bond_cap("cp_hwangjini") == 100 and CM.bond_of("cp_hwangjini") >= 75,
		"인연 퀘스트 완료 → 각성(cap=100, bond=%d)" % CM.bond_of("cp_hwangjini"))
	var bt_awk: Dictionary = gs.buff_totals()
	check(float(bt_awk.get("atk_pct", 0.0)) >= 0.04, "각성 동료(황진이) 전용 유물 signature_bonus 반영")

	var hj_sks: Array = CM.skills_of("cp_hwangjini")
	check(hj_sks.size() == 2 and ("sk_awk_hwangjini" in hj_sks), "각성 후 2번째 스킬 개방 (%s)" % str(hj_sks))
	CM.set_selected_skill("cp_hwangjini", "sk_awk_hwangjini")
	var p_stats: Dictionary = gs.party_combat_stats()[0]
	check(("sk_awk_hwangjini" in p_stats["skills"]) and not ("sk_hjy_song" in p_stats["skills"]),
		"전투 편성 시 동료당 선택한 1스킬만 합산 (sk_awk_hwangjini)")

	# 4. 주인공 액티브 3/4슬롯 · 패시브 3슬롯 제한 검증
	check(gs.active_skill_slots() == 3 and gs.equipped_active_skills.size() == 3,
		"Rank 1~3 액티브 3슬롯 (%d/%d)" % [gs.equipped_active_skills.size(), gs.active_skill_slots()])
	gs.learn_skill("sk_art_tightrope_step")
	check(gs.equip_active_skill("sk_art_tightrope_step") != "", "3슬롯 만석 시 빈칸 자동 추가 거부(교체 필요)")
	gs.rank = 4
	check(gs.active_skill_slots() == 4 and gs.equip_active_skill("sk_art_tightrope_step") == "",
		"Rank 4 승급 시 4번째 액티브 슬롯 해방 및 장착")
	check(gs.passive_skill_slots() == 3 and gs.equipped_passive_skills.size() == 3,
		"장착 패시브 3슬롯 제한 (%d/%d)" % [gs.equipped_passive_skills.size(), gs.passive_skill_slots()])
	gs.learn_passive("pas_eq_drill_2", false)
	check(gs.equip_passive_skill("pas_eq_drill_2") != "", "패시브 3슬롯 만석 차단")
	check(gs.equip_passive_skill("pas_eq_drill_2", 0) == "" and float(gs.buff_totals().get("atk_pct", 0.0)) >= 0.10,
		"패시브 슬롯 교체 장착 및 전투 버프 반영")

	# 5. BattleView 2단 메뉴 UI 검증
	for gear_id in ["eq_w1_mokgeom", "eq_a1_cheollik", "eq_s1_jipsin"]:  # 행장은 직접 차려입는다
		gs.equip(gear_id)
	main._begin_battle({"id": "test_phase_s", "name": "2단 메뉴 검증", "waves": [["en_bandit"]]}, "")
	await process_frame
	var btn_texts := []
	for ch in main.battle.bar.get_children():
		if ch is Button:
			btn_texts.append(String(ch.text))
	var joined := " | ".join(PackedStringArray(btn_texts))
	check(("기술\n" in joined) and ("협공" in joined) and ("특수 행동" in joined) and btn_texts.size() == 6 and not ("AP" in joined)
		and main.battle.flee_btn.text.begins_with("도주") and not main.battle.flee_btn.disabled and main.battle.end_btn.disabled  # 도주·턴 종료는 카드 옆 작은 단추
		and main.battle.auto_btn.is_visible_in_tree() and main.battle.auto_btn.text == "자동 전투",  # 자동 전투는 명령칸 밖(왼쪽 위)
		"BattleView 2단 명령 메뉴 렌더링 (%d버튼)" % btn_texts.size())
	main._on_battle_finished("fled", {})
	await process_frame

	# 6. 세이브/로드 라운드트립
	gs.completed_lessons["MAP_01:drill"] = 1
	var snap: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.completed_lessons.clear()
	gs.awakened_companions.clear()
	gs.equipped_active_skills.clear()
	gs.equipped_passive_skills.clear()
	gs.companion_active_skill.clear()
	check(gs.deserialize_state(snap)
		and FS.lesson_tier_done("MAP_01", "drill") == 1
		and CM.is_awakened("cp_hwangjini")
		and ("sk_art_tightrope_step" in gs.equipped_active_skills)
		and ("pas_eq_drill_2" in gs.equipped_passive_skills)
		and String(gs.companion_active_skill.get("cp_hwangjini", "")) == "sk_awk_hwangjini",
		"세이브/로드 후 각성·슬롯·동료 기술·패시브 보존")

	print("[PHASE_S] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
