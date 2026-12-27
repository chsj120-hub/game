extends "res://tests/tutorial_bot.gd"
## 30분 체험(제주 조천)을 시작 화면의 단추부터 끝맺음 장면까지 실제 화면 단추로 따라간다.
## 확인: 안내 8단계 · 다른 이야기가 끼어들지 않음 · 저장이 섞이지 않음 · 두 번째 사람도 안내를 처음부터 들음

const JOCHEON := "ND_17_TOWN_JOCHEON"
const JEJUMOK := "ND_17_CITY_JEJUMOKJEJUEUPSEONG"
var passed := 0
var bad := 0
var walked := 0.0  ## 걸은 시간(초, 빨리 감기 전 기준)


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		bad += 1
		print("  ✗ FAIL: ", what)


func _run() -> void:
	await frames(5)
	gs = root.get_node("/root/GameState")
	var st = root.get_node("/root/Settings")
	var DM = load("res://scripts/systems/DemoMode.gd")
	var SV = load("res://scripts/systems/SaveSystem.gd")
	var TU = load("res://scripts/systems/TutorialSystem.gd")
	seen_before = Dictionary(st.get_value("tutorial_seen")).duplicate()
	var tut_before: bool = bool(st.get_value("tutorial"))
	st.set_value("tutorial", false)  # 앞사람이 안내를 꺼 두었어도 체험에서는 나온다
	var seen_all: Dictionary = seen_before.duplicate()
	for s in TU.steps("tut_demo"):
		seen_all[String(s["id"])] = true
	st.set_value("tutorial_seen", seen_all)

	if not main.title_view.visible:
		main._title_screen()
		await frames(3)
	var btn := find_button("30분 체험", main.title_view)
	check(btn != null, "시작 화면에 [30분 체험]이 있다")
	if btn == null:
		return _finish(st, tut_before)
	btn.pressed.emit()
	await frames(5)
	check(DM.on() and gs.current_node == JOCHEON and gs.tutorial_id == "tut_demo" and step_no() == 1, "조천에서 체험이 시작된다")
	check(SV.save_path() != gs.SAVE_PATH, "체험 저장은 여정 저장과 다른 파일이다")
	check(gs.equipped.get("weapon", "") == "eq_w2_brass_flail" if "equipped" in gs else true, "무기를 갖추고 시작한다")
	await clear_dialogue()
	await frames(5)
	await clear_dialogue()
	check(main.tut_panel.visible and "연북정" in main.tut_title.text and not main.tut_pointer.keys.is_empty(), "여는 이야기 뒤에 첫 안내가 저절로 뜬다(설정에서 안내를 껐어도)")

	check(find_button("튜토리얼 끄기") == null and find_button("확인 · 닫기", main.tut_panel) == null, "체험에서는 안내를 끌 수 없다")
	# 싸움에 져도 잃는 것 없이 다시 한다
	var cash: int = gs.money
	gs.hp = 1.0
	load("res://scripts/ui/menus/BattleFlow.gd")._on_battle_finished(main, "defeat", {"money": 0, "reputation": 0, "drops": [], "killed": []})
	await frames(3)
	await clear_dialogue()
	check(gs.hp >= gs.hp_max() and gs.money == cash and gs.current_node == JOCHEON, "져도 체력과 돈을 잃지 않는다")

	# 1. 연북정
	await visit("연북정")
	if not await step(1, "연북정 답사"): return _finish(st, tut_before)
	# 2. 미역
	await buy("제주 미역", 10)
	if not await step(2, "미역 사기"): return _finish(st, tut_before)
	var money: int = gs.money
	# 3. 제주목
	await walk(JEJUMOK)
	if not await step(3, "제주목 도착"): return _finish(st, tut_before)
	# 4. 급한 주문
	main._open_facility("gaekju")
	await frames(3)
	await press("상단 계약")
	await press("급한 주문")
	await frames(3)
	check(gs.money > money + 300, "미역을 비싸게 넘긴다 (%d → %d)" % [money, gs.money])
	if not await step(4, "급한 주문"): return _finish(st, tut_before)
	# 5. 관덕정: 한 번 틀려도 바로 다시 한다
	check(gs.events_state.get("ev_her_n014", {}).is_empty(), "이야기는 관덕정 뒤에 열린다")
	await visit("관덕정")
	check(not gs.heritage_state.has("her_n003") and not gs.investigate_retry.has("her_n003"), "문답에 실패해도 기다리지 않는다")
	await visit("관덕정")
	if not await step(5, "관덕정 문답"): return _finish(st, tut_before)
	# 6. 조천으로
	await walk(JOCHEON)
	if not await step(6, "조천으로 돌아오기"): return _finish(st, tut_before)
	check(String(gs.events_state.get("ev_her_n014", {}).get("status", "")) == "active", "조천에서 선비 이야기가 열린다")
	# 7~8. 선비 이야기와 싸움, 편지
	for i in 24:  # 한 번에 이기면 9바퀴, 싸움에 질 때마다 두 바퀴씩 더 든다(져도 바로 다시 할 수 있다)
		if String(gs.events_state.get("ev_her_n014", {}).get("status", "")) == "done":
			break
		await story()
	check(String(gs.events_state.get("ev_her_n014", {}).get("status", "")) == "done", "선비 이야기가 끝난다")
	check(int(gs.counters.get("battle_win", 0)) == 1, "싸움은 이야기 속 한 번뿐이다 (%d)" % int(gs.counters.get("battle_win", 0)))
	var others: Array = gs.events_state.keys().filter(func(k): return k != "ev_her_n014")
	check(others.is_empty(), "다른 이야기는 열리지 않는다 %s" % str(others))
	# 끝맺음
	main._close_menu()
	for i in 60:
		if main.dlg == null and gs.flags.has("demo_end") and gs.dialogue_queue.is_empty():
			break
		await clear_dialogue()
		await frames(2)
	check(gs.flags.has("demo_end") or main.title_active, "끝맺음 장면이 나온다")
	await frames(10)
	check(main.title_active and not DM.on(), "끝나면 처음 화면으로 돌아가고 체험이 꺼진다")

	# 두 번째 사람
	btn = find_button("30분 체험", main.title_view)
	if btn != null:
		btn.pressed.emit()
	await frames(5)
	check(DM.on() and step_no() == 1 and gs.heritage_state.is_empty() and not TU.seen(TU.current()) and not gs.flags.has("demo_end"), "두 번째 사람도 처음부터 안내를 듣는다")
	print("걸은 시간(빨리 감기 전) %.0f초" % walked)
	_finish(st, tut_before)


func _first_choice(d: Node) -> Button:
	var home := _find_button(d, "처음 화면으로")
	return home if home != null else super(d)


func step(n: int, what: String) -> bool:
	main._close_menu()
	var ok := await expect_step(n, what)
	check(ok, "%d단계 %s" % [n, what])
	if ok and n < 8:
		main._refresh_tutorial()
		await arrow("%d단계 시작" % (n + 1))
	return ok


func walk(node: String) -> void:
	main._close_menu()
	var t0: float = gs.minutes
	var tick := Time.get_ticks_msec()
	await travel_to(node)
	walked += (Time.get_ticks_msec() - tick) / 1000.0 * 20.0
	check(gs.current_node == node, "%s 에 닿는다" % node)
	say("  · 걸린 게임 시간 %.0f분" % (gs.minutes - t0))


func buy(name: String, n: int) -> void:
	main._close_menu()
	var FS = load("res://scripts/systems/FacilitySystem.gd")
	for f in FS.facilities_here():
		main._open_facility(String(f))
		await frames(3)
		if find_button("물건 사기", main.menu_list) == null:
			continue
		await press("물건 사기")
		check(main.grid_modal.qty == n and gs.item_display_name(main.grid_modal.sel) == name, "가게를 열면 %s %d개가 골라져 있다" % [name, n])
		await press("거래창에 담기")
		await press("결제하기")
		main._close_all_modals()
		return


func visit(name: String) -> void:
	main._close_menu()
	here_list()
	await frames(3)
	await press(name)
	await frames(4)
	await win_minigame()
	await clear_dialogue()


## 미니게임이 떠 있으면 이긴 것으로 끝낸다(문제 풀이는 heritage_link_test 가 따로 본다)
## 처음 만난 놀이는 한 번 져 본다: 기다림 없이 다시 할 수 있어야 한다
var lost := {}
func win_minigame() -> bool:
	if main.mg_host.get_child_count() == 0:
		return false
	var mg = main.mg_host.get_child(0)
	var id: String = mg.get_script().resource_path.get_file()
	var ok := lost.has(id)
	lost[id] = true
	say("  · 미니게임 %s: %s" % ["통과" if ok else "실패", id])
	mg._end(ok)
	await create_timer(1.5).timeout
	return true


## 안내 화살표가 지금 화면의 단추를 가리키는가
func arrow(where: String) -> void:
	await frames(3)
	var hit = null
	for k in main.tut_pointer.keys:
		hit = main.tut_pointer._find(String(k))
		if hit != null:
			break
	check(hit != null, "화살표가 갈 곳을 가리킨다: %s (%s)" % [where, str(main.tut_pointer.keys)])


func press(sub: String) -> bool:
	if sub in ["외곽 통과", "거점 진입"]:
		main._refresh_tutorial()
		await clear_dialogue()
		main._refresh_tutorial()
		await arrow("%s 의 [%s]" % [gs.current_node, sub])
		var b := find_button(sub)
		check(b != null, "안내 뒤에도 [%s] 창이 남아 있다" % sub)
	return await super(sub)


func story() -> void:
	await clear_dialogue()
	if main.in_battle:
		await battle()
		return
	if await win_minigame():
		return
	main._close_menu()
	here_list()
	await frames(3)
	var b := find_button("사흘째 북쪽")
	say("  이야기 단추: %s" % ("없음 — " + menu_dump() if b == null else b.text.left(60)))
	if b != null:
		b.pressed.emit()
	await frames(5)


func _finish(st, tut_before: bool) -> void:
	st.set_value("tutorial_seen", seen_before)
	st.set_value("tutorial", tut_before)
	print("PASS %d / FAIL %d" % [passed, bad])
	quit(1 if bad else 0)
