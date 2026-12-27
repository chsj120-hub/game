class_name TutorialPanel
extends RefCounted
## 튜토리얼 안내 패널 (Main 에서 분리).


static func _build_tutorial_panel(host) -> void:
	host.tut_panel = PanelContainer.new()
	host.tut_panel.position = Vector2(1030, 10)  ## 위쪽(오른쪽 위). 전투 메뉴는 그 아래 오른쪽
	host.tut_panel.custom_minimum_size = Vector2(860, 0)
	host.tut_panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.14, 0.1, 0.06, 0.94), Color(0.85, 0.68, 0.35)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	host.tut_panel.add_child(v)
	host.tut_title = Label.new()
	host.tut_title.add_theme_color_override("font_color", Color(0.5, 0.24, 0.04))
	Assets.title(host.tut_title, 30)
	v.add_child(host.tut_title)
	host.tut_body = Label.new()
	host.tut_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.tut_body.custom_minimum_size = Vector2(800, 0)
	host.tut_body.add_theme_font_size_override("font_size", 21)
	host.tut_body.add_theme_color_override("font_color", Color(0.22, 0.14, 0.06))
	v.add_child(host.tut_body)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	host.tut_next = Button.new()
	host.tut_next.text = "다음 ▶"
	host.tut_next.pressed.connect(host._tut_next_pressed)
	h.add_child(host.tut_next)
	var hb := Button.new()
	hb.text = "도움말"
	hb.pressed.connect(host._open_help)
	h.add_child(hb)
	host.tut_close = Button.new()
	host.tut_close.text = "확인 · 닫기"
	host.tut_close.pressed.connect(host._tut_close_pressed)
	h.add_child(host.tut_close)
	var sk := Button.new()
	sk.name = "Skip"
	sk.text = "튜토리얼 끄기"
	sk.pressed.connect(host._tut_skip_pressed)
	h.add_child(sk)
	host.overlay.add_child(host.tut_panel)
	host.tut_panel.hide()
	host.tut_pointer = TutorialPointer.new()
	host.tut_pointer.host = host
	host.overlay.add_child(host.tut_pointer)
	host.tut_pointer.set_keys([])


## 안내 단계 글("복순: \"...\"")을 대화 장면으로: 안내 인물의 말을 두 문장씩 끊어 보여 주고, 마지막에 해 볼 일을 알린다
static func _story_scene(st: Dictionary) -> Dictionary:
	var text := String(st.get("text", ""))
	var who := "narration"
	var body := text
	var re := RegEx.new()
	re.compile("^([^:\"“]{1,8}):\\s*[\"“](.*)[\"”]\\s*$")
	var m := re.search(text)
	if m:
		who = "npc:guide:" + m.get_string(1)
		body = m.get_string(2)
	var sents := PackedStringArray()
	var sre := RegEx.new()
	sre.compile("[^.!?]+[.!?]+\\s*|[^.!?]+$")
	for mm in sre.search_all(body):
		var s := mm.get_string().strip_edges()
		if s != "":
			sents.append(s)
	var lines := []
	var i := 0
	while i < sents.size():
		var chunk := sents[i]
		if i + 1 < sents.size() and chunk.length() + sents[i + 1].length() < 90:
			chunk += " " + sents[i + 1]
			i += 1
		lines.append({"who": who, "text": chunk})
		i += 1
	# 화면 그림으로 어디를 누르는지 보여 주는 줄: guide_imgs [{id, text}]  (assets/illust/<id>.png)
	for gi in st.get("guide_imgs", []):
		lines.append({"who": "narration", "text": String(gi.get("text", "")),
			"illust": {"needed": true, "illust_id": String(gi.get("id", ""))}})
	if String(st.get("cond", {}).get("type", "")) != "ack" and String(st.get("hint", "")) != "":
		lines.append({"who": "narration", "text": "【해 보기】 " + String(st["hint"])})
	var cast := ["hero"]
	if who != "narration":
		cast.append(who)
	return {"bg": GameState.current_node, "cast": cast, "lines": lines, "title": String(st.get("title", "")), "key": "tut:" + String(st.get("id", ""))}


static func _tut_next_pressed(host) -> void:
	TutorialSystem.mark_seen()
	TutorialSystem.advance()
	host._refresh_tutorial()


## 읽었으면 닫기: 이 단계 안내는 다시 뜨지 않는다(조건을 채우면 다음 단계 안내가 한 번 뜸)
static func _tut_close_pressed(host) -> void:
	TutorialSystem.mark_seen()
	host._refresh_tutorial()


static func _tut_skip_pressed(host) -> void:
	TutorialSystem.skip_all()
	host._refresh_tutorial()


static func _queue_tutorial(host) -> void:
	if not host._tut_queued:
		host._tut_queued = true
		host.call_deferred("_do_tutorial")


static func _do_tutorial(host) -> void:
	host._tut_queued = false
	host._refresh_tutorial()


static func _refresh_tutorial(host) -> void:
	if host.tut_panel == null:
		return
	TutorialSystem.check()
	var st := TutorialSystem.current()
	if st.is_empty() or not (DemoMode.on() or bool(Settings.get_value("tutorial"))) or TutorialSystem.seen(st):
		host.tut_panel.hide()
		host.tut_pointer.set_keys([])
		return
	var ack := String(st.get("cond", {}).get("type", "")) == "ack"
	# 각 안내는 먼저 안내 인물과의 대화 장면으로 한 번 들려 주고, 그 뒤에는 작은 '지금 할 일' 쪽지로만 남는다
	if host.dlg != null or not GameState.dialogue_queue.is_empty() or (host.opening_seq != null and host.opening_seq.visible):
		host.tut_panel.hide()
		host.tut_pointer.set_keys([])
		return
	var fk := "tutscene:" + String(st.get("id", ""))
	if not GameState.flags.has(fk) and not host.title_active and not host.in_battle:
		GameState.flags[fk] = true
		host.tut_panel.hide()
		host.tut_pointer.set_keys([])
		GameState.request_dialogue(_story_scene(st), func(_c):
			if ack:
				TutorialSystem.mark_seen()
				TutorialSystem.advance()
			host._refresh_tutorial())
		return
	host.tut_title.text = "지금 할 일 · %s" % st.get("title", "")
	host.tut_body.text = "▶ %s" % st.get("hint", "")
	host.tut_body.add_theme_font_size_override("font_size", Settings.fs(21))
	host.tut_next.visible = ack
	host.tut_close.visible = not ack and not DemoMode.on()  # 체험은 안내가 길잡이라 끌 수 없다
	host.tut_close.get_parent().get_node("Skip").visible = not DemoMode.on()
	host.tut_pointer.set_keys(st.get("point", []))
	host.tut_panel.show()
	if host.dlg == null and not host.map_modal.visible and not host.grid_modal.visible and not host.in_battle and not host._mg_active():  # [H10] 대화·지도·전투·미니게임 위로 올라오지 않게
		host.tut_panel.move_to_front()
