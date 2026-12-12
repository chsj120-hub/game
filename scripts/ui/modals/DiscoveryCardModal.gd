class_name DiscoveryCardModal
extends Control
## 국가유산 발견 팝업 + 3택 보상 카드(실사용 / 관아·향교 기증 / 골동상·암시장 매각).

signal resolved(her_id: String, choice: String)

var cur_id: String = ""
var title_lbl: Label
var sub_lbl: Label
var icon_rect: TextureRect
var desc_lbl: Label
var cards_row: HBoxContainer
var extra_row: HBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.62)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(424, 42)
	panel.size = Vector2(1400, 640)
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	icon_rect = TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(96, 96)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(icon_rect)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	title_lbl = Label.new()
	Assets.title(title_lbl, 34)
	title_lbl.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	hv.add_child(title_lbl)
	sub_lbl = Label.new()
	sub_lbl.add_theme_font_size_override("font_size", 22)
	sub_lbl.add_theme_color_override("font_color", Color(0.35, 0.22, 0.1))
	hv.add_child(sub_lbl)
	desc_lbl = Label.new()
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(1280, 62)
	desc_lbl.add_theme_font_size_override("font_size", 22)
	v.add_child(desc_lbl)
	cards_row = HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 16)
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cards_row)
	extra_row = HBoxContainer.new()
	extra_row.add_theme_constant_override("separation", 12)
	extra_row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(extra_row)
	hide()


func open_heritage(her_id: String) -> void:
	cur_id = her_id
	var h := DataDB.get_row(her_id)
	var pv := HeritageSystem.preview(her_id)
	var tier := int(h.get("tier", 1))
	var stars := "★".repeat(clampi(tier, 1, 5))
	title_lbl.text = "【발견!】 %s  %s" % [String(h.get("name", her_id)), stars]
	var rw_id := String(h.get("reward", ""))
	var pd: Dictionary = h.get("public_data", {})
	var src := " · 출처: %s (%s)" % [pd.get("provider", ""), pd.get("license", "")] if not pd.is_empty() else ""
	sub_lbl.text = "%d등급 · 획득: %s %s%s" % [tier, HeritageSystem.reward_type_label(HeritageSystem.reward_type(h)), DataDB.display_name(rw_id), src]
	var gap_txt := ""
	if float(pv["rank_gap"]) > 1.0:
		gap_txt = " — 윗등급 선행 발견 보너스!"
	elif float(pv["rank_gap"]) < 1.0:
		gap_txt = " — 신분보다 낮은 유산이라 감쇠"
	var body := String(h.get("desc", h.get("note", "")))
	desc_lbl.text = "%s\n답사 명성 +%d (신분 격차 배율 ×%.2f%s)" % [body, int(pv["discovery"]), float(pv["rank_gap"]), gap_txt]
	var ic := Assets.any_icon(rw_id)
	if ic == null:
		ic = Assets.heritage_icon(her_id)
	if ic == null:
		ic = Assets.ui_icon("codex")
	icon_rect.texture = ic

	for c in cards_row.get_children():
		c.queue_free()
	for c in extra_row.get_children():
		c.queue_free()

	_add_card(
		"실사용 · 소장",
		"발견한 보상을 내 행장에\n바로 장착하거나 비전서에 등록합니다.\n탐험과 전투에 직접 도움이 됩니다.",
		"[선택 1] 실사용",
		"",
		Color(0.24, 0.45, 0.65),
		func(): _pick("use")
	)
	_add_card(
		"관아 · 향교 봉납",
		"고을 관아나 향교에 정식 기증해\n기대 명성 약 +%d 을 얻습니다.\n도 명성과 신분 승급에 유리합니다." % int(pv["reputation"]),
		"[선택 2] 관아·향교 기증",
		String(pv["donate"]),
		Color(0.28, 0.55, 0.34),
		func(): _pick("donate")
	)
	var sell_err := String(pv["sell"])
	if sell_err == "" and not DataDB.node_has(GameState.current_node, "antique"):
		sell_err = "이 고을에 골동상이 없습니다"
	_add_card(
		"골동상 매각",
		"고을 골동상에 넘겨\n기대 엽전 약 +%d냥 을 받습니다.\n즉시 교역 자금을 마련할 때 좋습니다." % int(pv["money"]),
		"[선택 3] 골동상 매각",
		sell_err,
		Color(0.75, 0.52, 0.16),
		func(): _pick("sell")
	)

	if pv["black_market"]:
		var bm := Button.new()
		bm.text = "[선택 3′] 암시장 매각 — 약 %d냥 (×1.25 · 적발 위험 10%%)" % int(pv["money"] * 1.25)
		bm.custom_minimum_size = Vector2(460, 44)
		bm.pressed.connect(func(): _pick("sell_black"))
		extra_row.add_child(bm)
	var hold := Button.new()
	hold.text = "나중에 결정 (보관)"
	hold.custom_minimum_size = Vector2(220, 44)
	hold.pressed.connect(close)
	extra_row.add_child(hold)

	show()
	move_to_front()
	if IntroView.HERITAGE_CLIPS.has(her_id):  # 팝업을 앞으로 가져온 뒤에 틀어야 영상이 위에 온다
		IntroView.cutscene([IntroView.HERITAGE_CLIPS[her_id]], her_id)


func _add_card(head_txt: String, body_txt: String, btn_txt: String, disabled_reason: String, accent: Color, cb: Callable) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.89, 0.98)
	sb.border_color = accent
	sb.set_border_width_all(3)
	sb.border_width_top = 8
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var h := Label.new()
	h.text = head_txt
	Assets.title(h, 30)
	h.add_theme_color_override("font_color", accent.darkened(0.2))
	v.add_child(h)
	var b := Label.new()
	b.text = body_txt
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 22)
	v.add_child(b)
	if disabled_reason != "":
		var r := Label.new()
		r.text = "✕ " + disabled_reason
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.add_theme_font_size_override("font_size", 19)
		r.add_theme_color_override("font_color", Color(0.7, 0.18, 0.15))
		v.add_child(r)
	var btn := Button.new()
	btn.text = btn_txt
	btn.disabled = disabled_reason != ""
	btn.custom_minimum_size = Vector2(0, 48)
	btn.add_theme_font_size_override("font_size", 23)
	btn.pressed.connect(cb)
	v.add_child(btn)
	cards_row.add_child(card)


func _pick(choice: String) -> void:
	close()
	resolved.emit(cur_id, choice)


func close() -> void:
	hide()
