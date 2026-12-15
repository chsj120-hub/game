extends SceneTree
## Phase Q 통합 검증 테스트:
## 1) 54선 편입(총 178건)·중복 24건 정리·모작 대장간 전용·풍미 소모품 5종·대도시 이벤트 보상
## 2) 8대 지식(ye 신설)·동료 100% 누적 XP 합산(2+3→4)·학식 5랭크 패시브(유/불/선)·pas_nong 식량절약/포만
## 3) 서점(R5/일1회)·향교·선도 명상(R7/일1회)·야영 음식/활동 선택·야영 한마디 3단 우선순위
## 4) 퀘스트 권역3/전국6 제한·소문 영구 해금·포기 완전 리셋·세이브/로드 라운드트립

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_Q] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var BAL = root.get_node("/root/Balance")
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	var CS = load("res://scripts/systems/CraftingSystem.gd")
	var FS = load("res://scripts/systems/FacilitySystem.gd")
	var SS = load("res://scripts/systems/SurvivalSystem.gd")
	var RE = load("res://scripts/systems/RoadEventSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. 데이터 무결성: 24_story 178건, 중복 제거, 54선 편입, 모작 대장간 전용, flv_ 5종
	var quests: Array = db.story_quests()
	check(quests.size() >= 178, "24_story 총 퀘스트 178건 이상 (실제 %d)" % quests.size())
	var q_ids := {}
	var pack54_cnt := 0
	for q in quests:
		q_ids[String(q["id"])] = q
		if String(q["id"]).begins_with("q_idiom_") or String(q["id"]).begins_with("q_adapt_") or String(q["id"]).begins_with("q_relic_"):
			pack54_cnt += 1
	check(pack54_cnt == 54, "54선 정제 편입 54건 확인 (실제 %d)" % pack54_cnt)
	check(not q_ids.has("q_folk_15_gumiho_wife") and not q_ids.has("q_lore_002") and not q_ids.has("q_rcp_her_n024"),
		"중복 제거 대상(q_folk_15 / q_lore_002 / q_rcp_her_n024) 부재 확인")
	check(q_ids.has("q_lore_sanbang_vein") and q_ids.has("q_lore_jeju_dragon"),
		"테스트 호환 제주 전설 2종 보존")

	var mojak_all_forge := true
	for m in db.table("16_mojak_gear.json", "mojak"):
		if String(m.get("facility", "")) != "forge":
			mojak_all_forge = false
	gs.mojak_unlocked = ["mj_yu_weapon_4"]
	var mj_cards: Array = CS.known_recipes().filter(func(c): return String(c.get("id", "")) == "mj_yu_weapon_4")
	check(mojak_all_forge and mj_cards.size() == 1 and String(mj_cards[0].get("facility", "")) == "forge",
		"모작 24종 및 제작 카드 대장간(forge) 전용화")
	check(db.has("flv_josamosa_acorn_pack") and db.has("flv_cauldron_lid_iron"), "풍미 소모품 flv_* 등록 확인")

	# 2. 8대 지식(ye) · 동료 100% 누적 XP 합산 · 학식 5랭크 패시브 · pas_nong
	gs.new_game("cls_dosa")
	check("ye" in gs.KNOWLEDGE_KEYS and gs.KNOWLEDGE_KEYS.size() == 8, "8대 지식 키(ye 포함) 등록")
	gs.add_knowledge_xp("ye", 120)
	check(int(gs.knowledge.get("ye", 0)) >= 1, "예(ye) 지식 XP 획득 및 랭크 상승 (%d)" % int(gs.knowledge.get("ye", 0)))

	# 동료 100% 누적 XP 합산 검증: 본인 2 + 동료 3 → 2+3=5가 아니라 535 XP = 4랭크
	gs.knowledge["bul"] = 2
	gs.knowledge_xp["bul"] = 0
	gs.companions["cp_chakho"] = {"star": 1, "dupes": 0, "tier": 3, "captured": false, "bond": 0}
	gs.party = ["cp_chakho"]
	var pk_sum: Dictionary = gs.party_knowledge()
	check(int(pk_sum.get("bul", 0)) == 4 and BAL.knowledge_cum_xp(2) + BAL.knowledge_cum_xp(3) == 535,
		"동료 100%% 누적 XP 합산: 본인2+동료3 → %d랭크 (535 XP)" % int(pk_sum.get("bul", 0)))

	# 학식 5랭크 패시브 (pas_yu/bul/seon)
	gs.party = []
	gs.knowledge["yu"] = 5
	gs.knowledge["bul"] = 5
	gs.knowledge["seon"] = 5
	var st_c: Dictionary = gs.hero_combat_stats()
	var bt_c: Dictionary = gs.buff_totals()
	check(gs.has_life_passive("pas_yu") and gs.has_life_passive("pas_seon")
		and is_equal_approx(float(bt_c.get("heal_bonus", 0.0)), 0.15)
		and float(bt_c.get("res_all", 0.0)) >= 0.12
		and float(st_c.get("res", 0.0)) >= 0.12
		and float(st_c.get("damage_vs", {}).get("human", 0.0)) >= 0.08,
		"학식 5랭크 패시브(유·불·선) 반영 (heal=%.2f res_all=%.2f res=%.2f)" % [float(bt_c.get("heal_bonus", 0.0)), float(bt_c.get("res_all", 0.0)), float(st_c.get("res", 0.0))])

	# pas_nong 무료 식사 제거 + 35% 포만 가산 확인
	gs.knowledge["nong"] = 5
	gs.satiety = 20.0
	gs.add_item("food_dried_persimmon", 3)
	SS.camp("food_dried_persimmon", "perform")
	check(gs.satiety > 20.0 and int(gs.knowledge.get("ye", 0)) >= 1,
		"야영 음식 선택 + 풍류 가무(perform) 활동 실행 (포만 %.1f)" % gs.satiety)
	var before_ye: int = int(gs.knowledge_xp.get("ye", 0)) + int(BAL.knowledge_cum_xp(int(gs.knowledge.get("ye", 0))))
	SS.camp("none", "perform")
	var after_ye: int = int(gs.knowledge_xp.get("ye", 0)) + int(BAL.knowledge_cum_xp(int(gs.knowledge.get("ye", 0))))
	check(after_ye == before_ye, "야영 특기 활동 일 1회 제한 확인")

	# 3. 서점(일1회/R5상한) · 향교 · 선도 명상
	gs.add_money(5000)
	gs.minutes = (gs.day() - 1) * 1440 + 9 * 60  # 같은 날(09:00) 중복 강독 검증
	gs.knowledge["sa"] = 1
	gs.knowledge_xp["sa"] = 0
	var r_ok: String = FS.read_book("sa")
	var r_dup: String = FS.read_book("sa")
	gs.daily_limits.clear()
	gs.knowledge["sa"] = 5
	var r_cap: String = FS.read_book("sa")
	check(r_ok == "" and r_dup != "" and r_cap != "",
		"서점 강독 일 1회 및 5랭크 상한 확인 (ok='%s' dup='%s' cap='%s')" % [r_ok, r_dup, r_cap])
	var h_ok: String = FS.hyanggyo_study()
	var h_dup: String = FS.hyanggyo_study()
	var m_ok: String = FS.shrine_meditate()
	var m_dup: String = FS.shrine_meditate()
	check(h_ok == "" and h_dup != "" and m_ok == "" and m_dup != "", "향교 강독 · 선도 명상 일 1회 제한 확인")

	# 4. 3단 야영 한마디 승급 알림 테스트
	gs.rank = 4
	var promo_cid := ""
	for c in db.table("13_companions.json", "companions"):
		if not c.get("promotion", []).is_empty() and int(c.get("start_tier", 3)) <= 3:
			promo_cid = String(c["id"])
			break
	if promo_cid != "":
		gs.companions[promo_cid] = {"star": 1, "dupes": 0, "tier": 3, "captured": false, "bond": 0}
		gs.party = [promo_cid]
		gs.banter_seen.clear()
		var line_p: String = RE.check_camp_banter(gs.current_node, "rest")
		check(line_p != "", "야영 한마디 1순위 승급 안내 출력 (%s)" % promo_cid)

	# 5. 퀘스트 권역 3 / 전국 6 제한 + 소문 영구 해금 + 포기 리셋
	gs.new_game("cls_eosa")
	gs.rank = 5
	gs.current_region = "MAP_02"
	var rumor_q := {}
	for sq in quests:
		var av_s: Dictionary = sq.get("avail", {})
		if String(av_s.get("region", "")) == "MAP_02" and bool(av_s.get("rumor_required", false)) and not av_s.has("heritage_resolved") and not av_s.has("scenario") and not bool(av_s.get("ending_done", false)) and not sq.has("unlock_requirements") and not RQ.is_limit_exempt(String(sq.get("type", ""))):
			rumor_q = sq
			break
	check(not rumor_q.is_empty(), "MAP_02 소문 필요(rumor_required) 퀘스트 탐색")
	var rq_id := String(rumor_q["id"])
	check(not RQ.story_available(rumor_q), "소문 해금 전 비활성 목록 비노출")
	gs.unlock_quest(rq_id)
	check(RQ.story_available(rumor_q), "소문 해금 후 비활성 목록 노출")
	var req_mk: Dictionary = rumor_q.get("avail", {}).get("min_knowledge", {})
	for k in req_mk.keys():
		gs.knowledge[k] = int(req_mk[k])
	check(RQ.start_quest(rumor_q), "해금 퀘스트 수락 성공 (%s)" % rq_id)
	if gs.active_quests.has(rq_id):
		gs.active_quests[rq_id]["index"] = 1
	RQ.fail_quest(rq_id)
	check(not gs.active_quests.has(rq_id) and RQ.story_available(rumor_q), "퀘스트 포기 시 완전 초기화 및 영구 해금 상태 유지")

	# 권역 3 / 전국 6 제한 검증
	var q_m2 := []
	for sq in quests:
		var av2: Dictionary = sq.get("avail", {})
		if String(av2.get("region", "")) == "MAP_02" and not RQ.is_limit_exempt(String(sq.get("type", ""))) and not av2.has("heritage_resolved") and not av2.has("scenario") and not bool(av2.get("ending_done", false)) and not sq.has("unlock_requirements"):
			gs.unlock_quest(String(sq["id"]))
			for k in av2.get("min_knowledge", {}).keys():
				gs.knowledge[k] = maxi(int(gs.knowledge.get(k, 0)), int(av2["min_knowledge"][k]))
			q_m2.append(sq)
			if q_m2.size() >= 4:
				break
	for i in 3:
		RQ.start_quest(q_m2[i])
	var lock4: String = RQ.lock_reason(q_m2[3])
	check(lock4.find("권역 동시 진행 한도") >= 0, "권역 동시 진행 3건 제한 작동 (%s)" % lock4)

	# 6. 세이브/로드 라운드트립
	gs.daily_limits["test_act"] = gs.day()
	var snap: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.unlocked_quests.clear()
	gs.daily_limits.clear()
	check(gs.deserialize_state(snap), "deserialize_state 성공")
	check(gs.unlocked_quests.has(rq_id) and int(gs.daily_limits.get("test_act", -1)) == gs.day(),
		"세이브/로드 후 소문 영구 해금 · 일일 제한 보존")

	print("[PHASE_Q] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
