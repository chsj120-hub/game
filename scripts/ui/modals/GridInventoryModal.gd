class_name GridInventoryModal
extends Control
## 상점 · 매각 · 배낭 공용 56px 아이콘 격자 모달.
## 버튼 텍스트에 아이템명을 그대로 유지해 키보드/자동 테스트 호환성도 보장한다.

const TIER_COLORS := {
	1: Color(0.55, 0.5, 0.42),
	2: Color(0.25, 0.6, 0.35),
	3: Color(0.22, 0.48, 0.78),
	4: Color(0.58, 0.3, 0.74),
	5: Color(0.88, 0.64, 0.15),
}

var mode: String = "shop"   ## shop | sell | bag
var qty_step: int = 1       ## 1 | 5
var cat_filter: String = "all"
var title_lbl: Label
var info_lbl: Label
var weight_bar: ProgressBar
var qty_btn: Button
var auto_btn: Button
var grid: GridContainer
var filter_row: HBoxContainer
var _cat_btns: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(260, 24)
	panel.size = Vector2(1400, 676)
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
	qty_btn = Button.new()
	qty_btn.custom_minimum_size = Vector2(110, 40)
	qty_btn.pressed.connect(_toggle_qty)
	head.add_child(qty_btn)
	auto_btn = Button.new()
	auto_btn.custom_minimum_size = Vector2(170, 40)
	auto_btn.pressed.connect(_on_extra_action)
	head.add_child(auto_btn)
	var close_b := Button.new()
	close_b.text = "닫기 ✕"
	close_b.custom_minimum_size = Vector2(110, 40)
	close_b.pressed.connect(close)
	head.add_child(close_b)

	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 16)
	v.add_child(sub)
	info_lbl = Label.new()
	info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_lbl.add_theme_font_size_override("font_size", 17)
	sub.add_child(info_lbl)
	weight_bar = ProgressBar.new()
	weight_bar.custom_minimum_size = Vector2(280, 22)
	weight_bar.show_percentage = true
	sub.add_child(weight_bar)

	filter_row = HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	v.add_child(filter_row)
	for f in [["all", "전체"], ["specialty", "특산"], ["food", "식량"], ["equip", "장비·도구"], ["mat", "재료·약초"]]:
		var fb := Button.new()
		fb.text = f[1]
		fb.custom_minimum_size = Vector2(110, 34)
		fb.pressed.connect(_set_filter.bind(f[0]))
		filter_row.add_child(fb)
		_cat_btns[f[0]] = fb

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1300, 460)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	hide()


func open_shop() -> void:
	mode = "shop"
	cat_filter = "all"
	refresh()
	show()
	move_to_front()


func open_sell() -> void:
	mode = "sell"
	cat_filter = "all"
	refresh()
	show()
	move_to_front()


func open_bag() -> void:
	mode = "bag"
	cat_filter = "all"
	refresh()
	show()
	move_to_front()


func close() -> void:
	hide()


func _toggle_qty() -> void:
	qty_step = 5 if qty_step == 1 else 1
	refresh()


func _set_filter(f: String) -> void:
	cat_filter = f
	refresh()


func _on_extra_action() -> void:
	if mode == "bag":
		GameState.auto_eat = not GameState.auto_eat
		refresh()
	elif mode == "sell":
		var worn := GameState.equipped.values() + GameState.life_gear.values()
		for id in GameState.inventory.keys():
			var sid := String(id)
			if sid in worn:
				continue
			if DataDB.sheet_of(sid) == "03_specialties.json:specialties":
				continue
			var r := DataDB.get_row(sid)
			if r.has("effect") or r.has("satiety"):
				continue
			TradeSystem.sell(sid, GameState.count(sid))
		refresh()


func _match_filter(id: String) -> bool:
	if cat_filter == "all":
		return true
	var sh := DataDB.sheet_of(id)
	match cat_filter:
		"specialty": return sh == "03_specialties.json:specialties"
		"food": return sh in ["04_food_staples.json:foods", "11_food_recipes.json:recipes", "09_herbal_recipes.json:recipes"]
		"equip": return sh in ["02_equipment.json:items", "06_life_gear.json:life_gear", "07_mounts.json:mounts", "08_capture_tools.json:tools", "15_recipe_books.json:books", "16_mojak_gear.json:mojak"]
		"mat": return sh in ["05_materials.json:materials", "10_herbs.json:herbs"]
	return true


func refresh() -> void:
	var gs := GameState
	for c in grid.get_children():
		c.queue_free()
	for fk in _cat_btns.keys():
		(_cat_btns[fk] as Button).modulate = Color(1.2, 1.05, 0.7) if fk == cat_filter else Color(1, 1, 1)
	var cw := gs.carry_weight()
	var cap := maxf(1.0, gs.carry_capacity())
	weight_bar.max_value = cap
	weight_bar.value = minf(cw, cap)
	qty_btn.visible = mode in ["shop", "sell"]
	qty_btn.text = "수량 ×%d" % qty_step

	match mode:
		"shop":
			title_lbl.text = "%s 상점 (보유 %d냥)" % [DataDB.display_name(gs.current_node), gs.money]
			var fairs := MarketEventSystem.active_fairs(gs.current_node)
			var fair_txt := " · 【%s】" % String(fairs[0]["name"]) if not fairs.is_empty() else ""
			info_lbl.text = "엽전 %d냥 · 짐 무게 %.1f / %.0f%s" % [gs.money, cw, cap, fair_txt]
			auto_btn.hide()
			for s in TradeSystem.shop_list():
				var sid := String(s["id"])
				if not _match_filter(sid):
					continue
				var pr := int(s["price"])
				var st := int(s["stock"])
				var lock := String(s["lock"])
				var txt := "%s — %d냥 (재고 %d)" % [s["name"], pr, st]
				if lock != "":
					txt += "\n✕ " + lock
				var dis := lock != "" or gs.money < pr
				_add_cell(sid, txt, dis, func():
					TradeSystem.buy(s, qty_step)
					refresh())
		"sell":
			title_lbl.text = "매각 (%s 시세 · 보유 %d냥)" % [DataDB.display_name(gs.current_region), gs.money]
			info_lbl.text = "원산지에서 멀수록 높은 값! 같은 품목을 많이 팔면 포화로 값이 내려갑니다."
			auto_btn.show()
			auto_btn.text = "일괄 매각(특산·소비 제외)"
			var worn := gs.equipped.values() + gs.life_gear.values()
			for id in gs.inventory.keys():
				var sid := String(id)
				if sid in worn or not _match_filter(sid):
					continue
				var cnt := gs.count(sid)
				var sp := TradeSystem.sell_price(sid)
				var fresh := " · 신선 %d%%" % int(gs.freshness[sid]) if gs.freshness.has(sid) else ""
				var txt := "%s ×%d — 개당 %d냥%s" % [gs.item_display_name(sid), cnt, sp, fresh]
				if DataDB.sheet_of(sid) == "03_specialties.json:specialties":
					var sm := TradeSystem.saturation_mult(sid)
					if sm < 0.999:
						txt += "\n포화 −%d%%" % int(round((1.0 - sm) * 100))
				_add_cell(sid, txt, false, func():
					TradeSystem.sell(sid, mini(qty_step, gs.count(sid)))
					refresh())
		"bag":
			title_lbl.text = "배낭 (보유 %d냥)" % gs.money
			info_lbl.text = "포만 %d · 짐 무게 %.1f / %.0f · 자동 섭취 %s" % [int(gs.satiety), cw, cap, "켜짐" if gs.auto_eat else "꺼짐"]
			auto_btn.show()
			auto_btn.text = "자동 섭취: " + ("켜짐" if gs.auto_eat else "꺼짐")
			var ids := gs.inventory.keys()
			ids.sort_custom(func(a, b): return int(DataDB.get_row(a).get("tier", 1)) > int(DataDB.get_row(b).get("tier", 1)))
			for id in ids:
				var sid := String(id)
				if not _match_filter(sid):
					continue
				var r := DataDB.get_row(sid)
				var usable := r.has("effect") or r.has("satiety")
				var fresh := " · 신선 %d%%" % int(gs.freshness[sid]) if gs.freshness.has(sid) else ""
				var txt := "[%d등급] %s ×%d%s\n%s" % [int(r.get("tier", 1)), gs.item_display_name(sid), gs.count(sid), fresh, "사용 가능" if usable else "무게 %.1f" % gs.item_weight(sid)]
				_add_cell(sid, txt, not usable, func():
					CraftingSystem.use_consumable(sid)
					refresh())


func _add_cell(id: String, text: String, disabled: bool, cb: Callable) -> void:
	var row := DataDB.get_row(id)
	var tier := clampi(int(row.get("tier", 1)), 1, 5)
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(420, 74)
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 15)
	var ic := Assets.any_icon(id)
	if ic:
		b.icon = ic
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 52)
	var tc: Color = TIER_COLORS.get(tier, Color(0.55, 0.5, 0.42))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.95, 0.87, 0.96) if not disabled else Color(0.84, 0.81, 0.75, 0.7)
	sb.border_color = tc
	sb.set_border_width_all(2)
	sb.border_width_left = 7
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = Color(1.0, 0.88, 0.62, 0.98)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_stylebox_override("disabled", sb)
	b.pressed.connect(cb)
	grid.add_child(b)
