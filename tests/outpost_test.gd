extends SceneTree
## 거점 파견소·병영 합동 수련 검증: 거점 삼기 → 건설 → 파견(편지 요금) → 기간 묶임 → 복귀 정산 → 병영 파티 편성 → 합동 수련 단계

var main: Control
var fail := false
var OS_
var FS_
var CS_
var TS_


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[OUTPOST] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _find(fac: String, skip := "") -> String:
	for reg in ["MAP_02", "MAP_03", "MAP_07", "MAP_09", "MAP_10", "MAP_04", "MAP_08"]:
		for nd in root.get_node("/root/DataDB").nodes_in(reg):
			if fac in nd.get("facilities", []) and String(nd["id"]) != skip:
				return String(nd["id"])
	return ""


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	OS_ = load("res://scripts/systems/OutpostSystem.gd")
	FS_ = load("res://scripts/systems/FacilitySystem.gd")
	CS_ = load("res://scripts/systems/CompanionSystem.gd")
	TS_ = load("res://scripts/systems/TradeSystem.gd")
	main._new_game("cls_merchant")
	await create_timer(0.3).timeout
	check(gs.home_node == "", "처음에는 거점이 없다(1장 뒤 메인 퀘스트로 세움)")
	var home := _find("gaekju")
	var drill := _find("drill")
	check(home != "" and drill != "", "객주·병영 노드 존재")
	gs.money = 100000
	# 1장 끝: 거점 건물 개설(효과 homestead)
	gs.scenario_id = "sc_jeju_mandeok"  # 거점은 주인공 본편에서만 세운다
	load("res://scripts/systems/DialogueSystem.gd").apply_effects({"homestead": true})
	check(gs.home_node == "ND_17_TOWN_JOCHEON" and OS_.lv() == 1 and bool(gs.flags.get("homestead_open", false)), "homestead 효과: 상인 거점 조천·파견소 Lv.1")
	gs.current_node = "ND_17_TOWN_JOCHEON"
	check("homestead" in FS_.facilities_here() and FS_.facilities_here()[0] == "homestead", "거점 건물 시설이 조천 목록에 생김")
	# 건물 단계별 편의(대장간·병영)와 성장 연출 표시
	var acts1: Array = FS_.actions("homestead").map(func(a): return String(a["id"]))
	check(not ("upgrade" in acts1) and not ("drill_joint" in acts1), "1단계(초가)에는 화로·연무장 편의가 없다")
	gs.outpost_lv = 3
	var acts2: Array = FS_.actions("homestead").map(func(a): return String(a["id"]))
	check("upgrade" in acts2 and "drill_joint" in acts2 and "sell" in acts2 and not ("market_buy" in acts2), "2단계(기와집): 판매·강화·합동 수련")
	check(load("res://scripts/systems/CraftingSystem.gd").max_upgrade_here() >= 2, "거점 화로 강화 한도 ≥ 2")
	gs.outpost_lv = 5
	var acts3: Array = FS_.actions("homestead").map(func(a): return String(a["id"]))
	check("market_buy" in acts3 and "drill" in acts3, "3단계(큰 건물): 구매·병영 수련")
	gs.outpost_lv = 1
	gs.flags["homestead_grow"] = {"from": 1, "to": 2}
	check(OS_.take_growth() == [1, 2] and OS_.take_growth().is_empty(), "성장 연출 표시는 한 번만 나온다")
	check(OS_.stage_name(2) != "" and OS_.stage_unlocks(3) != "", "단계 이름·해금 설명")
	check(OS_.stash_put("itm_test_none", 1) != "", "없는 물건은 맡길 수 없음")
	var some_id := ""
	for k in gs.inventory.keys():
		if OS_.stashable(String(k)) > 0:
			some_id = String(k)
			break
	if some_id != "":
		var q0: int = int(gs.inventory[some_id])
		check(OS_.stash_put(some_id, 1) == "" and int(gs.stash.get(some_id, 0)) == 1, "보관함에 맡기기")
		check(OS_.stash_take(some_id, 1) == "" and int(gs.inventory.get(some_id, 0)) == q0, "보관함에서 꺼내기")
	var q: Dictionary = OS_.return_quote()
	check(String(q["err"]) != "", "거점에 이미 있으면 귀환 불가: " + String(q["err"]))
	# 귀환은 역참·나루터에서만: 둘 다 없는 고을에서는 막히고, 역참에서는 목록 항목이 보인다
	var plain := ""
	var station := ""
	var dbn = root.get_node("/root/DataDB")
	for nd in dbn.nodes():
		var fl: Array = nd.get("facilities", [])
		if plain == "" and not ("yeokcham" in fl) and not ("ferry" in fl) and String(nd["id"]) != gs.home_node:
			plain = String(nd["id"])
		if station == "" and "yeokcham" in fl and String(nd["id"]) != gs.home_node:
			station = String(nd["id"])
	gs.current_node = plain
	check(String(OS_.return_quote()["err"]).find("역참") >= 0, "역참·나루터가 없는 곳에서는 귀환 불가")
	gs.current_node = station
	check(String(OS_.return_quote()["err"]) == "" or String(OS_.return_quote()["err"]).find("풍랑") >= 0 or String(OS_.return_quote()["err"]).find("길을") >= 0, "역참에서는 귀환 견적이 나온다")
	gs.current_node = gs.home_node
	gs.current_node = gs.home_node
	# 개체 장비를 맡겼다 꺼내도 강화·접두 기록이 남는다
	gs.inventory["eq_test#9"] = 1
	gs.item_upgrades["eq_test#9"] = 3
	check(OS_.stash_put("eq_test#9", 1) == "" and int(gs.item_upgrades.get("eq_test#9", 0)) == 3 and OS_.stash_take("eq_test#9", 1) == "" and int(gs.item_upgrades.get("eq_test#9", 0)) == 3, "보관함: 개체 장비 강화 기록 유지")
	gs.inventory.erase("eq_test#9")
	gs.item_upgrades.erase("eq_test#9")
	gs.stash.erase("eq_test#9")
	# 상하는 음식은 맡긴 날수만큼 신선도가 준다
	var perish := ""
	for it in root.get_node("/root/DataDB").table("04_food_staples.json", "foods"):
		if bool(it.get("perishable", false)):
			perish = String(it["id"])
			break
	if perish != "":
			gs.add_item(perish, 2)
			gs.freshness[perish] = 80.0
			check(OS_.stash_put(perish, 2) == "" and gs.count(perish) == 0 and absf(OS_.stash_freshness(perish) - 80.0) < 0.1, "보관함: 상하는 음식 신선도 보관")
			gs.minutes += 24 * 60 * 3
			check(OS_.stash_freshness(perish) < 70.0, "보관함: 3일 뒤 신선도 감소(%.0f)" % OS_.stash_freshness(perish))
			gs.minutes += 24 * 60 * 40
			OS_.stash_age()
			check(not gs.stash.has(perish), "보관함: 오래 두면 상해서 사라짐")
	# 본편이 아닌 시나리오에서는 거점을 세울 수 없다
	var keep_home: String = gs.home_node
	gs.home_node = ""
	gs.scenario_id = "sc_other_test"
	check(OS_.open_home() != "" and gs.home_node == "", "주인공 본편이 아니면 거점을 세울 수 없음")
	gs.scenario_id = "sc_jeju_mandeok"
	gs.home_node = keep_home
	# 여정 마감은 거점 건물에서만
	gs.flags["ch6_completed"] = true
	gs.ending_seen = true
	check(load("res://scripts/systems/NewGamePlusSystem.gd").can_retire_here() == "", "여정 마감: 거점 건물에서 가능")
	gs.current_node = home
	check(load("res://scripts/systems/NewGamePlusSystem.gd").can_retire_here() != "", "여정 마감: 다른 고을(대도시 포함)에서는 불가")
	gs.flags.erase("ch6_completed")
	gs.ending_seen = false
	gs.outpost_lv = 0
	gs.flags.erase("homestead_open")
	gs.home_node = home  # (이하 파견 검증용으로 거점을 객주 고을로 직접 둔다)
	check(OS_.upgrade() == "" and OS_.lv() == 1, "파견소 Lv.1 건설")
	# 동료 2명을 막사에
	gs.companions = {"cp_a": {"star": 1, "dupes": 0, "captured": false, "tier": 2, "bond": 0}, "cp_b": {"star": 1, "dupes": 0, "captured": false, "tier": 2, "bond": 0}}
	gs.party = []
	gs.barracks = ["cp_a", "cp_b"]
	check(OS_.send("cp_a", "bobusang", 7) != "", "Lv.1 에서는 보부상 불가")
	var m0: int = gs.money
	check(OS_.send("cp_a", "seodang", 7) == "", "서당 훈도 7일 파견(거점)")
	check(m0 - gs.money == OS_.quote("seodang", 7)["fee"], "거점 파견은 편지 요금 없음")
	check(OS_.send("cp_b", "seodang", 7) != "", "정원 1명 초과 거절")
	check(CS_.to_party("cp_a") != "", "파견 중에는 동행 불가")
	# 거점 밖: 편지 요금
	gs.current_node = drill
	check(OS_.quote("seodang", 7)["letter"] > 0, "거점 밖 편지 요금 부과")
	# 병영에서 파티 편성
	check(CS_.to_party("cp_b") == "", "병영에서 파티 편성 가능")
	# 복귀 정산
	var xp0: int = int(gs.knowledge_xp.get("yu", 0))
	gs.minutes += 7 * 1440
	OS_.settle_due()
	check(not gs.dispatch.has("cp_a"), "7일 뒤 복귀")
	check(int(gs.companions["cp_a"].get("bond", 0)) > 0, "복귀 시 친밀도 상승")
	check(int(gs.knowledge_xp.get("yu", 0)) > xp0 or int(gs.knowledge.get("yu", 0)) > 0, "복귀 경험치 정산")
	# 합동 수련
	var st0: int = FS_.joint_stage()
	var bond0: int = int(gs.companions["cp_b"].get("bond", 0))
	check(FS_.drill_joint() == "", "병영 합동 수련")
	check(int(gs.companions["cp_b"].get("bond", 0)) > bond0, "동행 동료 친밀도 상승")
	check(FS_.drill_joint() != "", "합동 수련은 일 1회")
	check(st0 == 0, "합동 수련 첫 단계는 기초")
	# 발전 지원: 거점 발전 지원 파견 → 다음 단계 비용·명성 요건 감소
	gs.current_node = home
	gs.barracks = ["cp_a", "cp_b"]
	gs.party = []
	gs.dispatch = {}
	gs.town_dev.erase(home)
	check(OS_.upgrade() != "" and OS_.lv() == 1, "거점 발전도가 모자라면 확장 불가")
	gs.town_dev[home] = 1
	check(OS_.upgrade() == "" and OS_.lv() == 2, "파견소 Lv.2 확장")
	gs.town_dev.erase(home)
	check(OS_.send("cp_a", "city_aid", 7) == "", "이 도시 발전 지원 파견(Lv.2)")
	check(OS_.send("cp_b", "home_aid", 7) != "", "정원 초과 거절(Lv.2 정원 1)")
	var base_cost: int = TS_.dev_cost(home, 0)
	gs.minutes += 7 * 1440
	OS_.settle_due()
	var aid: float = TS_.dev_aid_of(home)
	check(aid > 0.0 and aid <= OS_.AID_CAP, "발전 지원 누적(상한 이내)")
	check(TS_.dev_cost(home, 0) < base_cost, "발전기금 비용 감소")
	var pv = root.get_node("/root/Balance").province_of_node(home)
	gs.province_rep[pv["id"]] = 99999
	var m1: int = gs.money
	check(TS_.invest_town(), "발전기금 투자 성공")
	check(m1 - gs.money == int(round(float(root.get_node("/root/Balance").town_dev_cost(0)) * (1.0 - aid))), "지원이 반영된 금액 지불")
	check(not gs.dev_aid.has(home), "투자 후 지원 초기화")
	# 도시별 전용 의뢰: 거점의 것만 열린다
	for h in ["ND_17_TOWN_JOCHEON", "ND_09_TOWN_YEONGCHEON", "ND_02_TOWN_JINWIHYEONCHISOPYEONGTAEK", "ND_09_CITY_GYEONGJUBU", "ND_02_CITY_SUWONHWASEONG"]:
		check(not OS_.city_job(h).is_empty(), "시작 거점 전용 의뢰 존재 " + h)
	gs.home_node = "ND_17_TOWN_JOCHEON"
	gs.current_node = gs.home_node
	gs.barracks = ["cp_a"]
	gs.party = []
	gs.dispatch = {}
	var job: Dictionary = OS_.city_job(gs.home_node)
	check(String(job["id"]) in OS_.open_ids(), "거점 전용 의뢰가 목록에 열림")
	check(not (String(OS_.city_job("ND_09_CITY_GYEONGJUBU")["id"]) in OS_.open_ids()), "다른 도시 의뢰는 안 열림")
	var have0: int = int(gs.inventory.get(job["reward_items"][0], 0))
	check(OS_.send("cp_a", String(job["id"]), 7) == "", "전용 의뢰 파견")
	gs.minutes += 7 * 1440
	OS_.settle_due()
	check(int(gs.inventory.get(job["reward_items"][0], 0)) > have0, "전용 의뢰 물자 정산")
	gs.home_node = home
	# 무역 의뢰 대사 재생, 나눈 화면의 함수 참조가 Callable 인지
	var tq: Dictionary = root.get_node("/root/DataDB").table("03_specialties.json", "trade_quests")[0].duplicate(true)
	tq["accept"] = [{"who": "hero", "text": "시험"}]
	gs.current_node = String(tq["from"])
	gs.trade_cargo.erase(tq["id"])
	var asked := [0]  # 화면이 대기열에서 바로 꺼내 가므로 요청 신호를 센다
	var count_req := func(): asked[0] += 1
	gs.dialogue_requested.connect(count_req)
	check(TS_.accept_trade(tq) and asked[0] == 1, "무역 의뢰 수락 대사 재생")
	gs.dialogue_requested.disconnect(count_req)
	gs.trade_cargo.erase(tq["id"])
	gs.dialogue_queue.clear()
	var untyped = main
	check(untyped._open_ledger is Callable and untyped._open_party is Callable, "메뉴 콜백 참조")
	# 저장 직렬화
	var d: Dictionary = gs.serialize_state()
	check(String(d.get("home_node", "")) == home and int(d.get("outpost_lv", 0)) == 2, "세이브에 거점·파견소 포함")
	print("[OUTPOST] ", "FAIL" if fail else "PASS")
	quit(1 if fail else 0)
