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
	check(banter_comps.size() == 79, "27_road_events.banter 동료 79명 전원 커버 (%d/79)" % banter_comps.size())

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

	# 4. 영령 규칙(정인지/박연/견훤) · 게시판 8종 반복 청부 · 연계 무역 · 3주인공 특화 패시브
	var Comp = load("res://scripts/systems/CompanionSystem.gd")
	var Out = load("res://scripts/systems/OutpostSystem.gd")
	var Side = load("res://scripts/systems/SideSystems.gd")
	var TS = load("res://scripts/systems/TradeSystem.gd")
	check(Comp.is_spirit("cp_gyeonhwon") and not Comp.is_spirit("cp_sejong") and not Comp.is_spirit("cp_pakyeon"),
		"영령 분류(견훤=영령, 정인지·박연=필멸자) 확인")
	gs.home_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.outpost_lv = 1
	if not ("cp_gyeonhwon" in gs.barracks):
		gs.barracks.append("cp_gyeonhwon")
	var sp_block: String = Out.send("cp_gyeonhwon", "study", 7)
	check("영령" in sp_block, "영령 파견소 파견 차단 확인 (%s)" % sp_block)

	gs.new_game("cls_merchant")
	gs.rank = 3
	Side.refresh_board_commissions(true)
	var kinds_seen := {}
	for bc in gs.board_commissions:
		kinds_seen[String(bc.get("kind", ""))] = true
	check(kinds_seen.size() == 9, "게시판 반복 청부 9종 생성 확인 (%d/9)" % kinds_seen.size())
	var target_bc: Dictionary = {}
	for bc2 in gs.board_commissions:
		if not (String(bc2.get("kind", "")) in ["hunt_bounty", "escort_patrol"]):
			target_bc = bc2
			break
	if not target_bc.is_empty():
		var bcid := String(target_bc["id"])
		var acc_err: String = Side.accept_commission(bcid)
		gs.add_item(String(target_bc["target_id"]), int(target_bc["need"]))
		var can_c: bool = Side.can_complete_commission(target_bc)
		var comp_err: String = Side.complete_commission(bcid)
		check(acc_err == "" and can_c and comp_err == "" and bool(target_bc.get("done", false)),
			"게시판 반복 청부 수락→납품 완료 정상 동작 (%s)" % String(target_bc.get("kind", "")))
	else:
		check(false, "납품형 게시판 반복 청부 샘플 생성 실패")
	check("board_commissions" in gs.SAVE_FIELDS, "GameState.SAVE_FIELDS 에 board_commissions 포함")

	var tq12 := {}
	for tq_row in db.table("03_specialties.json", "trade_quests"):
		if String(tq_row.get("id", "")) == "tq_012":
			tq12 = tq_row
			break
	var locked_before: bool = (not tq12.is_empty()) and (not TS.prereq_ok(tq12))
	gs.flags["tq_done:tq_003"] = true
	var open_after: bool = (not tq12.is_empty()) and TS.prereq_ok(tq12)
	check(locked_before and open_after, "연계 무역 tq_003 → tq_012 해금 정상 동작")

	var p_eosa: Dictionary = db.class_row("cls_eosa").get("passive", {}).get("effects", {})
	var p_mer: Dictionary = db.class_row("cls_merchant").get("passive", {}).get("effects", {})
	var p_dosa: Dictionary = db.class_row("cls_dosa").get("passive", {}).get("effects", {})
	check(float(p_eosa.get("heritage_search_bonus", 0.0)) > 0.0
		and float(p_mer.get("gather_yield_bonus", 0.0)) > 0.0
		and float(p_mer.get("consumable_effect_mult", 1.0)) > 1.0
		and float(p_dosa.get("craft_double_bonus", 0.0)) > 0.0,
		"3주인공(어사·상인·도사) 특화 패시브 로드 확인")

	# 5. 전국 이야기 5종 삽화 · BGM 30종 라우팅 · 유물 도감 10종(출처 포함) 검증
	var main_ills := ["ill_ev_main_dosa", "ill_ev_main_eosa", "ill_ev_main_mandeok", "ill_ev_main_merchant", "ill_ev_main_uiju_imsangok"]
	var ill_files_ok := true
	for iid in main_ills:
		if not FileAccess.file_exists("res://assets/illust/%s.png" % iid):
			ill_files_ok = false
	var ev_mandeok := {}
	var ev_imsangok := {}
	for ev_row in db.table("20_events.json", "main_scenarios"):
		var eid := String(ev_row.get("id", ""))
		if eid == "ev_main_mandeok":
			ev_mandeok = ev_row
		elif eid == "ev_main_uiju_imsangok":
			ev_imsangok = ev_row
	var m_st0: Dictionary = ev_mandeok.get("chapters", [{}])[0].get("stages", [{}])[0]
	var i_st0: Dictionary = ev_imsangok.get("chapters", [{}])[0].get("stages", [{}])[0]
	var m_ok: bool = String(m_st0.get("illust", {}).get("illust_id", "")) == "ill_ev_main_mandeok"
	var i_ok: bool = String(i_st0.get("illust", {}).get("illust_id", "")) == "ill_ev_main_uiju_imsangok"
	check(ill_files_ok and m_ok and i_ok, "전국 이야기 삽화 5종 파일 및 ev_main_mandeok/uiju_imsangok 연결 확인 (%s/%s/%s/%s)" % [ill_files_ok, m_ok, i_ok, ev_imsangok.size()])

	var bgm_tbl: Dictionary = db.docs.get("28_audio.json", {}).get("bgm", {})
	var reg_ok: bool = am.REGION_BGM.size() == 17
	var fb_key: String = am._resolve_bgm_key("hero_eosa")
	var boss_prev: String = am.current_bgm
	am.play_boss_bgm(["en_samhan_imperial_dragon"])
	var boss_last: String = am.last_bgm
	check(bgm_tbl.size() >= 30 and reg_ok and bgm_tbl.has(fb_key) and boss_last == "boss_final",
		"BGM 30종 카탈로그·17권역 매핑·대체(fallback)·최종보스 라우팅 확인 (%s/%s)" % [fb_key, boss_last])

	var CE = load("res://scripts/ui/modals/CodexEntries.gd")
	var codex_hids := ["her_012", "her_013", "her_119", "her_n062", "her_n084", "her_n104", "her_n123", "her_n148", "her_n208", "her_n209", "her_n213"]
	var her_files_ok := true
	for hid in codex_hids:
		if not FileAccess.file_exists("res://assets/codex/heritage/%s.png" % hid):
			her_files_ok = false
	var credits_ok: bool = CE.PICTURE_CREDITS.has("her_n084") and CE.PICTURE_CREDITS.has("her_n062") and CE.PICTURE_CREDITS.has("her_n209") and CE.PICTURE_CREDITS.has("her_n213")
	check(her_files_ok and credits_ok, "유물 도감 10종(11파일) 설치 및 공공누리 제1유형 출처 4건 등재 확인")

	# 6. Phase 0+1 보안 · 승급 수락 · 6장/NG+ 가보 · 영령 1명 제한 · 막사 해고/월유지비 회귀 검증
	var AssetsNode = root.get_node("/root/Assets")
	var NG = load("res://scripts/systems/NewGamePlusSystem.gd")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var CM = load("res://scripts/systems/CompanionSystem.gd")
	var bad_h: Dictionary = NG.sanitize_heirloom({"id": "legacy_test", "slot": "weapon", "icon": "../../evil.tres", "tier": 5, "stats": {"atk": 50}})
	check(not AssetsNode._safe_tex_path("res://assets/icons/" + "../../evil.tres")
		and AssetsNode.item_icon("../../evil") == null
		and String(bad_h.get("icon", "x")) == "",
		"보안: 경로 순회 텍스처·가보 아이콘 정제 차단 확인")

	# 승급 퀘스트 trigger_node/requires 보존 확인
	gs.new_game("cls_eosa", "")
	gs.rank = 5
	for k in gs.KNOWLEDGE_KEYS:
		gs.knowledge[k] = 5
	CM.add_companion("cp_chakho", false)
	gs.companions["cp_chakho"]["bond"] = 50
	var pq_raw: Dictionary = CM.next_promotion("cp_chakho")
	gs.current_node = String(pq_raw.get("trigger_node", ""))
	gs.current_region = db.region_of_node(gs.current_node)
	var promo_found := {}
	for qrow in RQ.available_quests():
		if String(qrow.get("id", "")) == String(pq_raw.get("id", "")):
			promo_found = qrow
			break
	check(not promo_found.is_empty() and String(promo_found.get("trigger_node", "")) != "" and RQ.lock_reason(promo_found) == "",
		"동료 승급 퀘스트 available_quests() trigger_node 보존 및 수락 가능 확인")

	# 영령 1명 동행 제한 · 막사 월 유지비(영령 0 / 필멸자 일급×4) · 해고 시 재영입 초기화 확인
	CM.add_companion("cp_gyeonhwon", false)
	CM.add_companion("cp_kimyushin", false)
	var sp_in_party: int = CM.party_spirit_count()
	var sp_upkeep: int = CM.monthly_barracks_upkeep("cp_kimyushin")
	var mortal_upkeep: int = CM.monthly_barracks_upkeep("cp_chakho")
	var to_party_err: String = CM.to_party("cp_kimyushin")
	CM.dismiss_companion("cp_chakho")
	check(sp_in_party == 1 and ("cp_kimyushin" in gs.barracks) and to_party_err != "" and sp_upkeep == 0 and mortal_upkeep > 0 and not gs.companions.has("cp_chakho"),
		"영령 1명 동행 제한 · 막사 월유지비(영령 0/필멸자 %d냥) · 해고 초기화 확인" % mortal_upkeep)

	# 6장 본편 해금 + NG+ T5 가보 Rank 1 장착 가능 확인
	gs.new_game("cls_merchant", "")
	var ch6_base: Dictionary = ES.hero_6ch_config()
	gs.new_game("cls_merchant", "sc_nation_joun_sea_loop")
	var ch6_joun: Dictionary = ES.hero_6ch_config()
	var t5_h: Dictionary = NG.sanitize_heirloom({"id": "legacy_t5_sword", "name": "추억의 명검", "slot": "weapon", "tier": 5, "stats": {"atk": 90}})
	gs.legacy_items["legacy_t5_sword"] = t5_h
	gs.add_item("legacy_t5_sword", 1)
	check(not ch6_base.is_empty() and not ch6_joun.is_empty() and gs.can_equip("legacy_t5_sword") == "",
		"본편/조운 6장 진엔딩 매핑 및 NG+ 5등급 가보 Rank 1 장착 가능 확인")

	# 세이브 부분 복원 시 이전 세션 상태 누수 없음 확인
	gs.money = 99999
	gs.flags["dirty_leak_flag"] = true
	var min_save := {"class_id": "cls_eosa", "money": 500, "rank": 1, "save_version": 3, "legacy_items": {"evil": {"id": "../../evil", "slot": "weapon"}}}
	gs.deserialize_state(min_save)
	check(gs.money == 500 and not gs.flags.has("dirty_leak_flag") and gs.legacy_items.is_empty(),
		"세이브 복원 시 92필드 전체 초기화(누수 0) 및 불량 legacy_items 차단 확인")

	# 7. Phase 2 탁본 1단계·경제/파견소·선물·미연결 훅·전투 보스 내성·인간 동료 보너스 검증
	var OSys = load("res://scripts/systems/OutpostSystem.gd")
	var Surv = load("res://scripts/systems/SurvivalSystem.gd")
	var Craft = load("res://scripts/systems/CraftingSystem.gd")
	var HS = load("res://scripts/systems/HeroStats.gd")
	var CS = load("res://scripts/systems/CodexSystem.gd")
	var Bal = root.get_node("/root/Balance")
	var Comb = load("res://scripts/battle/Combatant.gd")
	var Eng = load("res://scripts/battle/CTBEngine.gd")

	# 탁본: 고등급 지역(MAP_02, Rank 4)은 1단계 단서(sighted)만 해금, 초기(MAP_17, Rank 1)는 초급 은닉지 직접 발견 완화
	gs.new_game("cls_eosa", "")
	gs.rank = 4
	gs.current_region = "MAP_02"
	gs.discovered.clear()
	gs.sighted.clear()
	Side.takbon_done(true)
	check(gs.discovered.is_empty() and gs.sighted.size() > 0,
		"탁본: 중후반(MAP_02/R4) 1단계 단서(sighted=%d)만 해금·즉시발견 0" % gs.sighted.size())
	gs.new_game("cls_eosa", "")
	gs.rank = 1
	gs.current_region = "MAP_17"
	gs.discovered.clear()
	gs.sighted.clear()
	Side.takbon_done(true)
	check(gs.discovered.size() <= 2 and (gs.discovered.size() + gs.sighted.size()) > 0,
		"탁본: 초기(MAP_17/R1) 완화(직접 %d + 단서 %d)" % [gs.discovered.size(), gs.sighted.size()])
	# pas_sa 권역 진입 자동 은닉지 단서 검증
	var Trv = load("res://scripts/systems/TravelSystem.gd")
	gs.new_game("cls_eosa", "")
	gs.knowledge["sa"] = 5
	gs.discovered.clear()
	gs.sighted.clear()
	gs.current_region = "MAP_01"
	Trv.arrive("ND_02_CITY_HANYANGGYEONGJO", true)
	check(gs.sighted.size() >= 1, "pas_sa 권역 진입 시 은닉지 1단계 단서 자동 확보 (%d)" % gs.sighted.size())

	# 파견소 반감·보부상 상향·선물 경제 정상화·유물 예(藝) 보너스·호롱불·도감 521
	var sk40: Dictionary = db.skill("sk_cp_40")
	var sk_joun: Dictionary = db.skill("sk_mt_joun")
	var sk_jeju: Dictionary = db.skill("sk_cp_jeju_simbang")
	var gp_neutral: Dictionary = CM.gift_bond_preview("cp_chakho", "food_rice")
	var gp_ded: Dictionary = CM.gift_bond_preview("cp_chakho", "gift_inkstone")
	gs.add_item("item_oil_lantern", 1)
	var torch_ok: bool = Surv.has_torch()
	var rep_ye0: int = Bal.heritage_reward_expect({"tier": 3, "category": "metal", "hidden": false}, "discover", "", 3, {"sa": 0, "ye": 0})
	var rep_ye5: int = Bal.heritage_reward_expect({"tier": 3, "category": "metal", "hidden": false}, "discover", "", 3, {"sa": 0, "ye": 5})
	check(int(OSys.LEVEL_COST[1]) == 150 and int(OSys.MONEY_BASE) + int(OSys.TYPES["bobusang"]["money_per_tier"]) == 12
		and not sk40.get("effects", {}).has("status")
		and int(sk_joun.get("effects", {}).get("buff_turns", 0)) == 2
		and int(sk_jeju.get("effects", {}).get("buff_turns", 0)) == 2
		and not bool(gp_neutral["matched"]) and int(gp_ded["final"]) > int(gp_neutral["final"])
		and torch_ok and rep_ye5 > rep_ye0 and int(CS.MILESTONES[CS.MILESTONES.size() - 1]["count"]) == 521,
		"Phase 2 경제·스킬 3종·선물·호롱불·예(藝) 유산보너스·도감 521 확인")

	# 인간 동료 고친밀도(80+) +15% & 탈것 전투 스킬 편입 & 보스 charm 면역/DoT 상한
	gs.new_game("cls_merchant", "")
	gs.add_item("mt_joun_ship", 1)
	gs.equipped["mount"] = "mt_joun_ship"
	gs.mount_stamina = 100.0
	CM.add_companion("cp_chakho", false)
	gs.companions["cp_chakho"]["bond"] = 50
	var ps_lo: Dictionary = HS.party_combat_stats()[0]
	var mult_lo: float = float(ps_lo.get("comp_skills", {}).values()[0]["mult"])
	gs.companions["cp_chakho"]["bond"] = 85
	var ps_hi: Dictionary = HS.party_combat_stats()[0]
	var mult_hi: float = float(ps_hi.get("comp_skills", {}).values()[0]["mult"])
	var has_mt_sk: bool = "sk_mt_joun" in ps_hi.get("skills", [])
	var boss_c = Comb.from_stats({"id": "test_boss", "name": "시험보스", "hp": 3000.0, "atk": 40.0, "def": 20.0, "boss_tier": 4, "combat_speed": 100.0}, "enemy")
	boss_c.add_status("charm", 2)
	boss_c.add_status("fear", 3)
	boss_c.add_status("poison", 2)
	var charm_blocked: bool = not boss_c.statuses.has("charm")
	var fear_capped: bool = int(boss_c.statuses.get("fear", 0)) == 1
	var eng = Eng.new()
	eng.setup([ps_hi], [["en_bulgasari"]], {}, 1)
	eng.enemies[0].max_hp = 3000.0
	eng.enemies[0].hp = 3000.0
	eng.enemies[0].speed = 500.0
	eng.enemies[0].add_status("poison", 2)
	var hp_before: float = eng.enemies[0].hp
	eng.begin_next_turn()
	var dot_dmg: float = hp_before - eng.enemies[0].hp
	check(mult_hi > mult_lo * 1.14 and has_mt_sk and charm_blocked and fear_capped and dot_dmg > 0.0 and dot_dmg <= 106.0,
		"인간 동료 80+ 위력+15%%(%.2f→%.2f) · 탈것 전투스킬(%s) · 보스 charm면역/fear1턴/DoT상한(%.0f)" % [mult_lo, mult_hi, has_mt_sk, dot_dmg])

	print("[PHASE_U] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
