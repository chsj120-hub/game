extends SceneTree
## Phase 2 통합 회귀 검사:
## 1) 26_world_economy.json · 27_road_events.json 로드
## 2) 무역 장부(record_ledger) · 최고 매각 추천(best_sell_hint)
## 3) 5일장 시세 변동(market_booms) · 절기 대형 장시(seasonal_fairs) · 가격 배율 반영
## 4) 라이벌 상단(rivals) 계약 생성 · 납품 보상
## 5) 비전투 노상 돌발 이벤트(RoadEventSystem) · 튜토리얼 중 억제
## 6) 동료 명소/야영 한마디(banter) · 중복 방지 · 친밀도 상승
## 7) 동료 행단 5직책 배치 · 적합 ×1.5 · 친밀도 배율 · 시스템 효과 반영
## 8) 장마/홍수 나루 통제 훅

var main: Control
var gs
var db
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE2] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	var MES = load("res://scripts/systems/MarketEventSystem.gd")
	var RES = load("res://scripts/systems/RoadEventSystem.gd")
	var CS = load("res://scripts/systems/CompanionSystem.gd")
	var TS = load("res://scripts/systems/TradeSystem.gd")
	var TrS = load("res://scripts/systems/TravelSystem.gd")
	var SS = load("res://scripts/systems/SurvivalSystem.gd")
	var HS = load("res://scripts/systems/HeritageSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. 데이터 로드
	check(not MES.doc().is_empty() and not RES.doc().is_empty(), "26_world_economy · 27_road_events 로드")

	# 2. 무역 장부 + 최고 매각 힌트
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	main._close_menu()
	gs.current_region = "MAP_17"
	gs.current_node = "ND_17_CITY_JEJUMOKJEJUEUPSEONG"
	gs.inside_node = true
	MES.record_ledger()
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.add_item("sp_jeju_gamgyul", 2)
	MES.record_ledger()
	var hint: Dictionary = MES.best_sell_hint("sp_jeju_gamgyul")
	check(gs.price_ledger.has("MAP_17") and gs.price_ledger.has("MAP_02") and String(hint.get("region", "")) == "MAP_02", "무역 장부 기록 및 최고 매각 권역 추천(%s: %d냥)" % [hint.get("region", ""), int(hint.get("price", 0))])

	# 3. 5일장 시세 변동 + 절기 대형 장시 배율
	MES.ensure_cycle()
	check(gs.market_booms.size() >= 2, "5일장 시세 변동 생성 (%d건)" % gs.market_booms.size())
	var base_hanji: int = TS.sell_price("sp_jeonju_hanji")
	gs.market_booms = [{"id": "test_boom", "name": "시험 급등", "desc": "한지 급등", "region": "MAP_02", "match_keywords": ["한지"], "sell_mult": 1.5, "buy_mult": 1.0, "cycle": TS.market_cycle_id()}]
	var boom_hanji: int = TS.sell_price("sp_jeonju_hanji")
	check(boom_hanji > base_hanji, "시세 변동 배율 반영 (한지 %d → %d냥)" % [base_hanji, boom_hanji])

	# 대구 약령시 춘장(경칩 = day 31..45; start_day=1은 입춘, day 31 = 경칩)
	gs.minutes = 31 * 1440 + 720
	gs.current_region = "MAP_10"
	gs.current_node = "ND_10_CITY_DAEGUGYEONGSANGGAMYEONG"
	var fairs: Array = MES.active_fairs(gs.current_node)
	var mult_fair: float = MES.price_mult("sp_gaeseong_insam", "MAP_10", false)
	check(not fairs.is_empty() and mult_fair > 1.0, "절기 대형 장시 활성(%s · %s, 매도배율 ×%.2f)" % [gs.solar_term(), fairs[0]["name"] if not fairs.is_empty() else "-", mult_fair])

	# 4. 라이벌 상단 계약 생성 + 납품
	MES.ensure_cycle()
	var contracts: Dictionary = gs.rival_state.get("contracts", {})
	check(contracts.size() == 3, "3대 라이벌 상단 계약 생성")
	var first_rv := String(contracts.keys()[0])
	var c0: Dictionary = contracts[first_rv]
	gs.current_node = String(c0["node"])
	gs.current_region = db.region_of_node(gs.current_node)
	gs.add_item(String(c0["item_id"]), int(c0["qty"]))
	var m0: int = gs.money
	var rv_err: String = MES.fulfill_rival(first_rv)
	check(rv_err == "" and gs.money > m0 and gs.rival_state["contracts"][first_rv]["done"], "라이벌 상단(%s) 납품 보상 지급" % c0["name"])

	# 5. 노상 돌발 이벤트 + 튜토리얼 억제
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	gs.tutorial_step = 3
	var blocked_rev: Dictionary = RES.try_road_event("road", "ND_17_TOWN_JOCHEON", false)
	check(blocked_rev.is_empty(), "튜토리얼 중 노상 돌발 이벤트 자동 억제")
	gs.tutorial_step = 11
	var forced_rev: Dictionary = RES.try_road_event("road", "ND_17_TOWN_JOCHEON", true)
	check(not forced_rev.is_empty() and (gs.dialogue_queue.size() == 1 or main.dlg != null), "노상 돌발 이벤트 트리거 → 대화 대기열 등록(%s)" % forced_rev.get("id", ""))
	gs.dialogue_queue.clear()
	if main.dlg != null:
		main.dlg.queue_free()
		main.dlg = null

	# 6. 동료 명소/야영 한마디 + 중복 방지 + 친밀도 상승
	CS.add_companion("cp_c08", false)
	gs.current_region = "MAP_17"
	gs.current_node = "ND_17_TOWN_DAEJEONGHYEON"
	var b0: int = CS.bond_of("cp_c08")
	var bn1: Dictionary = RES.check_banter("arrive", "ND_17_TOWN_DAEJEONGHYEON")
	var bn2: Dictionary = RES.check_banter("arrive", "ND_17_TOWN_DAEJEONGHYEON")
	check(bn1.get("id", "") == "bn_chusa_daejeong" and bn2.is_empty() and CS.bond_of("cp_c08") > b0, "동료 명소 한마디(김정희 대정현) · 중복 방지 · 친밀도 %d→%d" % [b0, CS.bond_of("cp_c08")])

	# 7. 행단 5직책 + 적합 배율 + 친밀도 배율 + 시스템 반영
	CS.add_companion("cp_bobusang", false)
	CS.add_companion("cp_heojun", false)
	var cap0: float = gs.carry_capacity()
	var spd0: float = SS.speed_now("road")
	check(CS.assign_post("guide", "cp_c08") == "" and CS.assign_post("steward", "cp_bobusang") == "" and CS.assign_post("medic", "cp_heojun") == "", "행단 직책 3종 배치 성공")
	check(CS.post_match("cp_c08", "guide") and CS.post_match("cp_bobusang", "steward") and CS.post_match("cp_heojun", "medic"), "적합 직책 자동 판정")
	check(gs.carry_capacity() > cap0 and SS.speed_now("road") > spd0, "직책 효과 반영 (짐무게 %.1f→%.1f · 속도 %.1f→%.1f)" % [cap0, gs.carry_capacity(), spd0, SS.speed_now("road")])
	var sb_before: float = CS.post_bonus("carry_bonus")
	CS.add_bond("cp_bobusang", 90, "시험")
	check(CS.post_bonus("carry_bonus") > sb_before, "친밀도 90 달성 시 직책 효과 배율 상승 (%.1f→%.1f)" % [sb_before, CS.post_bonus("carry_bonus")])

	# 8. 장마/홍수 나루 통제 훅
	gs.weather = "clear"
	check(not TrS.is_flood_active() and TrS.flood_block_reason("ND_02_TOWN_NORYANGJIN") == "", "맑은 날 나루 통행 가능")
	gs.weather = "storm"
	check(TrS.is_flood_active() and TrS.flood_block_reason("ND_02_TOWN_NORYANGJIN") != "", "폭풍우 시 나루 통제 작동")

	print("[PHASE2] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
