class_name MainMenuModal
extends RefCounted
## 범용 메뉴 모달 · 모달 닫기/뒤로 · 나루터/역참/도움말 메뉴 (Main.gd 에서 분리).

const MENU_ICON := 44


static func build_menu(host) -> void:
	host.menu = PanelContainer.new()
	host.menu.position = Vector2(460, 40)
	host.menu.size = Vector2(1000, 660)
	host.menu.add_theme_stylebox_override("panel", Assets.panel_style("window",Color(0.12, 0.09, 0.06, 0.97), Color(0.85, 0.68, 0.35)))
	var v := VBoxContainer.new()
	host.menu.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	host.menu_title = Label.new()
	host.menu_title.add_theme_font_size_override("font_size", 24)
	Assets.title(host.menu_title, 34)
	host.menu_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(host.menu_title)
	UiKit.window_head(head, host.menu_title)
	var back := Button.new()
	back.text = "← 뒤로"
	back.pressed.connect(host._menu_back)
	head.add_child(back)
	var close := Button.new()
	close.text = "닫기 ✕"
	close.pressed.connect(host._close_menu)
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(960, 556)
	v.add_child(scroll)
	host.menu_list = VBoxContainer.new()
	host.menu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(host.menu_list)
	host.overlay.add_child(host.menu)
	host.menu.hide()


static func open_menu(host, title: String, entries: Array) -> void:
	var was_open: bool = host.menu.visible
	host.menu.position = Vector2(420, 30) if host.city != null and host.city.visible else Vector2(460, 40)
	host.menu_title.text = title
	for c in host.menu_list.get_children():
		c.queue_free()
	if entries.is_empty():
		entries = [{"text": "(항목 없음)"}]
	var group: Array = []  # 이어지는 선택 항목은 한 묶음의 카드(갤러리)로 보인다
	var notes: GridContainer = null  # 이어지는 알림 칸은 두 줄로 나란히
	for e in entries:
		var icon: Texture2D = e.get("icon")
		if e.get("note", false):
			_flush_tiles(host, group, title)
			if notes == null:
				notes = GridContainer.new()
				notes.columns = 2
				notes.add_theme_constant_override("h_separation", 12)
				notes.add_theme_constant_override("v_separation", 10)
				host.menu_list.add_child(notes)
			notes.add_child(_note_card(e, _fallback_icon(title)))
			continue
		notes = null
		if e.get("head", false):
			_flush_tiles(host, group, title)
			_add_head_row(host, String(e["text"]))
			continue
		if not e.has("cb"):
			_flush_tiles(host, group, title)
			_add_label_row(host, String(e["text"]), icon)
			continue
		if String(e["text"]).begins_with("←") or title == "설정":
			_flush_tiles(host, group, title)
			_add_button_row(host, e, icon)
			continue
		group.append(e)
	_flush_tiles(host, group, title)
	host.menu.show()
	host.menu.move_to_front()
	if not was_open and not host.title_active:
		AudioManager.play_sfx("ui_open")
	if host.dlg != null:
		host.dlg.move_to_front()
	if host.intro_view != null and host.intro_view.visible:
		host.intro_view.move_to_front()


## 메뉴 제목 낱말 → 기본 그림(항목에 그림이 없을 때)
const TITLE_ICONS := [["나루터", "fac:ferry"], ["역참", "fac:yeokcham"], ["무역", "ui:ledger"], ["이벤트", "ui:quest"], ["현상", "fac:police"],
	["파견", "ui:expedition"], ["도움말", "ui:codex"], ["지식", "act:skill"], ["기술", "act:skill"], ["강론", "fac:books"], ["선물", "act:gift"],
	["대장간", "fac:forge"], ["회차", "fac:gate"], ["NG+", "fac:gate"], ["사람들", "act:party"], ["거점", "fac:gate"], ["상위 재료", "ui:craft"]]


static func _fallback_icon(title: String) -> Texture2D:
	for p in TITLE_ICONS:
		if String(p[0]) in title:
			var k := String(p[1]).split(":")
			match k[0]:
				"fac": return Assets.fac_icon(k[1])
				"ui": return Assets.ui_icon(k[1])
				"act": return Assets.act_icon(k[1])
	return null


## 선택 항목 묶음을 3열 카드로 놓는다(그림 + 이름 + 작은 설명). 항목이 없으면 아무것도 안 한다
static func _flush_tiles(host, group: Array, title: String) -> void:
	if group.is_empty():
		return
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fb := _fallback_icon(title)
	for e in group:
		var b := Button.new()
		var hint := String(e.get("hint", ""))
		b.text = String(e["text"]) + ("" if hint == "" else "\n" + hint)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = false
		var rows := 0  # 글이 길면 카드를 키워 그림과 겹치지 않게 한다(한 줄에 열다섯 자쯤)
		for ln in b.text.split("\n"):
			rows += ceili(ln.length() / 15.0)
		b.custom_minimum_size = Vector2(300, 170 + maxi(0, rows - 2) * 28)
		b.add_theme_font_size_override("font_size", 20)
		b.theme_type_variation = "TileButton"
		var ic: Texture2D = e.get("icon")
		if ic == null:
			ic = fb
		if ic:
			b.icon = ic
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 56)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		var off: bool = e.get("disabled", false)
		b.disabled = off
		if off:
			b.modulate = Color(0.9, 0.9, 0.9)
		b.pressed.connect(host._menu_pick.bind(e["cb"], e.get("keep", false)))
		grid.add_child(b)
	host.menu_list.add_child(grid)
	group.clear()


## 묶음 제목(쪽빛 띠)
static func _add_head_row(host, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(924, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.bold(l, 22)
	l.add_theme_color_override("font_color", UiKit.CREAM)
	l.add_theme_stylebox_override("normal", UiKit.box(Color("17566a"), UiKit.LINE, 1, 6, 16, 5))
	host.menu_list.add_child(l)


## 누르지 않는 알림 칸: 그림(또는 낙관 글자) + 이름 + 작은 설명. bar = [지금, 끝], tag = 오른쪽 작은 표시, off = 흐리게
static func _note_card(e: Dictionary, fallback: Texture2D) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(456, 92)
	p.add_theme_stylebox_override("panel", UiKit.slot())
	p.tooltip_text = InventorySkill._wrap(String(e.get("tip", "")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	p.add_child(row)
	var glyph := String(e.get("glyph", ""))
	if glyph != "":
		var g := Label.new()
		g.text = glyph
		g.custom_minimum_size = Vector2(52, 52)
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UiKit.bold(g, 27)
		g.add_theme_color_override("font_color", UiKit.GOLD)
		g.add_theme_stylebox_override("normal", UiKit.box(Color("17566a"), UiKit.LINE, 2, 26, 2, 2))
		row.add_child(g)
	else:
		var tr := TextureRect.new()
		tr.texture = e.get("icon", fallback)
		tr.custom_minimum_size = Vector2(60, 60)
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 3)
	row.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var nm := Label.new()
	nm.text = String(e["text"])
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiKit.bold(nm, 22)
	nm.add_theme_color_override("font_color", UiKit.INK)
	top.add_child(nm)
	if String(e.get("tag", "")) != "":
		var tag := Label.new()
		tag.text = String(e["tag"])
		tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		UiKit.bold(tag, 18)
		tag.add_theme_color_override("font_color", UiKit.RED)
		top.add_child(tag)
	if String(e.get("hint", "")) != "":
		var h := Label.new()
		h.text = String(e["hint"])
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_theme_font_size_override("font_size", 19)
		h.add_theme_color_override("font_color", Color("6b4a24"))
		v.add_child(h)
	if e.has("bar"):
		var b := ProgressBar.new()
		b.max_value = maxf(1.0, float(e["bar"][1]))
		b.value = float(e["bar"][0])
		b.show_percentage = false
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(0, 12)
		b.add_theme_stylebox_override("background", UiKit.box(Color("e4cf9f"), Color("c9a866"), 1, 6, 0, 0))
		b.add_theme_stylebox_override("fill", UiKit.box(Color("2b7f86"), Color.TRANSPARENT, 0, 6, 0, 0))
		v.add_child(b)
	if e.get("off", false):
		p.modulate = Color(1, 1, 1, 0.78)
	return p


static func _add_label_row(host, text: String, icon: Texture2D) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.45, 0.22, 0.05))
	if icon == null:
		l.custom_minimum_size = Vector2(940, 0)
		host.menu_list.add_child(l)
		return
	var row := HBoxContainer.new()
	var tr := TextureRect.new()
	tr.texture = icon
	tr.custom_minimum_size = Vector2(MENU_ICON, MENU_ICON)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(tr)
	l.custom_minimum_size = Vector2(940 - MENU_ICON - 8, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	host.menu_list.add_child(row)


static func _add_button_row(host, e: Dictionary, icon: Texture2D) -> void:
	var b := Button.new()
	var hint := String(e.get("hint", ""))
	b.text = String(e["text"]) + ("" if hint == "" else "   — " + hint)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.theme_type_variation = "ListButton"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = e.get("disabled", false)
	b.custom_minimum_size = Vector2(940, MENU_ICON + 6 if icon else 40)
	if icon:
		b.icon = icon
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", MENU_ICON)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(host._menu_pick.bind(e["cb"], e.get("keep", false)))
	host.menu_list.add_child(b)


static func close_all_modals(host) -> void:
	host.menu.hide()
	if host.discovery_modal: host.discovery_modal.close()
	if host.grid_modal: host.grid_modal.close()
	if host.ledger_modal: host.ledger_modal.close()
	if host.expedition_modal: host.expedition_modal.close()
	if host.barracks_modal: host.barracks_modal.close()
	if host.codex_quest_modal: host.codex_quest_modal.close()
	if host.journal_modal: host.journal_modal.close()
	if host.board_modal: host.board_modal.close()


## 화면 위쪽을 거의 다 쓰는 넓은 창(장부·배낭·막사·도감…) 가운데 열린 것이 있는가
static func wide_open(host) -> bool:
	return [host.discovery_modal, host.grid_modal, host.ledger_modal, host.expedition_modal, host.barracks_modal, host.codex_quest_modal, host.journal_modal, host.board_modal].any(
		func(m): return m != null and m.visible)


static func any_open(host) -> bool:
	return host.menu.visible or wide_open(host)


## 아래 단추·[≡ 메뉴] 명령이 여는 창이 지금 이미 떠 있는가. 떠 있으면 같은 단추가 닫기가 된다
const CMD_MENU_TITLE := {"event": "이벤트·시나리오", "knowledge": "지식과 솜씨", "help": "도움말", "settings": "설정", "recipes": "제작법"}


static func showing(host, cmd: String) -> bool:
	match cmd:
		"bag", "equip": return host.grid_modal.visible and host.grid_modal.mode == cmd
		"quest": return host.journal_modal.visible
		"party": return host.expedition_modal.visible
		"ledger": return host.ledger_modal.visible
		"codex": return host.codex_quest_modal.visible and host.codex_quest_modal.mode == "codex"
	return CMD_MENU_TITLE.has(cmd) and host.menu.visible and String(host.menu_title.text).begins_with(String(CMD_MENU_TITLE[cmd]))


static func close_menu(host) -> void:
	var was_open := any_open(host)
	close_all_modals(host)
	if was_open and not host.title_active:
		AudioManager.play_sfx("ui_close")
	host.fac_state = host.FacState.CLOSED
	if host.title_active:  # 시험 회차 고르기를 그냥 닫으면 시작 화면은 다시 실제 여정의 것
		QuickStart.set_on(false)
	if host.city != null and host.city.visible:
		host.city.select("")


static func menu_back(host) -> void:
	match host.fac_state:
		host.FacState.ACTION:
			host._open_facility(host.fac_current)
		host.FacState.FACILITY:
			if host.city.visible:
				host._close_menu()
			else:
				host._open_facilities()
		_:
			host._close_menu()


static func open_ferry(host) -> void:
	FerryMenu.open(host)


## 거점 귀환 항목(역참·나루터 목록 맨 위에 붙는다). 거점이 없거나 이미 거점이면 아무것도 붙지 않는다
static func _home_entry(host, e: Array) -> void:
	if not OutpostSystem.has_home() or GameState.current_node == GameState.home_node:
		return
	var q: Dictionary = OutpostSystem.return_quote()
	var ok: bool = String(q["err"]) == ""
	e.append({"text": "★ 거점 귀환 — %s" % OutpostSystem.home_name(), "hint": OutpostSystem.return_hint(), "disabled": not ok,
		"cb": func():
			var err := OutpostSystem.return_home()
			if err != "":
				GameState.note(err)
			host._close_menu()})


static func open_fast_travel(host) -> void:
	var e := []
	_home_entry(host, e)
	for n in DataDB.nodes_in(GameState.current_region) + DataDB.nodes().filter(func(x): return x["region"] in DataDB.adjacent(GameState.current_region)):
		if "yeokcham" in n.get("facilities", []) and n["id"] != GameState.current_node:
			e.append({"text": "%s (%s)" % [n["name"], DataDB.display_name(String(n["region"]))], "cb": host._fast_travel.bind(String(n["id"]))})
	host.open_menu("역참 쾌속 이동 (현 권역·인접 권역)", e)


static func open_help(host, from_title := false) -> void:
	var e := [{"text": "시스템 설명 — 항목을 누르면 자세히 봅니다."}]
	for h in DataDB.table("23_tutorial.json", "help"):
		e.append({"text": "▸ " + String(h["title"]), "cb": host._show_help.bind(String(h["id"]), from_title), "keep": true})
	if GameState.tutorial_id != "":
		e.append({"text": "튜토리얼 처음부터 다시 보기", "cb": host._tutorial_restart})
	if from_title:
		e.append({"text": "← 시작 화면", "cb": host._title_screen, "keep": true})
	host.open_menu("도움말", e)


static func show_help(host, hid: String, from_title := false) -> void:
	var h := DataDB.get_row(hid)
	host.open_menu("도움말 — " + String(h.get("title", "")), [{"text": String(h.get("text", ""))},
		{"text": "← 도움말 목록", "cb": host._open_help.bind(from_title), "keep": true}])


static func craft_go(host, card: Dictionary) -> void:
	if card.has("minigame"):
		var mg := MinigameBase.create_from_catalog(String(card["minigame"]))
		if mg:
			host.menu.hide()
			host.mg_host.mouse_filter = Control.MOUSE_FILTER_STOP
			host.mg_host.add_child(mg)
			AudioManager.play_bgm("minigame")
			mg.finished.connect(host._on_field_mg_done.bind(host._craft_done.bind(card)))
			return
	CraftingSystem.craft_many(card, int(card.get("count", 1)))


static func party_cmd(host, kind: String, cid: String, arg: String) -> void:
	var err := ""
	match kind:
		"barracks": err = CompanionSystem.to_barracks(cid)
		"party": err = CompanionSystem.to_party(cid)
		"dispatch": err = CompanionSystem.send_dispatch(cid, arg)
	if err != "":
		GameState.note(err)
	host._open_party()


static func on_toast_log(host, t: String) -> void:
	if host.toast_overlay == null or host.title_active:
		return
	for kw in ["답사 완료", "신분 승급", "행단 배치", "동료 인연", "납품 경쟁", "숨은 장소 발견", "구매:", "매각:", "여정 기록 완료", "【협동 기술】"]:
		if kw in t:
			var tone := "gold" if ("협동 기술" in t or "답사" in t or "승급" in t or "인연" in t or "납품" in t) else "info"
			host.toast_overlay.show_toast(t, tone)
			return


static func pump_dialogue(host) -> void:
	if RevealFlow.active() or DiscoveryReveal.open_in(host) or not GameState.reveal_queue.is_empty() or host.dlg != null or host.in_battle or host.traveler.moving or GameState.dialogue_queue.is_empty() or (host.intro_view != null and host.intro_view.visible) or (host.opening_seq != null and host.opening_seq.visible) or QuestMenu.growth_open():
		return  # 영상·여는 장면·성장 연출이 닫히면 Main 이 다시 부른다
	for c in host.mg_host.get_children():
		if not c.is_queued_for_deletion():
			return
	var entry: Dictionary = GameState.dialogue_queue.pop_front()
	host.dlg = DialogueView.new()
	host.overlay.add_child(host.dlg)
	host.dlg.start(entry["dialogue"])
	host.dlg.finished.connect(host._on_dialogue_done.bind(entry))


static func on_dialogue_done(host, choice: String, entry: Dictionary) -> void:
	host.dlg = null
	var cb: Callable = entry.get("cb", Callable())
	if cb.is_valid():
		cb.call(choice)
	var followed := false
	if not cb.is_valid() and choice != "":
		var dd: Dictionary = entry["dialogue"]
		DialogueSystem.apply_choice(dd, choice)
		for c in dd.get("choices", []):  # 선택 결과 한 줄 + 이어지는 대사(선택지 장면)
			if String(c.get("id", "")) == choice and String(c.get("note", "")) != "":
				GameState.note("【선택】 " + String(c["note"]))
			if String(c.get("id", "")) == choice and SeaSystem.on_choice(host, dd, c):
				return  # 바다 싸움이 시작됨: 가던 길은 싸움이 끝난 뒤 잇는다
		var rl: Array = dd.get("result_lines", {}).get(choice, [])
		if not rl.is_empty():
			var fd := {"bg": String(dd.get("bg", "")), "cast": dd.get("cast", ["hero"]), "title": String(dd.get("title", "")), "lines": rl}
			if dd.get("resume_travel", false):
				fd["resume_travel"] = true
			GameState.request_dialogue(fd)
			followed = true
	if not followed and entry.get("dialogue", {}).get("resume_travel", false) and not host.in_battle:
		host.traveler.resume()
	host._pump_dialogue.call_deferred()
