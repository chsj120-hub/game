extends "res://tests/tutorial_bot.gd"
## 큰 글씨와 읽어 주기: 가장 긴 대사·문답도 화면 안에 들어오는가 · 켰을 때만 읽는가 · 닫으면 멈추는가 · 읽을 때 이상한 기호를 빼는가
## `-- 폴더` 를 주면 화면을 그 폴더에 찍는다(창 모드에서).

var passed := 0
var bad := 0
var out := ""


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		bad += 1
		print("  ✗ FAIL: ", what)


func shot(n: String) -> void:
	if out == "":
		return
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_jpg(out + "/" + n + ".jpg", 0.85)


func _banks(o, found: Array) -> void:
	if o is Dictionary:
		if o.get("bank") is Array:
			found.append(o)
		for v in o.values():
			_banks(v, found)
	elif o is Array:
		for v in o:
			_banks(v, found)


func _weight(p: Dictionary) -> int:
	var most := 0
	for q in p["bank"]:
		most = maxi(most, String(q["q"]).length() + "".join(PackedStringArray(q["options"])).length())
	return String(p.get("_brief", "")).length() + most


func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
	await frames(5)
	gs = root.get_node("/root/GameState")
	var st = root.get_node("/root/Settings")
	var db = root.get_node("/root/DataDB")
	var RA = load("res://scripts/systems/ReadAloud.gd")
	var size0 = st.get_value("read_size")
	var read0 = st.get_value("read_aloud")
	check(ProjectSettings.get_setting("audio/general/text_to_speech") == true, "프로젝트에서 읽어 주기가 켜져 있다")
	check(st.DEFAULTS["read_size"] == 1.0 and st.DEFAULTS["read_aloud"] == false, "처음에는 보통 크기에 읽어 주기 꺼짐")
	check(RA.clean("【대동문】 ↳ 평양 · 옛 문") == "대동문 평양, 옛 문", "기호를 빼고 읽는다: '%s'" % RA.clean("【대동문】 ↳ 평양 · 옛 문"))
	main._title_screen()
	main.title_view.demo_pressed.emit()
	await frames(5)
	await clear_dialogue()
	await frames(5)
	await clear_dialogue()

	# 가장 긴 대사
	var longest := {}
	var most := 0
	var choices := []
	var stack: Array = [db.docs["24_story.json"], db.docs["20_events.json"]]
	while not stack.is_empty():
		var o = stack.pop_back()
		if o is Dictionary:
			if o.get("lines") is Array:
				for l in o["lines"]:
					if l is Dictionary and l.has("who"):
						var fu = (l.get("reaction") if l.get("reaction") is Dictionary else {}).get("follow_up", "")
						var n: int = String(l.get("text", "")).length() + str(fu).length()
						if n > most:
							most = n
							longest = l
			if o.get("choices") is Array and o["choices"].size() > choices.size() and o["choices"].all(func(c): return c is Dictionary and c.has("text")):
				choices = o["choices"]
			stack.append_array(o.values())
		elif o is Array:
			stack.append_array(o)
	check(most > 60, "긴 대사를 찾았다(%d자)" % most)
	var plain := choices.map(func(c): return {"id": String(c.get("id", "")), "text": String(c["text"])})
	for big in [1.0, 1.4]:
		st.data["read_size"] = big  # 파일에 쓰지 않는다. 함께 도는 다른 시험이 큰 글씨로 시작하지 않게
		st.data["read_aloud"] = big > 1.0
		RA.last = ""
		var dv = load("res://scripts/ui/DialogueView.gd").new()
		main.overlay.add_child(dv)
		dv.start({"title": "시험", "lines": [longest], "choices": plain})
		await frames(3)
		check((RA.last != "") == (big > 1.0), "읽어 주기를 켰을 때만 대사를 읽는다(켜짐 %s)" % (big > 1.0))
		dv._finish_typing()
		await frames(4)
		check(dv.box.position.y >= 0.0 and dv.box.position.y + dv.box.size.y <= 1080.0, "가장 긴 대사가 화면 안에 든다(배율 %.1f, %s)" % [big, dv.box.get_rect()])
		await shot("dlg_%.1f" % big)
		dv._after_lines()
		await frames(4)
		check(dv.choice_scroll.position.y >= 0.0 and dv.choice_scroll.size.y >= 100.0, "선택지가 화면 안에 든다(배율 %.1f)" % big)
		if big > 1.0:
			check(RA.last.begins_with("고르세요"), "선택지도 읽는다")
		await shot("choice_%.1f" % big)
		dv._finish()
		check(RA.last == "", "대화가 끝나면 읽기를 멈춘다")
		await frames(2)

	# 글이 가장 많은 문답
	var found := []
	var HS = load("res://scripts/systems/HeritageSystem.gd")
	for h in db.docs["01_heritage.json"]["heritage"]:
		var o: Dictionary = HS.minigame_overrides(String(h["id"]))
		if o.get("bank") is Array and not o["bank"].is_empty():
			found.append(o)
	_banks(db.docs, found)
	for o in found:  # 가장 긴 문제 하나만 남겨 꼭 그 문제가 나오게 한다
		var worst: Dictionary = o["bank"][0]
		for q in o["bank"]:
			if _weight({"bank": [q]}) > _weight({"bank": [worst]}):
				worst = q
		o["bank"] = [worst]
	check(not JSON.stringify(db.docs["24_story.json"]["mg_variants"]).contains("도감 분류는?"), "게임 안의 분류를 역사 문제로 묻지 않는다")
	check(found.all(func(o): return not (" scenic" in String(o.get("_brief", "")) or "금속 공예 ·" in String(o.get("_brief", "")))), "안내판에 게임 안의 분류가 나오지 않는다")
	check(found.size() > 100, "유산 문답을 모았다(%d)" % found.size())
	found.sort_custom(func(a, b): return _weight(a) > _weight(b))
	var over := []
	for k in mini(12, found.size()):
		var mg = load("res://scripts/minigames/QuizMinigame.gd").new()
		mg.params = found[k].duplicate(true)
		mg.time_limit = 60.0
		main.mg_host.add_child(mg)
		await frames(12)
		if k == 0:
			check(mg.time_limit == 120.0 and "문항 1" in RA.last, "읽어 줄 때는 문제를 읽고 시간을 두 배로 준다")
			await shot("quiz_1.4")
		if mg.box.get_combined_minimum_size().y > mg.size.y - 210.0:
			over.append(int(mg.box.get_combined_minimum_size().y))
		if mg.note.get_combined_minimum_size().y > mg.size.y + mg.note.offset_bottom - mg.note.offset_top + 1.0:  # 오른쪽 족자
			over.append("족자 %d" % int(mg.note.get_combined_minimum_size().y))
		mg.queue_free()
		await frames(2)
	check(over.is_empty(), "글이 많은 문답도 화면 안에 든다(넘침 %s)" % [over])

	# 도감
	var cm = main.codex_quest_modal
	cm.show()
	cm.move_to_front()
	for id in ["her_n003", "her_122"]:
		gs.heritage_state[id] = "done"
		cm._open_detail(load("res://scripts/ui/modals/CodexEntries.gd").heritage(id))
		await frames(4)
		check(RA.last.contains(cm.detail_title.text.left(3)), "도감 글을 읽는다(%s)" % id)
		check(cm.detail_scroll.get_global_rect().end.y <= 1080.0 and cm.detail_voice.get_global_rect().end.x <= 1920.0, "도감 글과 단추가 화면 안에 든다")
		await shot("codex_" + id)
	cm.hide()
	await frames(2)
	check(RA.last == "", "도감을 닫으면 읽기를 멈춘다")
	main._open_settings(false)
	await frames(4)
	check(find_button("아주 크게") != null, "설정에 [이야기 글자 크기]가 있다")
	await shot("settings")

	st.data["read_size"] = size0
	st.data["read_aloud"] = read0
	print("read_access_test: 통과 %d · 실패 %d" % [passed, bad])
	quit(1 if bad > 0 else 0)
