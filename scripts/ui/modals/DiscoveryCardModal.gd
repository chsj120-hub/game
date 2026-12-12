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
