class_name InventoryShop
extends RefCounted
## 상점 사고팔기·정렬 화면 (GridInventoryModal 에서 분리).


static func _fill_keeper(host, t: Dictionary) -> void:
	var color: Color = t["color"]
	var size_ = Vector2(300, 500)
	var back = TextureRect.new()
	back.texture = Assets.tex("res://assets/scenes/facility/%s.png" % t["bg"])
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.size = size_
	back.modulate = Color(0.82, 0.82, 0.82)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.keeper.add_child(back)
	var wash = ColorRect.new()
	wash.color = Color(color, 0.28)
	wash.size = size_
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.keeper.add_child(wash)
	var who = TextureRect.new()
	who.texture = Assets.portrait(String(t["npc"]))
	who.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	who.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	who.position = Vector2(10, 108)
	who.size = Vector2(280, 350)
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.keeper.add_child(who)
	var lines: Array = ShopShelf.lines_of(t, String(DataDB.get_row(GameState.current_node).get("type", "")))
	var bubble = Button.new()
	bubble.text = String(lines[host.keeper_line % lines.size()])
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.tooltip_text = "누르면 다른 말을 합니다"
	bubble.position = Vector2(10, 10)
	bubble.size = Vector2(280, 96)
	bubble.add_theme_font_size_override("font_size", 20)
	var bsb = host._flat(Color(1.0, 0.98, 0.92, 0.96), color, 3)
	bsb.set_content_margin_all(10)
	for k in ["normal", "hover", "pressed"]:
		bubble.add_theme_stylebox_override(k, bsb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bubble.add_theme_color_override(k, Color(0.22, 0.12, 0.03))
	bubble.pressed.connect(func():
		host.keeper_line += 1
		host.refresh())
	host.keeper.add_child(bubble)
	var plate = Label.new()
	plate.text = String(t["keeper"])
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Assets.title(plate, 24)
	plate.add_theme_color_override("font_color", Color(1, 0.94, 0.78))
	plate.add_theme_stylebox_override("normal", host._flat(color.darkened(0.2), Color(1.0, 0.86, 0.5), 3))
	plate.position = Vector2(60, 452)
	plate.size = Vector2(180, 42)
	host.keeper.add_child(plate)
	var frame = Panel.new()
	frame.add_theme_stylebox_override("panel", host._flat(Color(0, 0, 0, 0), color, 6))
	frame.size = size_
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.keeper.add_child(frame)


static func _fill_shop(host) -> void:
	var list = ShopShelf.list_at(host.shop_fac)
	host._build_filters(list.map(func(e): return String(e["id"])))
	var shown = list.filter(func(e): return host.cat_filter == "all" or host._category(String(e["id"])) == host.cat_filter)
	host.empty_lbl.visible = shown.is_empty()
	host.empty_lbl.text = "지금 이 가게에는 팔 물건이 없습니다."
	var cur = {}
	for e in shown:
		if String(e["id"]) == host.sel:
			cur = e
	if cur.is_empty() and not shown.is_empty():
		cur = shown[0]
		var free0: float = GameState.carry_capacity() - GameState.carry_weight()
		for e in shown:  # 처음엔 짐에 들어가는 물건부터 골라 둔다
			if String(e["lock"]) == "" and GameState.item_weight(String(e["id"])) <= free0:
				cur = e
				break
		host.sel = String(cur["id"])
	for e in shown:
		var sid = String(e["id"])
		var locked = String(e["lock"]) != ""
		var tip = "%s\n%d냥 · 재고 %d" % [e["name"], int(e["price"]), int(e["stock"])]
		if locked:
			tip += "\n✕ " + String(e["lock"])
		host._add_cell(sid, String(e["name"]), "%d냥" % int(e["price"]), tip, host._select.bind(sid), sid == host.sel, false, locked)
	if cur.is_empty():
		return
	var pr = int(cur["price"])
	var lock = String(cur["lock"])
	var mx = maxi(1, mini(int(cur["stock"]), floori(float(GameState.money) / maxi(1, pr))))
	# 짐 한도: 들 수 있는 만큼만 산다(탈것은 짐 한도를 늘려 주므로 예외)
	var wt: float = GameState.item_weight(String(cur["id"]))
	var free_w: float = GameState.carry_capacity() - GameState.carry_weight()
	var by_w: int = 9999
	if wt > 0.0 and DataDB.sheet_of(String(cur["id"])) != "07_mounts.json:mounts":
		by_w = maxi(0, floori(free_w / wt + 0.0001))
	var bag_full: bool = by_w < 1
	if not bag_full:
		mx = maxi(1, mini(mx, by_w))
	host.qty = clampi(host.qty, 1, mx)
	host._detail_head(String(cur["id"]), String(cur["name"]), "재고 %d · 가진 것 %d" % [int(cur["stock"]), GameState.count(String(cur["id"]))])
	if lock != "":
		host._detail_text("✕ " + lock, Color(0.65, 0.15, 0.05))
		return
	host._detail_text("짐 %.1f / %.0f (여유 %.1f)" % [GameState.carry_weight(), GameState.carry_capacity(), maxf(0.0, free_w)], Color(0.4, 0.3, 0.15), 19)
	if bag_full:
		host._detail_text("✕ 짐이 가득 찼습니다. 먼저 팔거나 내려놓으세요.", Color(0.65, 0.15, 0.05))
		return
	host._qty_row(mx)
	host._detail_text("%d냥" % (pr * host.qty), Color(0.2, 0.1, 0.02), 28)
	host._action("사기" if GameState.money >= pr else "엽전이 모자랍니다", GameState.money < pr, func():
		TradeSystem.buy(cur, host.qty)
		host.refresh())


static func _fill_sell(host) -> void:
	var gs = GameState
	var worn = gs.equipped.values() + gs.life_gear.values()
	var relics = host._relic_items()  # 유물은 골동상의 [유물 매각]으로만
	var ids = gs.inventory.keys().filter(func(i): return not (i in worn) and not (i in relics))
	host._build_filters(ids)
	var shown = ids.filter(func(i): return host.cat_filter == "all" or host._category(String(i)) == host.cat_filter)
	host.empty_lbl.visible = shown.is_empty()
	host.empty_lbl.text = "팔 물건이 없습니다."
	if not (host.sel in shown):
		host.sel = String(shown[0]) if not shown.is_empty() else ""
	for id in shown:
		var sid = String(id)
		var sp = TradeSystem.sell_price(sid)
		host._add_cell(sid, gs.item_display_name(sid), "×%d" % gs.count(sid), "%s ×%d\n개당 %d냥" % [gs.item_display_name(sid), gs.count(sid), sp], host._select.bind(sid), sid == host.sel)
	if host.sel == "":
		return
	var have = gs.count(host.sel)
	host.qty = clampi(host.qty, 1, maxi(1, have))
	var note = "개당 %d냥" % TradeSystem.sell_price(host.sel)
	if gs.freshness.has(host.sel):
		note += " · 신선 %d%%" % int(gs.freshness[host.sel])
	var sm = TradeSystem.saturation_mult(host.sel)
	if sm < 0.999:
		note += " · 많이 팔아 −%d%%" % int(round((1.0 - sm) * 100))
	host._detail_head(host.sel, gs.item_display_name(host.sel), note)
	host._qty_row(have)
	host._detail_text("약 %d냥" % (TradeSystem.sell_price(host.sel) * host.qty), Color(0.2, 0.1, 0.02), 28)
	var sid2 = host.sel
	host._action("팔기", false, func():
		TradeSystem.sell(sid2, mini(host.qty, GameState.count(sid2)))
		host.refresh())


## 정렬 키 값(같으면 이름순으로 안정되게)
static func _sort_value(host, id: String) -> Variant:
	var gs = GameState
	match host.bag_sort:
		"cat":
			var order = ["specialty", "food", "equip", "book", "mat", "misc"]
			return order.find(host._category(id))
		"weight": return gs.item_weight(id)
		"total_w": return gs.item_weight(id) * gs.count(id)
		"name": return gs.item_display_name(id)
		"count": return gs.count(id)
		"price": return int(DataDB.get_row(id).get("price", 0))
	return host._tier(id)


static func _build_sort_row(host) -> void:
	host._clear(host.sort_row)
	host.sort_row.visible = host.mode == "bag"
	if host.mode != "bag":
		return
	var lbl = Label.new()
	lbl.text = "정렬"
	host.sort_row.add_child(lbl)
	for s in host.SORTS:
		var b = host._btn(String(s[1]), 84, func():
			if host.bag_sort == String(s[0]):
				host.bag_desc = not host.bag_desc  # 같은 기준을 다시 누르면 방향 뒤집기
			else:
				host.bag_sort = String(s[0])
				host.bag_desc = String(s[0]) != "name" and String(s[0]) != "cat"
			host.refresh())
		b.custom_minimum_size = Vector2(84, 36)
		host._mark(b, host.bag_sort == String(s[0]))
		host.sort_row.add_child(b)
	var dir = host._btn("▼ 큰 것부터" if host.bag_desc else "▲ 작은 것부터", 130, func():
		host.bag_desc = not host.bag_desc
		host.refresh())
	dir.custom_minimum_size = Vector2(130, 36)
	host.sort_row.add_child(dir)
	var sp = Control.new()
	sp.custom_minimum_size = Vector2(18, 1)
	host.sort_row.add_child(sp)
	var tb = host._btn("등급 전체" if host.bag_tier == 0 else "%d등급만" % host.bag_tier, 100, func():
		host.bag_tier = (host.bag_tier + 1) % 6
		host.sel = ""
		host.refresh())
	tb.custom_minimum_size = Vector2(100, 36)
	tb.tooltip_text = "누를 때마다 전체 → 1등급 → … → 5등급"
	host._mark(tb, host.bag_tier != 0)
	host.sort_row.add_child(tb)
	var ub = host._btn("쓸 수 있는 것만" if host.bag_usable_only else "쓸 수 있는 것: 모두", 150, func():
		host.bag_usable_only = not host.bag_usable_only
		host.sel = ""
		host.refresh())
	ub.custom_minimum_size = Vector2(150, 36)
	host._mark(ub, host.bag_usable_only)
	host.sort_row.add_child(ub)
