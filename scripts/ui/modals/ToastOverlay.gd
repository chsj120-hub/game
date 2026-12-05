class_name ToastOverlay
extends Control
## 상단 한지 쪽지 토스트 알림 + 중요 선택 확인 모달.

var stack: VBoxContainer
var confirm_layer: ColorRect
var confirm_box: PanelContainer
var confirm_title: Label
var confirm_body: Label
var _confirm_cb: Callable = Callable()
var last_toast: String = ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack = VBoxContainer.new()
	stack.position = Vector2(610, 18)
	stack.custom_minimum_size = Vector2(700, 0)
	stack.add_theme_constant_override("separation", 8)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stack)
	_build_confirm()


func _build_confirm() -> void:
	confirm_layer = ColorRect.new()
	confirm_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirm_layer.color = Color(0, 0, 0, 0.45)
	confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_layer.hide()
	add_child(confirm_layer)
	confirm_box = PanelContainer.new()
	confirm_box.position = Vector2(660, 320)
	confirm_box.size = Vector2(600, 260)
	confirm_box.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	confirm_layer.add_child(confirm_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	confirm_box.add_child(v)
	confirm_title = Label.new()
	Assets.title(confirm_title, 28)
	confirm_title.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	v.add_child(confirm_title)
	confirm_body = Label.new()
	confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_body.custom_minimum_size = Vector2(520, 80)
	confirm_body.add_theme_font_size_override("font_size", 18)
	v.add_child(confirm_body)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(hb)
	var no_b := Button.new()
	no_b.text = "취소"
	no_b.custom_minimum_size = Vector2(120, 44)
	no_b.pressed.connect(func(): confirm_layer.hide())
	hb.add_child(no_b)
	var yes_b := Button.new()
	yes_b.text = "확인"
	yes_b.custom_minimum_size = Vector2(120, 44)
	yes_b.pressed.connect(_on_yes)
	hb.add_child(yes_b)


func show_toast(text: String, tone: String = "info") -> void:
	last_toast = text
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	while stack.get_child_count() >= 3:
		var old := stack.get_child(0)
		stack.remove_child(old)
		old.queue_free()
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = {"gold": Color(0.88, 0.65, 0.18), "warn": Color(0.78, 0.24, 0.18)}.get(tone, Color(0.45, 0.3, 0.14))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.94, 0.85, 0.96)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.border_width_left = 8
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(660, 0)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Assets.UI_INK)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(lbl)
	stack.add_child(card)
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(card, "modulate:a", 0.0, 0.35)
	tw.tween_callback(card.queue_free)


func ask_confirm(title: String, body: String, on_yes: Callable) -> void:
	confirm_title.text = title
	confirm_body.text = body
	_confirm_cb = on_yes
	confirm_layer.show()
	confirm_layer.move_to_front()


func _on_yes() -> void:
	confirm_layer.hide()
	if _confirm_cb.is_valid():
		_confirm_cb.call()
