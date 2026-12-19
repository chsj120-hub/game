extends SceneTree
## 제주 김만덕 튜토리얼 자동 플레이 봇 — 실제 화면의 버튼을 글자로 찾아 눌러 13단계를 진행한다.
## 실행: godot --path . -s tests/tutorial_bot.gd            (창 있음, 화면 확인)
##       godot --headless --path . -s tests/tutorial_bot.gd (빠른 검사)
## 결과: 단계별 로그를 출력하고, 막힌 단계에서 멈추면 exit 1

var main: Control
var gs
var log_lines: Array[String] = []
var failed := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func say(s: String) -> void:
	print("[BOT] ", s)
	log_lines.append(s)


func frames(n: int = 2) -> void:
	for i in n:
		await process_frame


## 화면 어디든(메뉴·대화·튜토리얼 창) 보이는 활성 버튼 중 글자가 들어간 것
func find_button(sub: String, under: Node = null) -> Button:
	var stack: Array = [under if under else root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and n.is_visible_in_tree() and not n.disabled and (n.text.strip_edges() == sub.substr(1) if sub.begins_with("=") else sub in n.text):
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func press(sub: String) -> bool:
	var b := find_button(sub, main.menu_list if main.menu.visible else null)
	if b == null:
		b = find_button(sub)
	if b == null:
		say("  - 버튼 없음: '%s'  (메뉴: %s)" % [sub, menu_dump()])
		return false
	say("  · 누름: " + b.text.left(60))
	b.pressed.emit()
	await frames(3)
	return true


func press_any(subs: Array) -> bool:
	for sub in subs:
		if find_button(sub, main.menu_list) or find_button(sub):
			return await press(sub)
	say("  ✗ 버튼 없음: %s" % str(subs))
	return false


func menu_dump() -> String:
	if not main.menu.visible:
		return "(메뉴 닫힘)"
	var out := [main.menu_title.text]
	for c in main.menu_list.get_children():
		if c is Button:
			out.append(("✕" if c.disabled else "") + c.text.left(40))
	return " | ".join(out)


func step_no() -> int:
	return int(gs.tutorial_step) + 1


## 대화창이 떠 있으면 끝까지 넘김(선택지가 있으면 첫 번째)
func clear_dialogue() -> void:
	for i in 60:
		if main.dlg == null:
			await frames(2)
			if main.dlg == null:
				return
		var d = main.dlg
		if d.has_method("_finish_typing"):
			d._finish_typing()
		var choice := _find_button(d, "맡는다")
		if choice == null:
			choice = _first_choice(d)
		if choice:
			say("  · 선택: " + choice.text.left(50))
			choice.pressed.emit()
		else:
			d._advance()
		await frames(3)


func _find_button(d: Node, key: String) -> Button:
	var stack: Array = [d]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and n.is_visible_in_tree() and not n.disabled and key in n.text:
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func _first_choice(d: Node) -> Button:
	var stack: Array = [d]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and n.is_visible_in_tree() and not n.disabled and not ("건너뛰기" in n.text):
			return n
		for c in n.get_children():
			stack.append(c)
	return null


func travel_to(node_id: String) -> void:
	say("  · 이동: → " + node_id)
	main._start_travel(node_id)
	await frames(2)
	for hop in 12:
		main.traveler.fast_forward = 20.0
		for i in 6000:
			if not main.traveler.moving:
				if main.in_battle:
					await battle()
					continue
				if main.dlg != null:
					await clear_dialogue()
					continue
				break
			await frames(1)
		await frames(3)
		if gs.current_node == node_id:
			break
		if main.menu.visible and find_button("외곽 통과", main.menu_list):
			say("  · 경유지 %s → 외곽 통과" % gs.current_node)
			await press("외곽 통과")
		elif not main.traveler.moving:
			say("  ✗ 이동이 멈춤: %s (메뉴: %s)" % [gs.current_node, menu_dump()])
			main.traveler.resume()
	say("  · 도착 위치: %s" % gs.current_node)
	if main.menu.visible and find_button("거점 진입", main.menu_list):
		await press("거점 진입")
	main._close_menu()


func battle() -> void:
	say("  · 전투 시작 (자동 전투 버튼 사용)")
	for i in 4000:
		if not main.in_battle:
			say("  · 전투 끝 (승리 수 %d)" % int(gs.counters.get("battle_win", 0)))
			return
		if i % 10 == 0:
			for lbl in ["필드로 돌아가기", "다음 웨이브", "건너뛰기", "자동 전투"]:
				var b := find_button(lbl, main.battle)
				if b:
					say("  · 전투 버튼: " + lbl)
					b.pressed.emit()
					break
		await frames(1)
	say("  ✗ 전투가 끝나지 않음")
	failed = true


func expect_step(n: int, what: String) -> bool:
	main._refresh_tutorial() if main.has_method("_refresh_tutorial") else null
	await frames(3)
	if step_no() > n:
		say("✓ %d단계 통과: %s" % [n, what])
		return true
	say("✗ %d단계에서 막힘: %s  (현재 단계 %d)" % [n, what, step_no()])
	failed = true
	return false


var seen_before = {}


func _run() -> void:
	await frames(5)
	gs = root.get_node("/root/GameState")
	var st = root.get_node("/root/Settings")
	if not bool(st.get_value("tutorial")):
		st.set_value("tutorial", true)  # 이전 미리보기 스크립트가 꺼 둔 설정 복구
	seen_before = st.get_value("tutorial_seen")
	st.set_value("tutorial_seen", {})  # 처음 하는 사람처럼(안내 창은 단계마다 처음 한 번만 뜸)
	say("새 게임: 제주 김만덕 편")
	main._new_game("merchant", "sc_jeju_mandeok")
	await frames(5)
	await clear_dialogue()
	main._close_menu()

	# 1. 환영 (다음)
	await press("다음")
	if not await expect_step(1, "환영 인사"): return _end()

	# 2. 거점 시설 열기
	here_list()
	await frames(3)
	say("  메뉴: " + menu_dump())
	if not await expect_step(2, "거점 시설 열기"): return _end()

	# 3. 장터에서 콩나물 사기
	await press_any(["상설시장", "장터", "5일장"])
	say("  메뉴: " + menu_dump())
	await press("사기") or await press("상점")
	say("  메뉴: " + menu_dump())
	# 아이콘 칸을 누른 뒤 오른쪽의 [사기]를 누른다
	for c in main.grid_modal.grid.get_children():
		if c is Button and c.tooltip_text.begins_with("콩나물\n"):
			c.pressed.emit()
			break
	await frames(3)
	for c in main.grid_modal.detail.get_children():
		if c is Button and c.text == "사기":
			c.pressed.emit()
			break
	await frames(3)
	if not await expect_step(3, "콩나물 사기"): return _end()

	# 4. 요리 (콩나물국밥)
	main._close_menu()
	main._open_craft("jumak")
	await frames(3)
	say("  메뉴: " + menu_dump())
	for c in main.grid_modal.grid.get_children():
		if c is Button and c.tooltip_text == "콩나물국밥":
			c.pressed.emit()
			break
	await frames(3)
	for c in main.grid_modal.detail.get_children():
		if c is Button and c.text == "만들기":
			c.pressed.emit()
			break
	await frames(3)
	main._close_menu()
	await clear_dialogue()
	if not await expect_step(4, "요리"): return _end()

	# 5. 지도 열기
	main._on_command("map")
	await frames(3)
	main.map_modal.close()
	if not await expect_step(5, "지도 열기"): return _end()

	# 6. 조천 이동
	await travel_to("ND_17_TOWN_JOCHEON")
	if not await expect_step(6, "조천 도착"): return _end()

	# 7. 이야기 진행(김만덕 1장 2단계) — 제주목 1단계가 남았으면 되돌아가서 진행
	for tries in 4:
		here_list()
		await frames(3)
		say("  메뉴: " + menu_dump())
		var b := find_button("김만덕", main.menu_list)
		if b == null:
			b = find_button("이야기", main.menu_list)
		if b == null:
			if gs.current_node != "ND_17_CITY_JEJUMOKJEJUEUPSEONG":
				await travel_to("ND_17_CITY_JEJUMOKJEJUEUPSEONG")
			else:
				await travel_to("ND_17_TOWN_JOCHEON")
			continue
		say("  · 누름: " + b.text.left(60))
		b.pressed.emit()
		await frames(3)
		await clear_dialogue()
		if step_no() > 7:
			break
		if gs.current_node == "ND_17_CITY_JEJUMOKJEJUEUPSEONG":
			await travel_to("ND_17_TOWN_JOCHEON")
	if not await expect_step(7, "이야기 진행"): return _end()

	# 8. 유산 답사
	here_list()
	await frames(3)
	say("  메뉴: " + menu_dump())
	for sub in ["답사", "조사"]:
		if find_button(sub):
			await press(sub)
			break
	for i in 6:
		await clear_dialogue()
		if main.mg_host.get_child_count() > 0:
			var mg = main.mg_host.get_child(0)
			say("  · 미니게임 자동 성공: " + mg.name)
			if mg.has_method("finish"):
				mg.finish(true)
			await frames(5)
		if main.menu.visible and "선택형 보상" in main.menu_title.text:
			await press("기증") or await press("나중에")
		await frames(3)
	if not await expect_step(8, "유산 답사"): return _end()

	# 9. 첫 전투
	main._close_menu()
	if main.city.visible:  # 거점 안에서는 사냥이 막혀 있으므로 성 밖으로 나간다
		main.city._leave()
		await frames(5)
	for tries in 8:
		main._on_command("hunt")
		await frames(3)
		if main.in_battle:
			await battle()
			break
		say("  · 사냥 실패 %d: %s" % [tries + 1, str(gs.log[-1]) if "log" in gs and gs.log.size() > 0 else ""])
	await clear_dialogue()
	if not await expect_step(9, "첫 전투"): return _end()

	# 10. 보부상 위탁 (제주목 무역)
	await travel_to("ND_17_CITY_JEJUMOKJEJUEUPSEONG")
	here_list()
	await frames(3)
	await press_any(["객주", "상설시장", "장터"])
	await press("무역")
	say("  메뉴: " + menu_dump())
	await press("수락")
	if not await expect_step(10, "위탁 수락"): return _end()

	# 11. 저장
	here_list()
	await frames(3)
	await press("=주막")
	say("  메뉴: " + menu_dump())
	await press("여정 기록") or await press("저장")
	if not await expect_step(11, "여정 기록"): return _end()

	# 12. 설화 사이드 퀘스트 (탐라의 숨결)
	here_list()
	await frames(3)
	say("  메뉴: " + menu_dump())
	await press("탐라의 숨결")
	await clear_dialogue()
	if not await expect_step(12, "설화 사이드 퀘스트"): return _end()

	# 13. 완료
	await press("다음")
	await expect_step(13, "완료")
	_end()


## [거점]: 성 안이면 거점 화면 → [유산·이야기] 목록까지 연다(시설은 거점 화면 왼쪽 버튼)
func here_list() -> void:
	main._on_command("here")
	if main.city.visible:
		main._open_node_list()


func _end() -> void:
	if step_no() <= 13 and int(gs.tutorial_step) < 13:
		failed = true
	say("결과: " + ("실패" if failed else "튜토리얼 13단계 모두 통과"))
	root.get_node("/root/Settings").set_value("tutorial_seen", seen_before)  # 사용자의 읽음 기록 되돌림
	var f := FileAccess.open("user://tutorial_bot.log", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(log_lines))
	quit(1 if failed else 0)
