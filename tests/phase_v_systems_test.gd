extends SceneTree
## Phase V-Systems 검증 테스트:
## 1) ConditionEval / CraftingPlanner / SkillSlotService 모듈 검증
## 2) 야영 2트랙 동적 대사 (camp_banter_any)
## 3) 퀘스트 순차 체인 · 게시판 · 소문 3/3 캡 · 단일 추적 핀 · 4탭 · 성향 +15% · 동료 party+bond50 게이트
## 4) 경제 싱크(+5 개량 · town_dev tier_costs · 행단 Lv0..4 · 객주 지점 배당 · 심화 강론 1.6x)
## 5) 제6장 완결 · 대도시 여정 마감 · NG+ ('추억의 가보', 타 주인공 유물 해방, 7특전, 세이브/로드)

var main: Control
var gs
var db
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_V_SYS] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	var bal = root.get_node("/root/Balance")
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	var CS = load("res://scripts/systems/CraftingSystem.gd")
	var TS = load("res://scripts/systems/TradeSystem.gd")
	var FS = load("res://scripts/systems/FacilitySystem.gd")
	var SS = load("res://scripts/systems/SurvivalSystem.gd")
	var RE = load("res://scripts/systems/RoadEventSystem.gd")
	var CE = load("res://scripts/systems/ConditionEval.gd")
	var NG = load("res://scripts/systems/NewGamePlusSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 기존 user://ngplus_meta.json 백업
	var had_meta: bool = NG.has_ng_meta()
	var old_meta_txt: String = FileAccess.get_file_as_string(NG.META_PATH) if had_meta else ""

	# 1. Stage 3 모듈 검증
	gs.new_game("cls_eosa")
	check(CE.check({"rank": 1}) == "" and CE.check({"rank": 5}) != "", "ConditionEval 랭크 검사")
	check(gs.active_skill_slots() == 3 and gs.passive_skill_slots() == 3, "SkillSlotService 기본 3+3 슬롯 위임")
	gs.rank = 4
	check(gs.active_skill_slots() == 4, "Rank 4 액티브 4슬롯 해방")
	var plan: Dictionary = gs.material_plan([{"id": "food_rice", "qty": 1}])
	check(typeof(plan) == TYPE_DICTIONARY and plan.has("ok"), "CraftingPlanner 위임 동작")

	# 2. 2트랙 동적 야영 대사 (camp_banter_any)
	gs.new_game("cls_eosa")
	gs.party = ["cp_c08"]
	gs.companions["cp_c08"] = {"star": 1, "dupes": 0, "tier": 3, "captured": false, "bond": 10}
	for b in RE.doc().get("banter", []):
		if String(b.get("companion", "")) == "cp_c08":
			gs.banter_seen[String(b["id"])] = gs.day()
	gs.rng.seed = 42
	var got_any := ""
	for attempt in 20:
		var line: String = RE.check_camp_banter(gs.current_node, "rest")
		if line != "":
			got_any = line
			break
	check(got_any != "" and got_any.find("{region}") < 0 and got_any.find("{place}") < 0, "2트랙 동적 야영 한마디 치환 출력")

	# 3. 순차 체인 · 게시판 · 소문 3/3 · 단일 추적 핀 · 4탭 · 성향 +15% · 동료 party 게이트
	var quests: Array = db.story_quests()
	var chained_q := {}
	for q in quests:
		if String(q.get("avail", {}).get("prereq_quest", "")) != "":
			chained_q = q
			break
	check(not chained_q.is_empty(), "24_story 순차 연계(prereq_quest) 퀘스트 존재")
	if not chained_q.is_empty():
		var lock_pre: String = RQ.lock_reason(chained_q)
		check(lock_pre != "", "선행 퀘스트 미완료 시 후속 퀘스트 잠금 (%s)" % lock_pre)

	gs.rank = 5
	var blist: Array = RQ.board_quests(gs.current_node, "jumak")
	check(blist.size() >= 1 and blist.size() <= 5, "주막 의뢰 게시판 선별 (%d건)" % blist.size())

	# 소문 상한 테스트(칸 수는 신분에 따라 3~5)
	var rumor_ids := []
	for sq in quests:
		if bool(sq.get("avail", {}).get("rumor_required", false)):
			rumor_ids.append(String(sq["id"]))
			if rumor_ids.size() >= RQ.max_rumor_active():
				break
	for rid in rumor_ids:
		gs.unlock_quest(String(rid))
	check(RQ.active_rumor_count() >= RQ.max_rumor_active() and RQ.try_rumor_quest("inn") == "", "미결 소문 %d/%d건 시 새 풍문 차단" % [RQ.active_rumor_count(), RQ.max_rumor_active()])

	# 단일 추적 핀 + MapModal._get_targets()
	gs.new_game("cls_merchant")
	gs.rank = 5
	var two_q := []
	for sq in quests:
		var av: Dictionary = sq.get("avail", {})
		if String(av.get("region", "")) == gs.current_region and not av.get("rumor_required", false) and not av.get("heritage_resolved") and not av.get("scenario") and not av.get("ending_done", false) and not av.has("prereq_quest") and not av.has("min_knowledge") and not sq.has("unlock_requirements") and not RQ.is_limit_exempt(String(sq.get("type", ""))):
			two_q.append(sq)
			if two_q.size() >= 2:
				break
	if two_q.size() >= 2:
		RQ.start_quest(two_q[0])
		RQ.start_quest(two_q[1])
		RQ.set_tracked_quest(String(two_q[1]["id"]))
		main.map_modal._targets_dirty = true
		var tgs: Array = main.map_modal._get_targets()
		var expected_node: String = db.node_of(RQ.current_target(String(two_q[1]["id"])))
		check(gs.tracked_quest_id == String(two_q[1]["id"]) and tgs.has(expected_node), "단일 추적 핀 전환 및 MapModal 단일 타겟 반영")

	# 성향 +15% & 동료 party 게이트
	check(RQ.is_hero_recommended({"type": "trade_story"}), "보부상 무역 성향 추천(★추천) 판정")
	gs.companions["cp_c08"] = {"star": 1, "dupes": 0, "tier": 3, "captured": false, "bond": 50}
	gs.party = []
	var has_bond_off_party := false
	for aq in RQ.available_quests():
		if String(aq.get("bond_companion", "")) == "cp_c08":
			has_bond_off_party = true
	gs.party = ["cp_c08"]
	var has_bond_in_party := false
	for aq2 in RQ.available_quests():
		if String(aq2.get("bond_companion", "")) == "cp_c08":
			has_bond_in_party = true
	check(not has_bond_off_party and has_bond_in_party, "동료 인연 퀘스트 동행+친밀도50 게이트 확인")

	# 4tabs Journal UI refresh smoke check
	main.codex_quest_modal.open_quests("main")
	check(main.codex_quest_modal.visible and main.codex_quest_modal.sub_tab == "main", "4탭 퀘스트 장부(CodexQuestModal) 오픈")
	main.codex_quest_modal.close()

	# 4. 경제 싱크 검증
	check(bal.town_dev_cost(0) == 300 and bal.town_dev_cost(4) == 12000, "도시 발전도 tier_costs [300..12000] 적용")
	gs.new_game("cls_eosa")
	gs.current_node = "ND_02_CITY_SUWONHWASEONG"  # 소읍(진위현) 시작 개편 후 대도시 기능 검증용 이동
	gs.current_region = "MAP_02"
	gs.rank = 5
	gs.add_money(50000)
	var base_cap: float = gs.carry_capacity()
	var base_spd: float = SS.speed_now("road")
	check(TS.upgrade_caravan() == "" and TS.upgrade_caravan() == "", "행단 확장 Lv.0→Lv.2 성공")
	check(gs.carry_capacity() >= base_cap + 44.0 and SS.speed_now("road") > base_spd, "행단 Lv.2 적재(+45) · 이동속도 가산")
	check(TS.setup_branch() == "" and gs.branches.has(gs.current_node), "대도시 객주 지점 설립 성공")
	var mon_before_day: int = gs.money
	TS.daily_economy(gs.day() + 1)
	check(gs.money == mon_before_day - 18 + 30, "일일 경제(객주 배당+30 − 행단 유지비18) 정확성")

	# 대장간 +5 개량
	gs.town_dev[gs.current_node] = 5
	for m_id in ["mat_iron", "mat_steel", "mat_meteor_iron"]:
		gs.add_item(m_id, 20)
	var w_id := "eq_w1_mokgeom"
	gs.add_item(w_id, 1)  # 시작 소지품에서 뺐으므로 직접 지급
	var upg_ok := true
	for _step in 5:
		if CS.upgrade_equipment(w_id) != "":
			upg_ok = false
			break
		if not "#" in w_id:  # 첫 강화에서 번호 붙은 개체로 바뀐다
			for k in gs.inventory.keys():
				if String(k).begins_with(w_id + "#"):
					w_id = String(k)
	check(upg_ok and int(gs.item_upgrades.get(w_id, 0)) == 5, "장비 +5강 개량 및 2차 비용 적용")
	gs.completed_lessons = {"MAP_01:hyanggyo": 2, "MAP_03:temple": 2, "MAP_04:shrine": 2, "MAP_02:hyanggyo": 1}
	var deep_act: Dictionary = FS._curriculum_action("MAP_02", "hyanggyo", "hyanggyo_study", "경전 강독", "유")
	check(String(deep_act.get("hint", "")).find("120냥") >= 0, "후반 심화 강론 1.6배 비용 인상 적용 (%s)" % String(deep_act.get("hint", "")))

	# 5. 제6장 완결 · 여정 마감 · NG+ 계승
	gs.flags["ch6_completed"] = true
	gs.ending_seen = true
	for _hi in range(5):
		gs.discovered["test_hid_%d" % _hi] = true
	gs.home_node = gs.current_node  # 여정 마감은 거점 건물에서만
	gs.outpost_lv = 4
	gs.town_dev[gs.home_node] = 2
	gs.add_item("eq_w1_birch_fan", 1)  # 택배 창고로 남길 장비
	check(NG.can_retire_here() == "", "거점 건물 여정 마감 가능 조건 충족")
	var meta: Dictionary = NG.retire_to_ngplus(w_id)
	check(int(meta.get("cycles_cleared", 0)) >= 1 and String(meta.get("heirloom", {}).get("name", "")).begins_with("추억의 "),
		"여정 마감 시 계승 점수·추억의 가보('%s') 생성" % String(meta.get("heirloom", {}).get("name", "")))
	var ng_err: String = NG.start_ng_plus("cls_merchant", "sc_jeju_mandeok", ["ng_carry_money", "ng_cross_relics", "ng_knowledge_boost", "ng_start_caravan"])
	check(ng_err == "" and gs.ng_cycle >= 2 and gs.caravan_level >= 1 and gs.has_item("legacy_" + db.base_id(w_id)),  # 가보 id 에는 개체 번호(#N)가 붙지 않는다
		"NG+ 2회차 시작 및 특전·추억의 가보 지급 (%s)" % ng_err)
	# 타 직업 전용 유물 장착 해제 확인
	var eosa_only_id := ""
	for it in db.table("02_equipment.json", "items"):
		var cr: Array = it.get("class_restriction", [])
		if not cr.is_empty() and not ("cls_merchant" in cr):
			eosa_only_id = String(it["id"])
			break
	if eosa_only_id != "":
		gs.rank = 5
		gs.add_item(eosa_only_id, 1)
		check(gs.can_equip(eosa_only_id, gs.slot_for(eosa_only_id)) == "", "NG+ '전용 유물 해방'으로 타 주인공 전용 장비 착용 허용")

	# 거점 계승: 단계·발전도 기록, 장비 택배 창고, 다른 주인공 거점 흔적
	var HD = load("res://scripts/systems/HomesteadDepot.gd")
	var rec: Dictionary = HD.home_record("cls_eosa")
	check(int(rec.get("lv", 0)) == 4 and int(rec.get("dev", 0)) == 2, "은퇴 때 주인공별 거점 단계·발전도 기록 (%s)" % str(rec))
	check(HD.depot().has("eq_w1_birch_fan") and int(HD.depot().get(db.base_id(w_id), {}).get("qty", 0)) == 1, "장비는 택배 창고에 남고 가보 지정본은 제외")
	var OS = load("res://scripts/systems/OutpostSystem.gd")
	gs.home_node = OS.start_home("cls_merchant")
	gs.current_node = gs.home_node
	gs.money = 9000
	check(HD.available() and HD.order("eq_w1_birch_fan") == "" and HD.parcels().size() == 1 and not gs.has_item("eq_w1_birch_fan"), "택배 주문: 비용 지불·배송 중")
	check(HD.arrived().is_empty() and HD.collect() == 0, "배송 날짜 전에는 받을 수 없음")
	gs.minutes += 20 * 1440
	check(HD.collect() == 1 and gs.has_item("eq_w1_birch_fan") and not HD.depot().has("eq_w1_birch_fan"), "날짜가 지나면 택배 도착·창고에서 빠짐")
	gs.current_node = OS.start_home("cls_eosa")
	var food0: int = gs.count("food_barley")
	check(HD.trace_class() == "cls_eosa" and HD.trace_visit() == "" and gs.count("food_barley") > food0 and HD.trace_visit() != "", "다른 주인공 거점 흔적: 하루 한 번 물자")
	gs.current_node = gs.home_node

	# 세이브/로드 라운드트립
	var snap: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	check(gs.deserialize_state(snap) and gs.ng_cycle >= 2 and gs.has_item("legacy_" + db.base_id(w_id)) and gs.caravan_level >= 1,
		"세이브/로드 후 NG+ 필드·추억의 가보·행단 보존")

	# 테스트용 ngplus_meta 복원/정리
	if had_meta:
		var fw := FileAccess.open(NG.META_PATH, FileAccess.WRITE)
		if fw != null:
			fw.store_string(old_meta_txt)
	elif FileAccess.file_exists(NG.META_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(NG.META_PATH))

	print("[PHASE_V_SYS] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
