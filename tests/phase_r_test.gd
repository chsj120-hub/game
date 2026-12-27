extends SceneTree
## Phase R 통합 검증 테스트:
## 1) 선물 10종(제작 6 + 특수 4) · 춤/노래 스킬 10종 · 국가무형유산 10건 · 예술 퀘스트 10편 데이터 검증
## 2) 동료 승급 퀘스트 친밀도 요구 조건(promotion_lock) 및 해금 검증
## 3) 동료 선물(취향 ×1.5 · 일 1회 · 야영/거점) 및 예술(ye) 전역 친밀도 보너스 검증
## 4) 무형유산 전수 퀘스트 완료 → learned_skills 영구 습득 & 전투 스탯 반영
## 5) 도시 풍류 공연(엽전·명성·예 XP·친밀도 · 일 1회) & 세이브/로드 라운드트립

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_R] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var CS = load("res://scripts/systems/CraftingSystem.gd")
	var CM = load("res://scripts/systems/CompanionSystem.gd")
	var FS = load("res://scripts/systems/FacilitySystem.gd")
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. 데이터 무결성 확인
	var gift_ids := [
		"gift_silk_knot", "gift_bamboo_fan", "gift_honey_yakgwa", "gift_incense_pouch",
		"gift_inkstone", "gift_najeon_box", "gift_pansori_fan", "gift_talchum_charm",
		"gift_jongmyo_jade", "gift_arirang_flute",
	]
	var gifts_ok := true
	for gid in gift_ids:
		if not db.has(gid) or not CM.is_gift_item(gid):
			gifts_ok = false
	check(gifts_ok and not CM.is_gift_item("mat_iron"), "선물 아이템 10종 등록 및 비선물(mat_iron) 구분")

	var int_hids := [
		"her_int_jongmyo_music", "her_int_anseong_namsadang", "her_int_gangneung_danoje",
		"her_int_jeongseon_arirang", "her_int_chungju_gayageum", "her_int_namwon_pansori",
		"her_int_jindo_ganggang", "her_int_andong_hahoetal", "her_int_jinju_geommu",
		"her_int_pyeongyang_seodo",
	]
	var hers_ok := true
	for hid in int_hids:
		var hr: Dictionary = db.get_row(hid)
		if hr.is_empty() or not String(hr.get("designation", "")).contains("무형유산"):
			hers_ok = false
		var nid := String(hr.get("node", ""))
		var found_at := false
		for ah in db.heritages_at(nid):
			if String(ah.get("id", "")) == hid:
				found_at = true
				break
		if not found_at:
			hers_ok = false
	check(hers_ok, "국가무형유산 10건 등록 및 거점 heritages_at 연동")

	var art_sk_cnt := 0
	for sk in db.table("14_skills.json", "skills"):
		if String(sk.get("id", "")).begins_with("sk_art_") and String(sk.get("owner", "")) == "hero":
			art_sk_cnt += 1
	check(art_sk_cnt == 10, "춤·노래(예술) 주인공 스킬 10종 등록 (%d)" % art_sk_cnt)

	gs.new_game("cls_eosa")
	gs.add_item("bk_tool_gongbang", 1)
	var craft_gifts: Array = CS.known_recipes().filter(func(c): return String(c.get("id", "")) == "gift_silk_knot")
	check(craft_gifts.size() == 1, "제작 선물(오색 비단 매듭 노리개) 비전서 연동")

	# 2. 친밀도 기반 승급 잠금 + 선물 + 예(ye) 보너스 검증
	gs.rank = 5
	gs.knowledge["bul"] = 5
	gs.knowledge["ye"] = 0
	gs.companions["cp_chakho"] = {"star": 1, "dupes": 0, "tier": 1, "captured": false, "bond": 5}
	gs.party = ["cp_chakho"]
	var pq: Dictionary = CM.next_promotion("cp_chakho")
	gs.current_node = String(pq.get("trigger_node", ""))
	var lock_low: String = CM.promotion_lock("cp_chakho", pq)
	check(lock_low.begins_with("친밀도"), "친밀도 부족 시 승급 퀘스트 잠금 (%s)" % lock_low)

	# 선호 선물 + 예 5랭크 보너스 비교
	gs.knowledge["ye"] = 5
	gs.add_item("gift_incense_pouch", 2)  # spiritual 선호(기본 15 × 1.5 = 23, ye 5 = ×1.4 → +32)
	var b_before: int = CM.bond_of("cp_chakho")
	var g_err1: String = CM.give_gift("cp_chakho", "gift_incense_pouch", true)
	var b_after: int = CM.bond_of("cp_chakho")
	var g_err2: String = CM.give_gift("cp_chakho", "gift_incense_pouch", true)
	check(g_err1 == "" and (b_after - b_before) >= 30 and g_err2 != "",
		"선물 전달(선호×1.5 + 예 보너스 → +%d) 및 일 1회 제한 확인" % [b_after - b_before])
	var lock_ok: String = CM.promotion_lock("cp_chakho", pq)
	check(lock_ok == "", "친밀도 충족 후 승급 퀘스트 잠금 해제 (lock='%s')" % lock_ok)

	# 3. 무형유산 퀘스트 완료 → learned_skills 영구 습득 & 전투 스탯 반영
	gs.new_game("cls_merchant")
	gs.current_region = "MAP_02"
	var q_art := {}
	for sq in db.story_quests():
		if String(sq.get("id", "")) == "q_art_02_anseong_tightrope":
			q_art = sq
			break
	check(not q_art.is_empty() and RQ.start_quest(q_art), "무형유산 퀘스트(안성 줄타기) 수락")
	for nd in q_art.get("route", []):
		RQ.on_node_visited(String(nd))
	gs.equip_active_skill("sk_art_tightrope_step", 2)
	var st_m: Dictionary = gs.hero_combat_stats()
	check(("sk_art_tightrope_step" in gs.learned_skills) and ("sk_art_tightrope_step" in st_m.get("skills", [])),
		"무형유산 퀘스트 완료 후 스킬 영구 습득 및 전투 스탯 반영")

	# 4. 도시 공연 액션 및 보상 검증
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	var jumak_acts: Array = FS.actions("jumak")
	var has_perf := false
	var has_gift := false
	for a in jumak_acts:
		if String(a.get("id", "")) == "city_perform":
			has_perf = true
		if String(a.get("id", "")) == "give_gift":
			has_gift = true
	check(has_perf and has_gift, "대도시 주막 메뉴에 풍류 공연 · 선물 건네기 노출")
	var mon_before: int = gs.money
	var rep_before: int = gs.reputation
	var perf_err1: String = FS.city_perform_done(true)
	var perf_err2: String = FS.city_perform_done(true)
	check(perf_err1 == "" and gs.money > mon_before and gs.reputation > rep_before and perf_err2 != "",
		"도시 공연 성공(엽전 +%d, 명성 +%d) 및 일 1회 제한" % [gs.money - mon_before, gs.reputation - rep_before])

	# 5. 세이브/로드 라운드트립
	var snap: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.learned_skills.clear()
	check(gs.deserialize_state(snap) and ("sk_art_tightrope_step" in gs.learned_skills),
		"세이브/로드 후 습득 예술 스킬 보존")

	print("[PHASE_R] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
