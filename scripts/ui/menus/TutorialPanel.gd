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
	host.tut_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.tut_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(host.tut_title)
	host.tut_fold = Button.new()
	host.tut_fold.text = "접기 ✕"
	host.tut_fold.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	host.tut_fold.pressed.connect(func(): _fold(host, true))
	head.add_child(host.tut_fold)
	host.tut_body = Label.new()
	host.tut_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.tut_body.custom_minimum_size = Vector2(800, 0)
	host.tut_body.add_theme_font_size_override("font_size", 21)
	host.tut_body.add_theme_color_override("font_color", Color(0.22, 0.14, 0.06))
	v.add_child(host.tut_body)
	var h := HFlowContainer.new()  # 좁은 자리에서는 단추가 다음 줄로 넘어간다
	h.add_theme_constant_override("h_separation", 6)
	h.add_theme_constant_override("v_separation", 6)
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
	host.tut_tab = Button.new()
	host.tut_tab.text = "길잡이 안내 ▼"
	host.tut_tab.custom_minimum_size = Vector2(200, 54)
	host.tut_tab.tooltip_text = "접어 둔 안내를 다시 폅니다"
	host.tut_tab.pressed.connect(func(): _fold(host, false))
	host.overlay.add_child(host.tut_tab)
	host.tut_tab.hide()
	host.tut_pointer = TutorialPointer.new()
	host.tut_pointer.host = host
	host.overlay.add_child(host.tut_pointer)
	host.tut_pointer.set_keys([])


static func _fold(host, on: bool) -> void:
	host.tut_folded = String(TutorialSystem.current().get("id", "")) if on else ""
	host._refresh_tutorial()


const LOG_X := 590.0  ## 창이 떠 있을 때 쪽지가 비켜 있는 곳: 창과 아래 띠 사이
const LOG_W := 798.0
const LOG_END := 902.0


## 쪽지 자리(매 프레임): 창이 떠 있으면 그 [닫기 ✕]나 옆 단추를 가리지 않게 아래 기록창 위로 내려간다
static func place(host) -> void:
	if host.tut_panel == null:
		return
	var busy := _busy(host)
	if busy != host.tut_busy:  # 대화·문답·발견 화면이 뜨는 바로 그 장면에 쪽지와 화살표를 치우고, 끝나면 되돌린다
		host.tut_busy = busy
		_refresh_tutorial(host)
	var below: bool = MainMenuModal.any_open(host)
	var overview: bool = host.city != null and host.city.visible and host.city.scenery_toggle.visible
	# 고을 그림에서는 이름 천과 오른쪽 위 둥근 단추 사이(구역 줄이 있으면 그 아래), 걸을 때는 남은 길 표시 아래
	var x0: float = maxf(620.0, host.city.cloth.size.x - 10.0) if overview else 1030.0
	var y0: float = (102.0 if host.city.tabs.visible else 10.0) if overview else 184.0
	var w: float = LOG_W if below else (clampf(1470.0 - x0, 640.0, 860.0) if overview else 860.0)
	var p: PanelContainer = host.tut_panel
	if p.custom_minimum_size.x != w:
		p.custom_minimum_size.x = w
		host.tut_body.custom_minimum_size.x = w - 100.0
	host.tut_close.get_parent().visible = not (below and DemoMode.on() and not host.tut_next.visible)  # 체험에서 내려와 있을 때는 [도움말] 줄을 접어 아래 단추를 덮지 않는다
	if p.size != p.get_combined_minimum_size():
		p.reset_size()
	if below:
		p.position = Vector2(LOG_X, -2000.0 if host.dash.menu_pop.visible else LOG_END - p.size.y)  # [≡ 메뉴]를 펼친 동안은 자리를 내준다
		host.tut_tab.position = Vector2(LOG_X + LOG_W - 216.0, LOG_END - 60.0)
	else:
		p.position = Vector2(x0, y0)
		host.tut_tab.position = Vector2(x0 if overview else 1690.0, y0 + 8.0)
	host.tut_tab.visible = host.tut_folded != "" and not p.visible and not _quiet(host) and not busy \
		and not host.dash.menu_pop.visible and not host.map_modal.visible and host.tut_folded == String(TutorialSystem.current().get("id", ""))


## 화면을 통째로 쓰는 장면(대화·전투·문답 놀이·야영·영상·발견 화면)이 떠 있는가
static func _busy(host) -> bool:
	return host._is_modal_blocked() or RevealFlow.active() or (host.opening_seq != null and host.opening_seq.visible) \
		or DiscoveryReveal.open_in(host)


## 지금은 안내를 띄우지 않는 때인가(다른 장면 중이거나 안내를 껐거나 다 읽음)
static func _quiet(host) -> bool:
	var st := TutorialSystem.current()
	return st.is_empty() or not (DemoMode.on() or bool(Settings.get_value("tutorial"))) or TutorialSystem.seen(st) \
		or host.dlg != null or not GameState.dialogue_queue.is_empty() or (host.opening_seq != null and host.opening_seq.visible)


## 지금 단계의 안내 장면(안내 인물의 말)을 아직 들려주지 않았는가
static func scene_due(host) -> bool:
	return not _quiet(host) and not GameState.flags.has("tutscene:" + String(TutorialSystem.current().get("id", "")))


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
	if _quiet(host):
		host.tut_panel.hide()
		host.tut_pointer.set_keys([])
		return
	var ack := String(st.get("cond", {}).get("type", "")) == "ack"
	# 각 안내는 먼저 안내 인물과의 대화 장면으로 한 번 들려 주고, 그 뒤에는 작은 '지금 할 일' 쪽지로만 남는다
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
	if _busy(host):  # 다음 이야기를 부르는 일(위)은 막지 않고, 쪽지와 화살표만 치운다
		host.tut_panel.hide()
		host.tut_pointer.set_keys([])
		return
	host.tut_title.text = "길잡이 안내 · %s" % st.get("title", "")
	host.tut_body.text = "▶ %s" % st.get("hint", "")
	host.tut_body.add_theme_font_size_override("font_size", Settings.fs(21))
	host.tut_next.visible = ack
	host.tut_close.visible = not ack and not DemoMode.on()  # 체험은 안내가 길잡이라 끌 수 없다
	host.tut_close.get_parent().get_node("Skip").visible = not DemoMode.on()
	host.tut_pointer.set_keys(st.get("point", []))
	host.tut_fold.visible = not host.tut_close.visible  # [확인 · 닫기]가 있는 안내는 그것으로 닫는다
	host.tut_panel.visible = host.tut_folded != String(st.get("id", ""))
	if host.dlg == null and not host.map_modal.visible and not MainMenuModal.wide_open(host) and not host.in_battle and not host._mg_active():  # [H10] 대화·지도·전투·미니게임 위로 올라오지 않게
		host.tut_panel.move_to_front()
