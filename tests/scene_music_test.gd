extends SceneTree
## 대화 장면 음악(대사 줄의 bgm: sad·festival·tense·ghost) — DialogueView · AudioManager.scene_bgm
## godot --headless --path . -s tests/scene_music_test.gd

var fail := false
var am
var gs
var main


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[MUSIC] ", ("✓ " if ok else "✗ FAIL ") + what)
	if not ok:
		fail = true


func frames(n: int) -> void:
	for i in n:
		await process_frame


## 대화를 실제 화면으로 띄워 줄마다 흐르는 음악을 모은다. 끝까지 넘긴다
func play(lines: Array, cb := Callable()) -> Array:
	gs.dialogue_queue.clear()
	gs.request_dialogue({"bg": gs.current_node, "lines": lines}, cb)
	await frames(3)
	if main.dlg == null:
		main._pump_dialogue()
	var heard := []
	var v = main.dlg
	while v != null and is_instance_valid(v) and main.dlg == v:
		heard.append(am.last_bgm)
		v._finish_typing()
		v._advance()
	return heard


func _run() -> void:
	await process_frame
	gs = root.get_node("/root/GameState")
	am = root.get_node("/root/AudioManager")
	var db = root.get_node("/root/DataDB")
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	main._new_game("cls_merchant", "sc_jeju_mandeok")
	root.get_node("/root/Settings").data["tutorial"] = false
	gs.tutorial_id = ""
	for i in 60:  # 첫 이야기 대화를 모두 넘긴다
		await process_frame
		if main.intro_view != null and main.intro_view.visible:
			main.intro_view.hide()
		if main.opening_seq != null and main.opening_seq.visible:
			main.opening_seq.hide()
		if main.dlg != null:
			main.dlg._finish()
		gs.dialogue_queue.clear()
		gs.reveal_queue.clear()
	gs.events_state.clear()

	# 표시한 모든 장면: 표시한 줄 전에는 그대로, 그 줄부터 바뀌고, 끝나면 되돌아온다
	var scenes := []
	_collect(db.docs["20_events.json"], scenes)
	am.play_bgm("city")
	var bad := []
	var tags := 0
	for lines in scenes:
		var want := []
		var cur := "city"
		for ln in lines:
			if ln.has("bgm"):
				tags += 1
				cur = String(ln["bgm"])
			want.append(cur)
		var heard: Array = await play(lines)
		if heard != want or am.last_bgm != "city":
			bad.append([String(lines[0]["text"]).left(20), heard, want, am.last_bgm])
	check(scenes.size() >= 45 and tags >= 50 and bad.is_empty(), "장면 %d곳·표시 %d개: 그 줄부터 바뀌고 끝나면 되돌아온다 (어긋남 %s)" % [scenes.size(), tags, bad.slice(0, 3)])

	# 대체 곡이 아니라 제 곡이 걸리고, 끝나면 처음부터 다시 흐른다
	for key in ["sad", "festival", "tense", "ghost"]:
		am.play_situation_bgm(key)
		var st = am._bgm_players[am._bgm_idx].stream
		check(am.current_bgm == key and st != null and st.resource_path.ends_with(key + ".ogg") and st.loop, "%s 곡이 걸린다" % key)
	am.play_bgm("city")

	# 대화가 끝나며 시작되는 놀이·싸움 음악은 덮지 않는다
	var mood := [{"who": "narration", "text": "으스스하다.", "bgm": "ghost"}]
	for key in ["minigame", "battle"]:
		await play(mood, func(_c): am.play_bgm(key))
		await frames(3)
		check(am.last_bgm == key, "대화 뒤에 시작한 %s 음악이 그대로 흐른다" % key)
		am.play_bgm("city")

	# 이어지는 대화: 앞 대화가 치워지면서 뒤 대화의 음악을 끄지 않는다
	gs.dialogue_queue.clear()
	gs.request_dialogue({"bg": gs.current_node, "lines": mood})
	gs.request_dialogue({"bg": gs.current_node, "lines": [{"who": "narration", "text": "슬프다.", "bgm": "sad"}]})
	await frames(3)
	main.dlg._finish()
	await frames(4)
	check(main.dlg != null and am.last_bgm == "sad", "이어지는 대화의 음악이 살아 있다 (%s)" % am.last_bgm)
	main.dlg._finish()
	await frames(3)
	check(am.last_bgm == "city", "두 대화가 끝나면 마을 음악")

	# 길에서 마을로 들어서는 순간의 대화
	gs.inside_node = false
	await frames(3)
	am.play_field_bgm()
	var field: String = am.last_bgm
	gs.dialogue_queue.clear()
	gs.request_dialogue({"bg": gs.current_node, "lines": mood})
	await frames(2)
	main._enter_node()
	await frames(4)
	check(field != "city" and main.dlg != null and am.last_bgm == "ghost", "마을 음악이 장면 음악을 덮지 않는다 (%s)" % am.last_bgm)
	main.dlg._finish()
	await frames(3)
	check(am.last_bgm == "city", "대화가 끝나면 길이 아니라 마을 음악이 흐른다 (%s)" % am.last_bgm)

	# 대화 도중에 치워져도(불러오기·타이틀) 장면 음악이 남지 않는다
	gs.dialogue_queue.clear()
	gs.request_dialogue({"bg": gs.current_node, "lines": mood})
	await frames(3)
	main.dlg.queue_free()
	main.dlg = null
	am.play_bgm("title")
	await frames(3)
	check(am.last_bgm == "title", "중간에 치워지면 새로 튼 음악으로 (%s)" % am.last_bgm)

	# 절기 장시가 열린 날의 마을
	var ME = load("res://scripts/systems/MarketEventSystem.gd")
	var here: String = gs.current_node
	var seen := {}
	for dd in 24:
		gs.minutes = (1 + dd * 15) * 1440
		for f in ME.active_fairs():
			gs.current_node = String(f["node"])
			am.play_city_bgm()
			seen[am.last_bgm] = true
		gs.current_node = here
		if ME.active_fairs(here).is_empty():
			am.play_city_bgm()
			if am.last_bgm != "city":
				seen["장시 없는 날 " + am.last_bgm] = true
	check(seen.keys() == ["festival"], "장시가 열린 마을은 잔치 음악, 아니면 저잣거리 (%s)" % [seen.keys()])
	print("[MUSIC] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)


func _collect(x, out: Array) -> void:
	if x is Dictionary:
		for v in x.values():
			_collect(v, out)
	elif x is Array:
		if x.any(func(l): return l is Dictionary and l.has("who") and l.has("bgm")):
			out.append(x.filter(func(l): return not l.has("req")))
			return
		for v in x:
			_collect(v, out)
