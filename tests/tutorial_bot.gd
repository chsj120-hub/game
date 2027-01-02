extends SceneTree
## 제주 김만덕 튜토리얼 자동 플레이 봇 — 실제 화면의 버튼을 글자로 찾아 눌러 안내를 끝까지 따라가고, 처음 들른 곳의 귀띔도 해 본다.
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
			if main.dlg == null and not await confirm_reveals():
				return
			if main.dlg == null:
				continue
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


## 발견 화면의 [확인]을 사람처럼 누른다. 누른 것이 있으면 true
func confirm_reveals() -> bool:
	for c in main.overlay.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("DiscoveryReveal.gd") and not c.is_queued_for_deletion():
			find_button("확인", c).pressed.emit()
			await frames(3)
			return true
	return false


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
		if not main.traveler.moving:
			say("  ✗ 이동이 멈춤: %s (메뉴: %s) 알림: %s" % [gs.current_node, menu_dump(), str(gs.log[-1]) if "log" in gs and gs.log.size() > 0 else ""])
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
	await clear_dialogue()  # 안내는 인물 대화 장면으로 나오므로 끝까지 넘겨야 다음 단계로 간다
	main._refresh_tutorial() if main.has_method("_refresh_tutorial") else null
	await frames(2)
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
	say("새 게임: 서귀포 김만덕 편")
	main._new_game("merchant", "sc_jeju_mandeok")
	await frames(5)
	await clear_dialogue()
	main._close_menu()

	# 1. 환영 (오프닝 이야기 + 안내 인물 대화 — 끝까지 넘기면 완료)
	if not await expect_step(1, "환영 인사"): return _end()

	# 2. 조천 방사탑 답사(목록을 열지 않고 마을 화면의 단추로)
	await visit_heritage()
	if not await expect_step(2, "유산 답사"): return _end()

	# 3. 행장 차리기 (목검·천릭·짚신 착용)
	for gid in ["eq_w1_mokgeom", "eq_a1_cheollik", "eq_s1_jipsin"]:
		gs.equip(gid)
	await frames(2)
	if not await expect_step(3, "행장 차리기"): return _end()

	# 4. 제주목으로 가기
	main._on_command("map")
	await frames(3)
	main.map_modal.close()
	await travel_to("ND_17_CITY_JEJUMOKJEJUEUPSEONG")
	if not await expect_step(4, "제주목 도착"): return _end()

	# 5. 관아에서 첫 이야기(김만덕 1장 1단계)
	await auto_story(1)
	if not await expect_step(5, "관아 첫 이야기"): return _end()

	# 6. 첫 싸움(가는 길에 이미 이겼으면 저절로 넘어간다)
	await first_battle()
	if not await expect_step(6, "첫 싸움"): return _end()

	# 7. 조천으로 돌아가기
	await travel_to("ND_17_TOWN_JOCHEON")
	if not await expect_step(7, "조천 도착"): return _end()

	# 8. 이야기 진행(김만덕 1장 2~3단계): 조천에 들어가면 저절로 이어져 1장이 끝난다
	await auto_story(3)
	if not await expect_step(8, "이야기 진행"): return _end()

	# 9. 마침 (마지막 안내 대화를 끝까지 넘기면 끝)
	if not await expect_step(9, "길을 나서며"): return _end()

	# 그 뒤: 처음 들른 곳의 귀띔대로 해 보면 귀띔이 사라진다
	await try_market()
	await try_cook()
	await try_gather()
	await travel_to("ND_17_CITY_JEJUMOKJEJUEUPSEONG")
	await try_donate()
	await try_consign()
	await try_save()
	expect_tip("gwana", "심방", true)
	await talk_story("제주 심방")
	expect_tip("gwana", "심방", false)
	_end()


## 시설의 귀띔에 이 낱말이 있어야(없어야) 한다
func expect_tip(at: String, word: String, want: bool) -> void:
	var t: String = load("res://scripts/systems/TutorialSystem.gd").tip(at)
	if (word in t) != want:
		say("✗ [%s] 귀띔이 %s: '%s'" % [at, "없음" if want else "남아 있음", t])
		failed = true
	else:
		say("✓ [%s] 귀띔 %s" % [at, "나옴: " + t.left(40) if want else "사라짐(%s)" % word])


## 메뉴 칸이 보이는가
func expect_menu(cmd: String, want: bool) -> void:
	main.dash._lay_menu()
	if main.dash.menu_btns[cmd].visible != want:
		say("✗ [메뉴] %s 칸이 %s" % [cmd, "안 보임" if want else "벌써 보임"])
		failed = true
	else:
		say("✓ [메뉴] %s 칸 %s" % [cmd, "나타남" if want else "아직 숨음"])


## 장터에서 콩나물 사기
func try_market() -> void:
	if not main.city.visible:
		main._enter_node()
		await frames(3)
	expect_menu("ledger", false)
	expect_tip("market5", "거래창", true)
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
	# 상점은 거래창 방식: [거래창에 담기] → [결제하기]
	for c in main.grid_modal.detail.get_children():
		if c is Button and c.text == "거래창에 담기":
			c.pressed.emit()
			break
	await frames(3)
	var pay: Button = find_button("결제하기", main.grid_modal.keeper)
	if pay != null:
		pay.pressed.emit()
	await frames(3)
	main._close_menu()
	expect_tip("market5", "거래창", false)
	expect_menu("ledger", true)


## 요리 (콩나물국밥)
func try_cook() -> void:
	expect_menu("recipes", false)
	var TSB = load("res://scripts/systems/TradeSystem.gd")
	main._open_facility("jumak")  # 주막에서 조리서를 사서 읽어 익힌다
	await frames(3)
	var bought := false
	for en in TSB.shop_list():
		if String(en["id"]) == "bk_food_jumak":
			bought = TSB.buy(en)
	say("  조리서 구매: %s · 제작법 %d종" % [str(bought), load("res://scripts/systems/CraftingSystem.gd").known_recipes().size()])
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
	expect_menu("recipes", true)
	if int(gs.counters.get("craft", 0)) < 1:
		say("✗ 요리를 만들지 못함")
		failed = true


## 성 밖 채집
func try_gather() -> void:
	expect_tip("field", "채집", true)
	if main.city.visible:
		main.city._leave()
		await frames(3)
	main._on_command("gather")
	await frames(3)
	await clear_dialogue()
	expect_tip("field", "채집", false)


## 마을 화면의 [… 살피기]로 답사
func visit_heritage() -> void:
	if not main.city.visible:
		main._enter_node()
		await frames(3)
	await press("방사탑 살피기")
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


## 유물 봉납 (제주목 관아)
func try_donate() -> void:
	expect_tip("gwana", "봉납", true)
	var HS = load("res://scripts/systems/HeritageSystem.gd")
	for h_id in HS.pending():
		HS.resolve(String(h_id), "donate")
		break
	expect_tip("gwana", "봉납", false)


## 첫 전투 (이전 이동 조우로 체력이 깎였을 수 있으므로 회복 후 사냥)
func first_battle() -> void:
	main._close_menu()
	gs.hp = gs.hp_max()
	gs.fatigue = 0.0
	if main.city.visible:  # 거점 안에서는 사냥이 막혀 있으므로 성 밖으로 나간다
		main.city._leave()
		await frames(5)
	for tries in 8:
		main._on_command("hunt")
		await frames(3)
		if main.in_battle:
			await battle()
			if int(gs.counters.get("battle_win", 0)) >= 1:
				break
			gs.hp = gs.hp_max()
			if main.city.visible:
				main.city._leave()
				await frames(3)
			continue
		say("  · 사냥 실패 %d: %s" % [tries + 1, str(gs.log[-1]) if "log" in gs and gs.log.size() > 0 else ""])
	await clear_dialogue()


## 보부상 위탁 (제주목 무역)
func try_consign() -> void:
	expect_tip("market", "위탁", true)
	main._close_menu()
	if not main.city.visible:
		main._enter_node()
		await frames(3)
	main._open_facility("market")
	await frames(3)
	await press("무역")
	say("  메뉴: " + menu_dump())
	await press("수락")
	expect_tip("market", "위탁", false)


## 저장
func try_save() -> void:
	expect_tip("jumak", "여정 기록", true)
	here_list()
	await frames(3)
	await press("=주막")
	say("  메뉴: " + menu_dump())
	await press("여정 기록") or await press("저장")
	expect_tip("jumak", "여정 기록", false)
	main._close_menu()


## 본편은 아무것도 누르지 않아도 이어진다: 1장이 n단계까지 나아갈 때까지 대화만 넘긴다
func auto_story(n: int) -> void:
	for i in 40:
		var st: Dictionary = gs.events_state.get("ev_main_mandeok", {})
		if int(st.get("chapter", 0)) > 0 or int(st.get("stage", 0)) >= n:
			say("  · 이야기가 저절로 이어짐: %d장 %d단계까지" % [int(st.get("chapter", 0)) + 1, int(st.get("stage", 0))])
			return
		await create_timer(0.2).timeout
		await clear_dialogue()
	say("  ✗ 이야기가 저절로 이어지지 않음")
	failed = true


## 시설을 차례로 열어 [대화하기] → 【이야기】 카드를 누른다. 눌렀으면 true
func talk_story(want := "김만덕") -> bool:
	if not main.city.visible:
		main._on_command("here")
	var FS = load("res://scripts/systems/FacilitySystem.gd")
	for key in [want, "이야기"]:  # 다른 사람의 새 이야기도 함께 나오므로 모든 시설에서 본편부터 찾는다
		for f in FS.facilities_here():
			main._open_facility(String(f))
			await frames(3)
			if find_button("대화하기"):
				await press("대화하기")
				var b := find_button(key, main.menu_list)
				if b and not b.disabled:
					say("  · 이야기: " + b.text.left(50))
					b.pressed.emit()
					await frames(3)
					await clear_dialogue()
					main._close_menu()
					return true
			main._close_menu()
	return false


## [거점]: 성 안이면 거점 화면 → [유산·이야기] 목록까지 연다(시설은 거점 화면 왼쪽 버튼)
func here_list() -> void:
	main._on_command("here")
	if main.city.visible:
		main._open_node_list()


func _end() -> void:
	if load("res://scripts/systems/TutorialSystem.gd").active():
		failed = true
	say("결과: " + ("실패" if failed else "길잡이 안내와 귀띔 모두 통과"))
	root.get_node("/root/Settings").set_value("tutorial_seen", seen_before)  # 사용자의 읽음 기록 되돌림
	var f := FileAccess.open("user://tutorial_bot.log", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(log_lines))
	quit(1 if failed else 0)
