class_name CodexQuestModal
extends Control
## 도감 앨범 + 퀘스트 장부 모달 (지도 목적지 추적 핀 연동).

signal track_on_map(node_id: String)
signal start_instance_requested(inst_id: String, qid: String)
signal start_hidden_boss_requested(boss: Dictionary, qid: String)

var mode: String = "codex"   ## codex | quest
var sub_tab: String = "역사"
var quest_status: String = "all"  ## all | active | avail | done
var show_all_codex: bool = false
var hide_locked_quests: bool = false
var title_lbl: Label
var info_lbl: Label
var tabs_row: HBoxContainer
var body_box: VBoxContainer
var search_box: LineEdit
var show_all_btn: Button
var gallery: CodexGallery
var detail_layer: Control
var list_panel: PanelContainer
var picture_scroll: ScrollContainer
var detail_scroll: ScrollContainer
var detail_title: Label
var detail_meta: Label
var detail_source: Label
var detail_pics: GridContainer
var detail_text: RichTextLabel
var detail_map: Button
var detail_link: Button  ## 국가유산청 공식 설명을 인터넷 창으로 연다
var detail_voice: VoiceGuide
var photo_btn: Button    ## 그림 아래 [옛 사진 보기] ↔ [그림 보기]. 옛 사진이 있는 유산에만 나온다
var photo_note: Label    ## 옛 사진의 이름·찍은 때·소장처

const CODEX_TABS := ["역사", "설화", "창작", "인물", "적 도감", "세시풍속", "공예·탁본", "답사록·화첩", "패시브", "물산", "도별 현황", "용어 사전"]

const STATE_KO := {"pending": "소장", "use": "실사용", "donate": "기증", "sell": "매각", "sell_black": "암시장 매각"}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	list_panel = panel
	panel.position = Vector2(424, 24)
	panel.size = Vector2(1440, 676)
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	title_lbl = Label.new()
	Assets.title(title_lbl, 32)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	head.add_child(title_lbl)
	var close_b := Button.new()
	close_b.text = "닫기 ✕"
	close_b.custom_minimum_size = Vector2(110, 40)
	close_b.pressed.connect(close)
	head.add_child(close_b)

	tabs_row = HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 8)
	v.add_child(tabs_row)

	var tool_row := HBoxContainer.new()
	tool_row.add_theme_constant_override("separation", 10)
	v.add_child(tool_row)
	info_lbl = Label.new()
	info_lbl.add_theme_font_size_override("font_size", 21)
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tool_row.add_child(info_lbl)
	search_box = LineEdit.new()
	search_box.placeholder_text = "🔍 궁금한 이름·말 바로 찾기"
	search_box.clear_button_enabled = true
	search_box.custom_minimum_size = Vector2(380, 46)
	search_box.add_theme_font_size_override("font_size", 24)
	search_box.text_changed.connect(_on_search)
	for st in [["normal", Color(0.55, 0.4, 0.22, 0.6)], ["focus", Color(0.75, 0.45, 0.1)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.98, 0.93)
		sb.border_color = st[1]
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(6)
		search_box.add_theme_stylebox_override(st[0], sb)
	search_box.add_theme_color_override("font_color", Color(0.2, 0.12, 0.05))
	search_box.add_theme_color_override("font_placeholder_color", Color(0.5, 0.42, 0.32))
	tool_row.add_child(search_box)
	show_all_btn = Button.new()
	show_all_btn.custom_minimum_size = Vector2(150, 38)
	show_all_btn.pressed.connect(_toggle_show_all)
	tool_row.add_child(show_all_btn)

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(1340, 470)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	body_box = VBoxContainer.new()
	body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.add_theme_constant_override("separation", 8)
	sc.add_child(body_box)
	_build_detail_layer()
	hide()


func open_codex(initial_tab: String = "역사") -> void:
	mode = "codex"
	sub_tab = initial_tab
	refresh()
	show()
	move_to_front()


func open_quests(initial_tab: String = "main") -> void:
	mode = "quest"
	if initial_tab in ["active", "avail", "done"]:
		quest_status = initial_tab
		sub_tab = "region" if initial_tab == "avail" else "main"
	else:
		quest_status = "all"
		sub_tab = initial_tab if initial_tab in ["main", "region", "bond", "trade", "hint"] else "main"
	refresh()
	show()
	move_to_front()


func close() -> void:
	hide()


func _on_search(q: String) -> void:
	if gallery:
		gallery.filter(q)
		return
	var gflow := body_box.get_node_or_null("GlossFlow")
	if gflow:  # 용어 사전: 이름 버튼을 글자로 거르고, 풀이 속 글자도 찾는다
		for tb in gflow.get_children():
			(tb as Control).visible = q == "" or String(tb.text).contains(q) or String(tb.tooltip_text).contains(q)
		return
	for row in body_box.get_children():   # 목록형 탭(용어 사전 등)
		var labels := row.find_children("*", "Label", true, false)
		(row as Control).visible = q == "" or (not labels.is_empty() and String(labels[0].text).contains(q))


func _set_tab(t: String) -> void:
	search_box.text = ""
	sub_tab = t
	AudioManager.play_sfx("page_turn")
	refresh()


func _toggle_show_all() -> void:
	show_all_codex = not show_all_codex
	AudioManager.play_sfx("page_turn")
	refresh()


func _set_quest_status(s: String) -> void:
	quest_status = s
	AudioManager.play_sfx("page_turn")
	refresh()


func _toggle_hide_locked() -> void:
	hide_locked_quests = not hide_locked_quests
	AudioManager.play_sfx("page_turn")
	refresh()


func refresh() -> void:
	for c in tabs_row.get_children():
		c.queue_free()
	for c in body_box.get_children():
		c.queue_free()
	gallery = null
	list_panel.show()
	detail_layer.hide()
	if mode == "codex":
		title_lbl.text = "팔도 도감 · 유산 앨범"
		for t in CODEX_TABS:
			var b := Button.new()
			b.text = t
			b.custom_minimum_size = Vector2(0, 38)
			if t == sub_tab:
				b.modulate = Color(1.2, 1.05, 0.7)
			b.pressed.connect(_set_tab.bind(t))
			tabs_row.add_child(b)
		search_box.show()
		show_all_btn.visible = sub_tab in ["역사", "설화", "창작", "인물", "적 도감", "세시풍속", "공예·탁본"]
		show_all_btn.text = "발견만 보기" if show_all_codex else "전체 보기(힌트)"
		show_all_btn.modulate = Color(0.9, 1.15, 0.95) if show_all_codex else Color.WHITE
		_build_codex()
	else:
		title_lbl.text = "여정 퀘스트 장부"
		search_box.hide()
		show_all_btn.hide()
		for pair in [["main", "메인"], ["region", "지역·유산"], ["bond", "동료·인연"], ["trade", "무역·의뢰"], ["hint", "단서 (%d)" % GameState.hint_log().size()]]:
			var b := Button.new()
			b.text = pair[1]
			b.custom_minimum_size = Vector2(0, 38)  # 너비를 고정하면 단추 줄이 창(1440)보다 길어져 [닫기]가 화면 밖으로 밀린다
			if pair[0] == sub_tab:
				b.modulate = Color(1.2, 1.05, 0.7)
			b.pressed.connect(_set_tab.bind(pair[0]))
			tabs_row.add_child(b)
		var sep := Control.new()
		sep.custom_minimum_size = Vector2(18, 1)
		tabs_row.add_child(sep)
		for stp in [["all", "전체"], ["active", "진행 (%d)" % GameState.active_quests.size()], ["avail", "맡을 수 있는 곳"], ["done", "완료 (%d)" % GameState.completed_quests.size()]]:
			var sb := Button.new()
			sb.text = stp[1]
			sb.custom_minimum_size = Vector2(0, 38)
			if stp[0] == quest_status:
				sb.modulate = Color(0.95, 1.18, 0.9)
			sb.pressed.connect(_set_quest_status.bind(stp[0]))
			tabs_row.add_child(sb)
		var sp2 := Control.new()
		sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs_row.add_child(sp2)
		var hl := Button.new()
		hl.text = "전체 보기" if hide_locked_quests else "잠긴 의뢰 숨기기"
		hl.custom_minimum_size = Vector2(0, 38)
		if hide_locked_quests:
			hl.modulate = Color(0.9, 1.15, 0.95)
		hl.pressed.connect(_toggle_hide_locked)
		tabs_row.add_child(hl)
		_build_quests()


func _build_codex() -> void:
	var gs := GameState
	var total_h := DataDB.heritage_list().size()
	var disc_n := CodexSystem.discovered_count()
	var ms := CodexSystem.current_milestone()
	var rp := CodexSystem.rec_progress()
	var totals := CodexSystem.bonus_totals()
	info_lbl.text = "【%s】 답사 %d/%d · 《답사록》 %d/%d · 화첩 %d장 · 탁본 %d/22 · 패시브: %s" % [
		ms["title"], disc_n, total_h, int(rp["have"]), int(rp["total"]),
		SideSystems.hwacheop_count(), SideSystems.takbon_count(), CodexSystem.format_bonuses(totals)
	]
	if sub_tab == "용어 사전":
		var gl: Dictionary = DataDB.docs.get("24_story.json", {}).get("glossary", {})
		info_lbl.text = "쉬운 말 · 조선 용어 사전 %d어 — 대화 중 어려운 말이 나오면 대화창 아래에도 풀이가 표시됩니다." % gl.size()
		var gkeys := gl.keys()
		gkeys.sort()
		# 이름만 늘어놓고, 누르면 풀이가 위에 크게 나온다(마우스를 올리면 툴팁). 한눈에 보이게 스크롤을 줄였다
		var def_lbl := Label.new()
		def_lbl.name = "GlossDef"
		def_lbl.text = "단어를 누르면 풀이가 여기에 나옵니다. 위 검색창에 글자를 넣으면 바로 찾아집니다."
		def_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		def_lbl.custom_minimum_size = Vector2(1100, 96)
		def_lbl.add_theme_font_size_override("font_size", 25)
		def_lbl.add_theme_color_override("font_color", Color(0.25, 0.12, 0.04))
		body_box.add_child(def_lbl)
		var flow := HFlowContainer.new()
		flow.name = "GlossFlow"
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		flow.custom_minimum_size = Vector2(1100, 0)
		body_box.add_child(flow)
		for k in gkeys:
			var tb := Button.new()
			tb.text = String(k)
			tb.tooltip_text = String(gl[k])
			tb.custom_minimum_size = Vector2(0, 44)
			tb.add_theme_font_size_override("font_size", 22)
			tb.pressed.connect(func(): def_lbl.text = "【%s】 %s" % [String(k), String(gl[k])])
			flow.add_child(tb)
		return
	if sub_tab == "패시브":
		var nxt := CodexSystem.next_milestone()
		var nxt_txt := "다음 목표: %d건 「%s」 (남은 %d건)" % [int(nxt["count"]), String(nxt["title"]), int(nxt["count"]) - disc_n] if not nxt.is_empty() else "★ 팔도 유산 전수 답사 달성!"
		_add_card("【도감 누적 등급】 %s (%d/%d건) — %s\n현재 총 활성 패시브: %s" % [ms["title"], disc_n, total_h, nxt_txt, CodexSystem.format_bonuses(totals)], Assets.ui_icon("codex"))
		var j_icon := Assets.tex("res://assets/icons/common/icon_scroll_jokja.png")
		_add_card("【《답사록》 수집 패시브】 %d / %d권 (10권당 명성 +0.5%% · 최대체력 +1, 최대 35단계)\n현재 《답사록》 보너스: %d단계 → 명성 +%.1f%% · 최대체력 +%d" % [
			int(rp["have"]), int(rp["total"]), int(rp["steps"]), float(rp["rep_bonus"]) * 100.0, int(rp["hp_bonus"])
		], j_icon)
		for row in CodexSystem.category_rows():
			var pct_i := int(round(float(row["pct"]) * 100.0))
			var tier_lbl := " (%d단계 활성)" % int(row["tier"]) if int(row["tier"]) > 0 else ""
			_add_card("【분류 · %s】 %d/%d (%d%%)%s — %s" % [String(row["name"]), int(row["have"]), int(row["total"]), pct_i, tier_lbl, String(row["desc"])], Assets.ui_icon("compass"))
		for m in CodexSystem.MILESTONES:
			var done_m := disc_n >= int(m["count"])
			_add_card("%s [%d건] %s — %s" % ["✔" if done_m else "☐", int(m["count"]), String(m["title"]), CodexSystem.format_bonuses(m["bonus"])])
		return
	if sub_tab == "도별 현황":
		var vparts := []
		for vk in DialogueSystem.VALUE_NAMES.keys():
			vparts.append("%s %d" % [DialogueSystem.VALUE_NAMES[vk], int(gs.flags.get("val_" + String(vk), 0))])
		_add_card("【나의 성향】 " + " · ".join(PackedStringArray(vparts)) + "\n대화에서 고른 선택이 쌓입니다. 특정 성향이 쌓여야만 열리는 선택지가 있습니다.", Assets.ui_icon("party"))
		_add_card("【명성 · 신분】 명성 %d — 일정 이상 쌓이면 신분이 오릅니다(퀘스트 완수·유산 봉납·화첩 완성으로 오름).\n【도 명성】 그 도에서 얻은 평판으로, 감영 발전의 요건입니다." % gs.reputation, Assets.ui_icon("codex"))
		for p in DataDB.overview.get("provinces", []):
			var lv := int(gs.town_dev.get(String(p["capital"]), 0))
			_add_card("【%s】 도 명성 %d · 감영 발전 %d/5 (다음 요건 %d)" % [
				p["name"], int(gs.province_rep.get(p["id"], 0)), lv, Balance.standing_required(p, mini(lv + 1, 5))
			])
		return
	_build_gallery()


func _build_gallery() -> void:
	var groups: Array
	match sub_tab:
		"물산": groups = CodexEntries.goods()
		"인물": groups = CodexEntries.people(show_all_codex)
		"적 도감": groups = CodexEntries.enemies(show_all_codex)
		"세시풍속": groups = CodexEntries.seasons(show_all_codex)
		"공예·탁본": groups = CodexEntries.crafts(show_all_codex)
		"답사록·화첩": groups = CodexEntries.records(show_all_codex)
		_: groups = CodexEntries.lore_tab(sub_tab, show_all_codex)
	if groups.is_empty():
		_add_card("아직 [%s] 항목이 등록되지 않았습니다. [전체 보기(힌트)]를 누르거나 답사로 채워 보세요." % sub_tab)
		return
	gallery = CodexGallery.new()
	gallery.card_picked.connect(_open_detail)
	body_box.add_child(gallery)
	gallery.build(groups)
	gallery.filter(search_box.text)


func _open_detail(e: Dictionary) -> void:
	AudioManager.play_sfx("page_turn")
	for c in detail_pics.get_children():
		detail_pics.remove_child(c)
		c.queue_free()
	var paths: Array = e["paths"].filter(func(p): return not String(p).ends_with("/idle.png") or e["paths"].size() == 1)
	var textures: Array = []
	if not paths.is_empty():
		for p in paths:
			textures.append(Assets.tex(p))
			if not String(p).begins_with("res://assets/illust/ill_sesi_"):
				break
	if textures.is_empty() and e["icon"] != null:
		textures.append(e["icon"])
	var exhibit: Dictionary = e.get("exhibit", {})
	var single := not exhibit.is_empty() and textures.size() == 1
	picture_scroll.visible = not textures.is_empty()
	picture_scroll.custom_minimum_size.x = 550 if single else 620
	picture_scroll.scroll_vertical = 0
	detail_scroll.scroll_vertical = 0
	var w := 536.0 if single else (610.0 if textures.size() == 1 else 300.0)
	for t in textures:
		var tr := TextureRect.new()
		tr.texture = t
		if int(e["dim"]) == 2:
			tr.modulate = Color(0.16, 0.13, 0.1, 0.75)
		tr.custom_minimum_size = Vector2(w, 512 if textures.size() == 1 else 190)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if t and t.get_width() <= 128:
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		detail_pics.add_child(tr)
	if e.get("stamp_map", false):  # 그림 대신 도장 찍힌 전국 지도
		detail_pics.get_child(0).hide()
		var sm := StampMap.new()
		sm.setup(600)
		detail_pics.add_child(sm)
	detail_pics.columns = 1 if textures.size() == 1 else 2
	var photo: Dictionary = exhibit.get("photo", {})
	photo_note.hide()
	photo_btn.visible = not photo.is_empty() and single
	if photo_btn.visible:
		photo_btn.text = "옛 사진 보기"
		photo_btn.set_meta("photo", photo)
		photo_btn.set_meta("art", textures[0])
		detail_pics.get_child(0).custom_minimum_size.y = 440  # 단추 자리를 남긴다
		picture_scroll.custom_minimum_size.y = 440
	else:
		picture_scroll.custom_minimum_size.y = 512
	detail_title.text = String(e["name"])
	detail_meta.text = String(exhibit.get("meta", ""))
	detail_text.bbcode_enabled = not exhibit.is_empty()
	if exhibit.is_empty():
		detail_text.text = String(e["detail"])
	else:
		var body := String(exhibit["body"]).replace("[", "[lb]")
		var reward := String(exhibit["reward"]).replace("[", "[lb]")
		detail_text.text = "%s\n\n[color=#%s][b]%s[/b][/color]" % [body, Assets.JADE.to_html(false), reward]
	detail_source.text = String(exhibit.get("source", ""))
	for label in [detail_title, detail_meta, detail_source]:
		label.visible = not exhibit.is_empty() and label.text != ""
	var node := String(e["node"])
	detail_map.visible = node != ""
	detail_map.set_meta("node", node)
	detail_link.visible = String(exhibit.get("url", "")) != ""
	detail_link.set_meta("url", String(exhibit.get("url", "")))
	detail_text.add_theme_font_size_override("normal_font_size", Settings.fs(24))
	detail_text.add_theme_font_size_override("bold_font_size", Settings.fs(22))
	detail_meta.add_theme_font_size_override("font_size", Settings.fs(21))
	detail_source.add_theme_font_size_override("font_size", Settings.fs(18))
	photo_note.add_theme_font_size_override("font_size", mini(Settings.fs(18), 21))
	list_panel.hide()
	detail_layer.show()
	var own_text := detail_text.get_parsed_text() if detail_text.bbcode_enabled else detail_text.text
	detail_voice.setup(String(exhibit.get("voice", "")), bool(exhibit.get("voice_own", false)), "%s.\n%s" % [detail_title.text, own_text])


## 그림 자리에서 옛 사진과 게임 그림을 바꿔 보여 준다
func _toggle_photo() -> void:
	AudioManager.play_sfx("page_turn")
	var photo: Dictionary = photo_btn.get_meta("photo")
	var tr := detail_pics.get_child(0) as TextureRect
	var to_photo := not photo_note.visible
	tr.texture = Assets.tex(photo["path"]) if to_photo else photo_btn.get_meta("art")
	tr.custom_minimum_size.y = 380 if to_photo else 440
	picture_scroll.custom_minimum_size.y = tr.custom_minimum_size.y
	photo_note.text = String(photo["note"])
	photo_note.visible = to_photo
	photo_btn.text = "그림 보기" if to_photo else "옛 사진 보기"


func _on_detail_map() -> void:
	close()
	track_on_map.emit(String(detail_map.get_meta("node", "")))


func _detail_label(parent: VBoxContainer, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", 5)
	parent.add_child(label)
	return label


func _build_detail_layer() -> void:
	detail_layer = ColorRect.new()
	(detail_layer as ColorRect).color = Color(Assets.INDIGO, 0.32)
	add_child(detail_layer)
	detail_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.position = Vector2(288, 216)
	box.size = Vector2(1344, 648)
	box.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.99, 0.96, 0.89), Color(0.55, 0.36, 0.18)))
	detail_layer.add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 36)
	box.add_child(h)
	detail_pics = GridContainer.new()
	picture_scroll = ScrollContainer.new()
	picture_scroll.custom_minimum_size = Vector2(620, 512)
	detail_pics.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail_pics.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture_scroll.add_child(detail_pics)
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 10)
	h.add_child(left)
	left.add_child(picture_scroll)
	photo_note = _detail_label(left, 18, Color("68533b"))
	photo_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	photo_btn = Button.new()
	photo_btn.custom_minimum_size = Vector2(220, 56)
	photo_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	photo_btn.pressed.connect(_toggle_photo)
	left.add_child(photo_btn)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 16)
	h.add_child(v)
	detail_scroll = ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(detail_scroll)
	var article := VBoxContainer.new()
	article.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	article.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	article.add_theme_constant_override("separation", 18)
	detail_scroll.add_child(article)
	detail_meta = _detail_label(article, 21, Color("81501c"))
	detail_title = _detail_label(article, 36, Assets.INDIGO)
	if Assets.font_bold:
		detail_title.add_theme_font_override("font", Assets.font_bold)
	detail_text = RichTextLabel.new()
	detail_text.fit_content = true
	detail_text.scroll_active = false
	detail_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_text.add_theme_color_override("default_color", Assets.UI_INK)
	detail_text.add_theme_font_size_override("normal_font_size", 24)
	detail_text.add_theme_font_size_override("bold_font_size", 22)
	detail_text.add_theme_constant_override("line_separation", 5)
	if Assets.font_text:
		detail_text.add_theme_font_override("normal_font", Assets.font_text)
	if Assets.font_bold:
		detail_text.add_theme_font_override("bold_font", Assets.font_bold)
	article.add_child(detail_text)
	detail_source = _detail_label(article, 18, Color("68533b"))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	v.add_child(actions)
	detail_map = Button.new()
	actions.add_child(detail_map)
	detail_map.text = "지도에서 보기"
	detail_map.custom_minimum_size = Vector2(0, 64)
	detail_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_map.icon = Assets.fac_icon("fmap")
	detail_map.expand_icon = true
	detail_map.add_theme_constant_override("icon_max_width", 44)
	for state in ["normal", "hover", "pressed"]:
		var frame := detail_map.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		if frame:
			frame.bg_color = Assets.INDIGO if state == "normal" else Color("275679")
			frame.border_color = Assets.BRASS
			detail_map.add_theme_stylebox_override(state, frame)
			detail_map.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Assets.PAPER)
	detail_map.add_theme_color_override("font_focus_color", Assets.PAPER)
	detail_map.pressed.connect(_on_detail_map)
	detail_link = Button.new()
	detail_link.text = "공식 설명 열기"
	detail_link.tooltip_text = "인터넷 창으로 국가유산청 설명을 봅니다"
	detail_link.custom_minimum_size = Vector2(0, 64)
	detail_link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_link.pressed.connect(func(): OS.shell_open(String(detail_link.get_meta("url", ""))))
	actions.add_child(detail_link)
	detail_voice = VoiceGuide.new()
	actions.add_child(detail_voice)
	var back := Button.new()
	back.text = "돌아가기"
	back.custom_minimum_size = Vector2(0, 64)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(func():
		detail_layer.hide()
		list_panel.show())
	actions.add_child(back)
	detail_layer.hide()


func _build_quests() -> void:
	var gs := GameState
	var cnt_q := RouteQueue.active_counts(gs.current_region)
	var pin_name := DataDB.display_name(gs.tracked_quest_id) if gs.tracked_quest_id != "" else "없음"
	info_lbl.text = "진행 %d건 (권역 %d/%d · 전국 %d/%d) · 소문 %d/%d · 추적 핀: [%s] · 완료 %d건" % [
		gs.active_quests.size(), int(cnt_q["region"]), int(cnt_q["max_region"]),
		int(cnt_q["global"]), int(cnt_q["max_global"]),
		RouteQueue.active_rumor_count(), RouteQueue.max_rumor_active(), pin_name, gs.completed_quests.size()]
	if sub_tab == "hint":  # 소문·대화로 들은 단서 모음 — 다시 읽는 곳
		_rumor_cards()
		var log := GameState.hint_log()
		for i in range(log.size() - 1, -1, -1):
			var h: Dictionary = log[i]
			_add_card_row("【%s】 %d일차 · %s\n%s" % [String(h.get("kind", "")), int(h.get("day", 0)), DataDB.display_name(String(h.get("node", ""))), String(h.get("text", ""))], Assets.ui_icon("codex"))
		if log.is_empty():
			_add_card("아직 모은 단서가 없습니다. 주막 소문과 사람들과의 이야기에서 들은 것이 여기에 쌓입니다.")
		return
	var shown := _quest_cards_ending()
	shown += _quest_cards_active()
	shown += _quest_cards_available()
	shown += _quest_cards_trade()
	shown += _quest_cards_done()
	if shown == 0:
		_add_card("이 분류에 표시할 퀘스트가 없습니다. 다른 탭이나 필터를 확인해 보세요.")


## 듣기만 하고 아직 맡지 않은 소문 의뢰(전국). 여기서 내려놓아 자리를 비운다
func _rumor_cards() -> void:
	for q in RouteQueue.heard_rumors():
		var qid := String(q["id"])
		var route: Array = q.get("route", [])
		var start := String(route[0]) if not route.is_empty() else ""
		var lock := RouteQueue.lock_reason(q)
		var p := _add_card_row("【들은 소문】 [%d등급] %s\n출발: %s · 맡는 곳: %s의 %s 의뢰 게시판%s" % [int(q.get("tier", 1)), String(q["name"]), DataDB.display_name(start), DataDB.display_name(String(q.get("avail", {}).get("region", DataDB.region_of_node(start)))), RouteQueue.board_name(q),"" if lock == "" else "\n✕ " + lock], Assets.ui_icon("quest"))
		var mb := Button.new()
		mb.text = "지도에서 보기"
		mb.disabled = start == ""
		mb.pressed.connect(func():
			close()
			track_on_map.emit(DataDB.node_of(start)))
		p.add_child(mb)
		var db := Button.new()
		db.text = "소문 내려놓기"
		db.tooltip_text = "소문 자리를 비웁니다. %d일 뒤부터 다시 들을 수 있습니다" % int(RouteQueue.quest_limits().get("rumor_drop_days", 10))
		db.pressed.connect(func():
			RouteQueue.drop_rumor(qid)
			refresh())
		p.add_child(db)


## 제6장 진엔딩 목표. 붙인 카드 수를 돌려준다
func _quest_cards_ending() -> int:
	var gs := GameState
	var shown := 0
	if sub_tab == "main" and quest_status in ["all", "active"] and bool(gs.flags.get("ch6_unlocked", false)):
		EventSystem.check_true_ending()
		var st6 := EventSystem.hero_6ch_status()
		if not st6.is_empty():
			var lines6 := PackedStringArray(["【%s】" % String(st6["title"])])
			for it in st6.get("items", []):
				lines6.append("%s %s" % ["✔" if bool(it["done"]) else "☐", String(it["label"])])
			if bool(st6.get("completed", false)):
				lines6.append("★ 제6장 진엔딩 모든 목표를 달성했습니다! 대도시 관아·주막에서 다음 회차 계승 가능.")
			_add_card("\n".join(lines6), Assets.ui_icon("quest"))
			shown += 1
	return shown


## 목적지 이름. 아직 지도에 없는 숨은 곳이면 방향 단서를 붙인다
static func _target_text(tgt: String) -> String:
	var way := HiddenSystem.way_text(DataDB.node_of(tgt))
	return DataDB.display_name(tgt) if way == "" else "%s (%s)" % [DataDB.display_name(tgt), way]


## 진행 중 퀘스트. 붙인 카드 수를 돌려준다
func _quest_cards_active() -> int:
	var gs := GameState
	var shown := 0
	if quest_status in ["all", "active"]:
		for qid in gs.active_quests.keys():
			var qs_id := String(qid)
			var q: Dictionary = gs.active_quests[qid]
			if QuestJournalModal.cat_of(q) != sub_tab:
				continue
			shown += 1
			var tgt := RouteQueue.current_target(qs_id)
			var tgt_node := DataDB.node_of(tgt)
			var is_pinned := gs.tracked_quest_id == qs_id
			var bias_tag := " ★추천(+15%)" if RouteQueue.is_hero_recommended(q) else ""
			var pin_tag := "【추적 중】 " if is_pinned else ""
			var p := _add_card_row("%s[%d등급] %s%s\n다음 목적지: %s" % [pin_tag, int(q.get("tier", 1)), q["name"], bias_tag, _target_text(tgt)], Assets.ui_icon("quest"))
			var pin_b := Button.new()
			pin_b.text = "★ 추적 중" if is_pinned else "추적 핀"
			pin_b.modulate = Color(1.15, 1.0, 0.55) if is_pinned else Color(1, 1, 1)
			pin_b.pressed.connect(func():
				RouteQueue.set_tracked_quest("" if is_pinned else qs_id)
				refresh())
			p.add_child(pin_b)
			var map_b := Button.new()
			map_b.text = "지도에서 보기"
			map_b.pressed.connect(func():
				RouteQueue.set_tracked_quest(qs_id)
				close()
				track_on_map.emit(tgt_node))
			p.add_child(map_b)
			if q.get("ready", false) and q.has("hidden_boss") and not Dictionary(q["hidden_boss"]).is_empty():
				var here_hb := tgt_node == gs.current_node
				var hb_b := Button.new()
				hb_b.text = "🐉 숨은 보스 결전"
				hb_b.disabled = not here_hb
				hb_b.tooltip_text = "" if here_hb else "%s 도착 후 시작 가능" % DataDB.display_name(tgt_node)
				hb_b.pressed.connect(func():
					close()
					start_hidden_boss_requested.emit(q["hidden_boss"], qs_id))
				p.add_child(hb_b)
			elif q.get("ready", false):
				var here := tgt_node == gs.current_node
				var fb := Button.new()
				fb.text = "⚔ 결전 시작"
				fb.disabled = not here
				fb.pressed.connect(func():
					close()
					start_instance_requested.emit(String(q["reward"]["instance"]), qs_id))
				p.add_child(fb)
			if String(q.get("type", "")) != "hero_mandatory":
				var ab := Button.new()
				ab.text = "포기(초기화)"
				ab.pressed.connect(func():
					RouteQueue.fail_quest(qs_id)
					refresh())
				p.add_child(ab)
	return shown


## 수락할 수 있는 퀘스트. 붙인 카드 수를 돌려준다
func _quest_cards_available() -> int:
	var gs := GameState
	var shown := 0
	var unknown_n := 0
	if quest_status in ["all", "avail"]:
		for q2 in RouteQueue.available_quests():
			var q2_id := String(q2["id"])
			if gs.active_quests.has(q2_id) or (q2_id in gs.completed_quests):
				continue
			if QuestJournalModal.cat_of(q2) != sub_tab:
				continue
			var lock := RouteQueue.lock_reason(q2)
			if hide_locked_quests and lock != "":
				continue
			var rt0: Array = q2.get("route", [])
			var known: bool = gs.unlocked_quests.has(q2_id) or (not rt0.is_empty() and gs.visited_nodes.has(String(rt0[0])))  # 소문으로 들었거나 그 고장을 지나 본 의뢰만
			if not known:
				unknown_n += 1
				continue
			shown += 1
			var start_nm := DataDB.display_name(String(rt0[0])) if not rt0.is_empty() else ""
			var rec_tag := " ★추천(+15%)" if RouteQueue.is_hero_recommended(q2) else ""
			var p := _add_card_row("[%d등급] %s%s  [출발: %s]\n동선은 맡은 뒤 이야기로 알게 됩니다%s" % [int(q2["tier"]), q2["name"], rec_tag, start_nm, "" if lock == "" else "\n✕ " + lock], Assets.ui_icon("quest"))
			if String(q2.get("summary", "")) != "":
				p.tooltip_text = String(q2["summary"])
			# 수락은 게시판·시작 장소에서만 한다. 장부는 어디서 받는지 보여 주기만 한다
			if not q2.get("route", []).is_empty():
				var mb := Button.new()
				mb.text = "지도에서 보기"
				var start_id := String(q2["route"][0])
				mb.pressed.connect(func():
					close()
					track_on_map.emit(start_id))
				p.add_child(mb)
		if unknown_n > 0:
			_add_card_row("？ 아직 알려지지 않은 의뢰 %d건\n주막 소문이나 사람들의 이야기, 길 위의 발견으로 알게 됩니다" % unknown_n, Assets.act_icon("unknown"))
	return shown


## 무역 의뢰와 현상수배. 붙인 카드 수를 돌려준다
func _quest_cards_trade() -> int:
	var gs := GameState
	var shown := 0
	if sub_tab == "trade" and quest_status in ["all", "active", "avail"]:
		for tq in TradeSystem.known_trade_quests():
			var st := TradeSystem.quest_state(tq)
			if quest_status == "active" and st != "accepted":
				continue
			if quest_status == "avail" and st != "":
				continue
			if st == "done":
				continue
			shown += 1
			var status_lbl := "진행 중" if st == "accepted" else "수락 가능 (출발지 방문 확인)"
			var t_row := _add_card_row("[무역 · %s] %s — %s ×%d\n%s → %s" % [
				status_lbl, String(tq.get("name", tq["id"])), DataDB.display_name(String(tq["item"])), int(tq["qty"]),
				DataDB.display_name(String(tq["from"])), DataDB.display_name(String(tq["to"]))
			], Assets.any_icon(String(tq["item"])))
			var tmb := Button.new()
			tmb.text = "지도에서 보기"
			var tnode := String(tq["to"] if st == "accepted" else tq["from"])
			tmb.pressed.connect(func():
				close()
				track_on_map.emit(tnode))
			t_row.add_child(tmb)
		for h in (SideSystems.hauls() if quest_status != "avail" else []):
			shown += 1
			var h_row := _add_card_row("[무역 · 진행 중] %s\n남은 날 %d일 · 짐 무게 %d · %d냥" % [
				String(h["title"]), int(h["expire"]) - gs.day(), int(h["load_weight"]), int(h["money"])], Assets.any_icon(String(h["item"])))
			var hb := Button.new()
			hb.text = "지도에서 보기"
			var hnode := String(h["target_id"])
			hb.pressed.connect(func():
				close()
				track_on_map.emit(hnode))
			h_row.add_child(hb)
		for b in gs.bounties:
			shown += 1
			_add_card("[포도청 현상수배] %s ×%d (%d/%d) — 명성 %d · %d냥" % [
				DataDB.display_name(String(b["enemy"])), int(b["count"]), int(b["killed"]), int(b["count"]), int(b["rep"]), int(b["money"])
			], Assets.ui_icon("quest"))
	return shown


## 끝낸 퀘스트. 붙인 카드 수를 돌려준다
func _quest_cards_done() -> int:
	var gs := GameState
	var shown := 0
	if quest_status in ["all", "done"]:
		for qid in gs.completed_quests:
			var qrow := DataDB.get_row(String(qid))
			if sub_tab != "main" and not qrow.is_empty() and QuestJournalModal.cat_of(qrow) != sub_tab:
				continue
			if quest_status == "all" and sub_tab != "done" and gs.completed_quests.size() > 8:
				continue
			shown += 1
			_add_card("✔ " + DataDB.display_name(String(qid)))
	return shown


func _add_card(text: String, icon: Texture2D = null) -> void:
	_add_card_row(text, icon)


func _add_card_row(text: String, icon: Texture2D = null) -> HBoxContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.89, 0.92)
	sb.border_color = Color(0.55, 0.4, 0.22, 0.5)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	if icon:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.custom_minimum_size = Vector2(44, 44)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 20)
	h.add_child(l)
	body_box.add_child(p)
	return h
