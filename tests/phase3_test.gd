extends SceneTree
## Phase 3 통합 회귀 검사:
## 1) ComfyUI 신규 시설 배경 6종 + 타이틀 배경 + UI 아이콘 8종 로드
## 2) TitleView 열림/닫힘 & 시나리오·직업 버튼 확인
## 3) ToastOverlay · DiscoveryCardModal (3택 보상 카드)
## 4) GridInventoryModal (상점·매각·배낭 격자 + 필터·수량)
## 5) TradeLedgerModal (4탭 · 라이벌 상단 납품)
## 6) ExpeditionModal (행단 5직책 배치/해제 · 파티 · 막사)
## 7) CodexQuestModal (도감 · 퀘스트 · 지도 추적 핀) & MapModal 필터

var main: Control
var gs
var db
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE3] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	var AssetsNode = root.get_node("/root/Assets")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. ComfyUI 생성 에셋 15종 로드
	var bgs := ["gwana", "bookstore", "forge", "yakbang", "temple", "yeokcham"]
	var bg_ok := 0
	for b in bgs:
		if AssetsNode.tex("res://assets/scenes/facility/%s.png" % b) != null:
			bg_ok += 1
	var title_ok: bool = AssetsNode.tex("res://assets/scenes/title_bg.png") != null
	var icons := ["ledger", "expedition", "bag", "codex", "quest", "craft", "map", "compass"]
	var ic_ok := 0
	for ic in icons:
		if AssetsNode.ui_icon(ic) != null:
			ic_ok += 1
	check(bg_ok == 6 and title_ok and ic_ok == 8, "신규 에셋 로드 (시설 %d/6 · 타이틀 %s · 아이콘 %d/8)" % [bg_ok, str(title_ok), ic_ok])

	# 2. TitleView 확인 + 새 게임 시작 후 닫힘
	check(main.title_active and main.title_view.visible, "타이틀 화면(TitleView) 표시")
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	main._close_menu()
	await process_frame
	check(not main.title_active and not main.title_view.visible, "새 게임 후 TitleView 숨김")

	# 3. ToastOverlay + DiscoveryCardModal
	main.toast_overlay.show_toast("유산 발견 시험", "gold")
	check(main.toast_overlay.last_toast == "유산 발견 시험", "ToastOverlay 알림 기록")
	gs.current_region = "MAP_17"
	gs.current_node = "ND_17_CITY_JEJUMOKJEJUEUPSEONG"
	gs.inside_node = true
	var her_id := "her_n001"
	for h in db.heritages_at(gs.current_node):
		her_id = String(h["id"])
		break
	var HS = load("res://scripts/systems/HeritageSystem.gd")
	if HS.lore_lock(her_id) != "":  # 유산에 이야기가 붙어 있으면 마친 것으로 두고 답사 흐름만 본다
		gs.events_state["ev_" + her_id] = {"status": "done"}
	HS.visit(her_id, true)
	main._heritage_found(her_id)
	await process_frame
	var reward := String(db.get_row(her_id).get("reward", ""))
	check(not main.discovery_modal.visible and not main.grid_modal.visible and gs.count(reward) > 0, "발견 시 창 없이 유물 획득")
	gs.rank = 5
	main._open_pending("gwana")
	await process_frame
	check(main.grid_modal.visible and main.grid_modal.mode == "relic" and main.grid_modal.grid.get_child_count() > 0, "관아 유물 봉납 화면")
	for c in main.grid_modal.detail.get_children():
		if c is Button and c.text == "봉납하기":
			c.pressed.emit()
	await process_frame
	check(gs.heritage_state.get(her_id, "") == "donate", "유물 봉납 반영")
	main.grid_modal.close()
	gs.rank = 1

	# 4. GridInventoryModal (상점/매각/배낭)
	gs.money = 5000
	main._open_shop()
	await process_frame
	check(main.grid_modal.visible and main.grid_modal.grid.get_child_count() > 0, "GridInventoryModal 상점 격자 표시 (%d칸)" % main.grid_modal.grid.get_child_count())
	main._open_bag()
	await process_frame
	check(main.grid_modal.visible and main.grid_modal.mode == "bag", "GridInventoryModal 배낭 격자 전환")
	main.grid_modal.close()

	# 5. TradeLedgerModal (4탭)
	main._open_ledger()
	await process_frame
	check(main.ledger_modal.visible, "TradeLedgerModal 열림")
	for t in 2:
		main.ledger_modal._set_tab(t)
	check(main.ledger_modal.list_box.get_child_count() > 0, "TradeLedgerModal 2탭 순회 정상")
	main.ledger_modal.close()

	# 6. 동료창(정보) / 막사창(편성) 분리
	var CS = load("res://scripts/systems/CompanionSystem.gd")
	CS.add_companion("cp_c08", false)
	gs.party = ["cp_c08"]
	main._open_party()
	await process_frame
	check(main.expedition_modal.visible and main.expedition_modal.mode == "info" and main.expedition_modal.party_box.get_child_count() == 1, "동료창: 동행 동료 정보 표시")
	check(main.expedition_modal.find_children("*", "Button", true, false).filter(func(b): return b.text == "막사로").is_empty(), "동료창에는 편성(막사로) 버튼이 없음")
	main.expedition_modal.close()
	gs.current_node = "ND_17_CITY_JEJUMOKJEJUEUPSEONG"
	main._open_barracks()
	await process_frame
	check(main.barracks_modal.visible and main.barracks_modal.mode == "barracks" and not main.expedition_modal.visible, "막사창: 객주·주막 거점에서 열림")
	check(not main.barracks_modal.find_children("*", "Button", true, false).filter(func(b): return b.text == "막사로").is_empty(), "막사창에는 편성(막사로) 버튼이 있음")
	main.barracks_modal.close()
	gs.current_node = "ND_17_WILD_NONE"
	main._open_barracks()
	check(not main.barracks_modal.visible, "막사 없는 곳에서는 막사창이 안 열림")

	# 7. CodexQuestModal + MapModal 추적 핀 & 필터
	main._open_codex()
	await process_frame
	check(main.codex_quest_modal.visible and main.codex_quest_modal.mode == "codex", "CodexQuestModal 도감 열림")
	main._open_quests()
	await process_frame
	check(main.journal_modal.visible and not main.codex_quest_modal.visible, "여정 저널 열림")
	main.journal_modal.open_board_requested.emit()
	await process_frame
	check(main.codex_quest_modal.visible and main.codex_quest_modal.mode == "quest" and not main.journal_modal.visible, "저널의 [수락할 수 있는 의뢰 보기] → 퀘스트 장부 열림")
	main.codex_quest_modal.close()

	main.map_modal._cycle_filter()
	check(main.map_modal.filter_mode == "heritage", "MapModal 필터 순환(heritage)")
	main.map_modal.focus_node("ND_02_CITY_HANYANGGYEONGJO")
	check(main.map_modal.visible and main.map_modal.region_view == "MAP_02" and main.map_modal.dest == "ND_02_CITY_HANYANGGYEONGJO", "MapModal 추적 핀 focus_node 작동")
	main.map_modal.close()

	print("[PHASE3] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
