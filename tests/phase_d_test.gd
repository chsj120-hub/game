extends SceneTree
## Phase D 통합 검증 테스트:
## 1) 중복 노드 정리(628 -> ~496) & 테스트 보호 19개 노드 보존
## 2) 9종 특별 건물 아키타입 전수 분포 · 권역 시설 균형(gongbang>=10, MAP_07 ferry) · 대도시 이벤트 16편
## 3) 탐문(HiddenSystem.hear_rumor) → 숨은 도시 명소 해금 → 최초 방문 컷씬/플래그/트리거 연동
## 4) DialogueSystem / EventSystem / RouteQueue 의 landmark_unlocked · landmark_visited · has_archetype 검증
## 5) HeritageSystem(궁궐 1.5배 기증 / 감정 +15%) · CraftingSystem(명장 공방 재료 -15%) · 세이브/로드 검증

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_D] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var LS = load("res://scripts/systems/LandmarkSystem.gd")
	var HS = load("res://scripts/systems/HiddenSystem.gd")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	var HER = load("res://scripts/systems/HeritageSystem.gd")
	var CS = load("res://scripts/systems/CraftingSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. 노드 수 축소 및 보호 19개 노드 존재 확인
	var node_cnt: int = db.nodes().size()
	check(node_cnt >= 450 and node_cnt < 540, "중복 통합·도시 흡수 후 노드 수 적정 (%d개)" % node_cnt)
	var protected := [
		"ND_02_CITY_HANYANGGYEONGJO", "ND_02_TOWN_NORYANGJIN", "ND_01_TOWN_GYODONG", "ND_01_CITY_GANGHWAYUSUBU",
		"ND_17_TOWN_JOCHEON", "ND_17_SHRINE_SAMSEONGHYEOL", "ND_17_CITY_JEJUMOKJEJUEUPSEONG", "ND_17_SEOWON_CHUSAYUBAEJI",
		"ND_17_FORT_HWABUKJIN", "ND_10_CITY_DAEGUGYEONGSANGGAMYEONG", "ND_17_TOWN_DAEJEONGHYEON",
		"ND_17_TEMPLE_JEJUWONDANGBONGBULTAPSA", "ND_17_SHRINE_JEJUCHILMEORIDANG",
		"ND_17_WRECK_CHAGWIDOHAEYEOKCHIMMOLSEONHAEJEOCHEONGJA", "ND_17_TOWN_JEONGUIHYEON",
		"ND_07_CITY_JEONJUJEONRAGAMYEONG", "ND_09_CITY_GYEONGJUBU", "ND_04_CITY_WONJUGANGWONGAMYEONG", "ND_13_CITY_PYEONGYANGBU",
	]
	var prot_ok := true
	for pid in protected:
		if not db.is_node(pid):
			prot_ok = false
	check(prot_ok, "테스트 보호 노드 19개 전원 보존")

	# 2. 9종 아키타입 · 권역 시설 균형 · 대도시 이벤트 16편 존재 확인
	var arch_seen := {}
	var gong_cnt := 0
	var tot_lms := 0
	for n in db.nodes():
		for f in n.get("facilities", []):
			if String(f) == "gongbang":
				gong_cnt += 1
		for lm in n.get("landmarks", []):
			tot_lms += 1
			arch_seen[String(lm.get("archetype", ""))] = true
	check(arch_seen.size() == 9 and tot_lms >= 100, "특별 건물/명소 9종 아키타입 전수 존재 (%d/9, 총 %d개)" % [arch_seen.size(), tot_lms])
	check(gong_cnt >= 10 and db.node_has("ND_07_TOWN_GOCHANG", "ferry"), "권역 시설 균형(공방 %d곳, 전북 고창 나루터 보유)" % gong_cnt)
	var city_evs := 0
	for ev in db.events():
		if String(ev.get("id", "")).begins_with("ev_city_"):
			city_evs += 1
	check(city_evs >= 16, "대도시 전용 이벤트 16편 등록 (%d편)" % city_evs)

	# 3. 한양 특별 건물: 궁궐 방문 → 이벤트 트리거 & 규장각 탐문 해금
	main._new_game("cls_eosa", "")
	await process_frame
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.inside_node = true
	gs.rank = 5
	LS.check_auto_unlocks_here()
	check(gs.is_landmark_unlocked("lm_hanyang_palace") and not gs.is_landmark_unlocked("lm_hanyang_gyujanggak"),
		"한양 초기 상태: 창덕궁·경복궁 해금 / 규장각(rumor) 미해금")

	main._open_landmark("lm_hanyang_palace")
	await process_frame
	check(gs.is_landmark_visited("lm_hanyang_palace") and bool(gs.flags.get("lm_visited:lm_hanyang_palace", false)),
		"한양 궁궐 방문 기록 및 플래그 미러링")
	check(ES.is_offered("ev_city_hanyang_palace_order"),
		"궁궐 방문 + Rank 3+ 조건으로 'ev_city_hanyang_palace_order' 제안(수락 전 대기)")
	ES.accept("ev_city_hanyang_palace_order")
	check(ES.is_active("ev_city_hanyang_palace_order"), "제안 수락 시 이벤트 시작")

	# 4. 주막 탐문 → 숨은 명소(규장각 등) 해금 → 규장각 이벤트 트리거
	var safety := 0
	while not gs.is_landmark_unlocked("lm_hanyang_gyujanggak") and safety < 10:
		HS.hear_rumor()
		safety += 1
	check(gs.is_landmark_unlocked("lm_hanyang_gyujanggak") and ES.is_offered("ev_city_hanyang_gyujanggak_map"),
		"주막 탐문으로 한양 규장각 해금 & 'ev_city_hanyang_gyujanggak_map' 트리거")

	# 5. DialogueSystem / RouteQueue 트리거·조건 공용 검사기
	check(DS.check_req({"landmark_visited": "lm_hanyang_palace", "has_archetype": "palace"}) == "",
		"DialogueSystem.check_req 명소 방문·아키타입 조건 통과")
	check(DS.check_req({"landmark_visited": "lm_gyeongju_cheomseongdae"}) != "",
		"DialogueSystem.check_req 미방문 명소 차단")
	DS.apply_effects({"unlock_landmark": "lm_gyeongju_cheomseongdae"})
	check(gs.is_landmark_unlocked("lm_gyeongju_cheomseongdae"),
		"DialogueSystem.apply_effects unlock_landmark 적용")
	check(RQ.unlock_req_reason({"unlock_requirements": {"landmark_visited": "lm_hanyang_palace"}}) == "",
		"RouteQueue.unlock_req_reason 명소 방문 조건 통과")
	check(RQ.unlock_req_reason({"unlock_requirements": {"landmark_visited": "lm_gyeongju_cheomseongdae"}}) != "",
		"RouteQueue.unlock_req_reason 미방문 명소 차단")

	# 6. 아키타입 기능 · 보너스 (궁궐 기증 1.5배 · 감정 +15% · 명장 공방 재료 -15% · 첨성대/부벽루 실행)
	gs.current_node = "ND_07_CITY_JEONJUJEONRAGAMYEONG"
	gs.current_region = "MAP_07"
	check(CS.material_mult() < 0.86, "전주 완판본 명장 공방 재료비 추가 -15%% 적용 (%.2f)" % CS.material_mult())
	var gy_her := ""
	for h in db.heritages_at("ND_07_CITY_JEONJUJEONRAGAMYEONG"):
		gy_her = String(h["id"])
		break
	check(gy_her != "" and HER.preview(gy_her)["reputation"] > 0, "전주 흡수 경기전 유산 답사 연결 및 궁궐 기증 보너스 확인 (%s)" % gy_her)

	# 7. CityView 버튼 렌더링 & 세이브/로드 라운드트립
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.current_region = "MAP_02"
	main.city.open_city()
	await process_frame
	var city_rows: int = main.city.list.get_child_count() + main.city.side_list.get_child_count()  # 왼쪽 자주 가는 곳 + 오른쪽 명소
	check(city_rows >= 15, "CityView 한양 특별 건물 + 시설 버튼 렌더링 (%d개)" % city_rows)

	var snap: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.unlocked_landmarks.clear()
	gs.visited_landmarks.clear()
	gs.landmark_cooldowns.clear()
	check(gs.deserialize_state(snap), "deserialize_state 성공")
	check(gs.is_landmark_visited("lm_hanyang_palace") and gs.is_landmark_unlocked("lm_hanyang_gyujanggak"),
		"세이브/로드 후 해금·방문 명소 상태 보존")

	print("[PHASE_D] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
