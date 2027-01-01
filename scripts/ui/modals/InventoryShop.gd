class_name InventoryShop
extends RefCounted
## 상점 사고팔기·정렬 화면 (GridInventoryModal 에서 분리).


static func _fill_keeper(host, t: Dictionary) -> void:
	var color: Color = t["color"]
	var size_ = Vector2(300, 214)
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
	who.position = Vector2(4, 86)
	who.size = Vector2(130, 126)
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.keeper.add_child(who)
	var lines: Array = ShopShelf.lines_of(t, String(DataDB.get_row(GameState.current_node).get("type", "")))
	var bubble = Button.new()
	bubble.text = String(lines[host.keeper_line % lines.size()])
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.tooltip_text = "누르면 다른 말을 합니다"
	bubble.position = Vector2(10, 6)
	bubble.size = Vector2(280, 76)
	bubble.add_theme_font_size_override("font_size", 17)
	var bsb = host._flat(Color(1.0, 0.98, 0.92, 0.96), UiKit.LINE, 2)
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
	Assets.title(plate, 21)
	plate.add_theme_color_override("font_color", UiKit.CREAM)
	plate.add_theme_stylebox_override("normal", UiKit.box(UiKit.SHADE, UiKit.LINE, 2, 4, 6, 4))
	plate.position = Vector2(140, 150)
	plate.size = Vector2(154, 40)
	host.keeper.add_child(plate)
	var frame = Panel.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(Color(0, 0, 0, 0), UiKit.LINE, 3, 4, 0, 0))
	frame.size = size_
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.keeper.add_child(frame)


static func _fill_shop(host) -> void:
	var list = ShopShelf.list_at(host.shop_fac)
	var entries := {}
	for e in list:
		entries[String(e["id"])] = e
	var cart: Dictionary = host.cart_buy
	for cid in cart.keys():  # 가게에 없어진 물건은 거래창에서 뺀다
		if not entries.has(String(cid)):
			cart.erase(cid)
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
		var inc: int = int(cart.get(sid, 0))
		host._add_cell(sid, String(e["name"]), ("%d냥" % int(e["price"])) if inc == 0 else "담음 ×%d" % inc, tip, host._select.bind(sid), sid == host.sel, inc > 0, locked)
	if cur.is_empty():
		return
	var pr = int(cur["price"])
	var lock = String(cur["lock"])
	var cid2: String = String(cur["id"])
	var inc2: int = int(cart.get(cid2, 0))
	var tot: Dictionary = buy_totals(host, list)
	# 거래창에 이미 담은 것을 뺀 나머지 한도: 재고 · 엽전 · 짐
	var money_left: int = GameState.money - int(tot["money"])
	var mx: int = mini(int(cur["stock"]) - inc2, floori(float(money_left) / maxi(1, pr)))
	var wt: float = GameState.item_weight(cid2)
	var free_w: float = GameState.carry_capacity() - GameState.carry_weight() - float(tot["weight"])
	var by_w: int = 9999
	if wt > 0.0 and DataDB.sheet_of(cid2) != "07_mounts.json:mounts":
		by_w = maxi(0, floori(free_w / wt + 0.0001))
	var bag_full: bool = by_w < 1
	mx = maxi(0, mini(mx, by_w))
	host.qty = clampi(host.qty, 1, maxi(1, mx))
	host._detail_head(cid2, String(cur["name"]), "재고 %d · 가진 것 %d%s" % [int(cur["stock"]), GameState.count(cid2), (" · 담음 %d" % inc2) if inc2 > 0 else ""])
	if lock != "":
		host._detail_text("✕ " + lock, Color(0.65, 0.15, 0.05))
		return
	host._detail_text("짐 %.1f / %.0f (여유 %.1f)" % [GameState.carry_weight() + float(tot["weight"]), GameState.carry_capacity(), maxf(0.0, free_w)], Color(0.4, 0.3, 0.15), 19)
	if bag_full:
		host._detail_text("✕ 더 담을 수 없습니다(짐이 가득 찼거나 엽전·재고가 모자랍니다).", Color(0.65, 0.15, 0.05), 18)
		return
	host._qty_row(mx)
	host._detail_text("%d냥" % (pr * host.qty), Color(0.2, 0.1, 0.02), 28)
	host._action("거래창에 담기", false, func():
		cart[cid2] = int(cart.get(cid2, 0)) + host.qty
		host.qty = 1
		host.refresh())


static func _fill_sell(host) -> void:
	var gs = GameState
	var worn = gs.equipped.values() + gs.life_gear.values()
	var relics = host._relic_items()  # 유물은 골동상의 [유물 매각]으로만
	var ids = gs.inventory.keys().filter(func(i): return not (i in worn) and not (i in relics))
	var cart: Dictionary = host.cart_sell
	for cid in cart.keys():  # 이미 없어졌거나 줄어든 물건은 거래창에서 맞춘다
		if not (cid in ids):
			cart.erase(cid)
		elif int(cart[cid]) > gs.count(String(cid)):
			cart[cid] = gs.count(String(cid))
	host._build_filters(ids)
	var shown = ids.filter(func(i): return host.cat_filter == "all" or host._category(String(i)) == host.cat_filter)
	host.empty_lbl.visible = shown.is_empty()
	host.empty_lbl.text = "팔 물건이 없습니다."
	if not (host.sel in shown):
		host.sel = String(shown[0]) if not shown.is_empty() else ""
	for id in shown:
		var sid = String(id)
		var sp = TradeSystem.sell_price(sid)
		var inc: int = int(cart.get(sid, 0))
		host._add_cell(sid, gs.item_display_name(sid), ("×%d" % gs.count(sid)) if inc == 0 else "담음 ×%d" % inc, "%s ×%d\n개당 %d냥" % [gs.item_display_name(sid), gs.count(sid), sp], host._select.bind(sid), sid == host.sel, inc > 0)
	if host.sel == "":
		return
	var sid2: String = host.sel
	var have: int = gs.count(sid2)
	var inc2: int = int(cart.get(sid2, 0))
	var room: int = maxi(0, have - inc2)
	host.qty = clampi(host.qty, 1, maxi(1, room))
	var note = "개당 %d냥" % TradeSystem.sell_price(sid2)
	if gs.freshness.has(sid2):
		note += " · 신선 %d%%" % int(gs.freshness[sid2])
	var sm = TradeSystem.saturation_mult(sid2)
	if sm < 0.999:
		note += " · 많이 팔아 −%d%%" % int(round((1.0 - sm) * 100))
	if TradeSystem.resale_cap(sid2) == TradeSystem.sell_price(sid2):
		note += " · 만들 수 있는 장비라 재료값만 쳐 줌"
	if inc2 > 0:
		note += " · 담음 %d" % inc2
	host._detail_head(sid2, gs.item_display_name(sid2), note)
	if room <= 0:
		host._detail_text("가진 것을 모두 거래창에 담았습니다.", Color(0.4, 0.3, 0.15), 18)
		return
	host._qty_row(room)
	host._detail_text("약 %d냥" % TradeSystem.sell_quote(sid2, host.qty), Color(0.2, 0.1, 0.02), 28)
	host._action("거래창에 담기", false, func():
		cart[sid2] = inc2 + host.qty
		host.qty = 1
		host.refresh())


# ---------------------------------------------------------------- 거래창(장바구니)
## 사기 거래창에 담은 것의 합계: money(냥)·weight(짐 무게, 탈것 제외)·n(가짓수)
## stock = 방금 만든 진열 목록(있으면 다시 만들지 않는다)
static func buy_totals(host, stock: Array = []) -> Dictionary:
	var money := 0
	var weight := 0.0
	var cart: Dictionary = host.cart_buy
	if cart.is_empty():
		return {"money": 0, "weight": 0.0, "n": 0}
	for e in (stock if not stock.is_empty() else ShopShelf.list_at(host.shop_fac)):
		var q: int = int(cart.get(String(e["id"]), 0))
		if q <= 0:
			continue
		money += int(e["price"]) * q
		if DataDB.sheet_of(String(e["id"])) != "07_mounts.json:mounts":
			weight += GameState.item_weight(String(e["id"])) * q
	return {"money": money, "weight": weight, "n": cart.size()}


## 판매 거래창 합계 (포화로 값이 내려가는 것까지)
static func sell_totals(host) -> Dictionary:
	var money := 0
	var weight := 0.0
	var cart: Dictionary = host.cart_sell
	for id in cart.keys():
		money += TradeSystem.sell_quote(String(id), int(cart[id]))
		weight += GameState.item_weight(String(id)) * int(cart[id])
	return {"money": money, "weight": weight, "n": cart.size()}


## 짐 비율에 따른 경고 문구("" = 괜찮음)와 색
static func weight_warn(weight_after: float) -> Array:
	var cap: float = maxf(1.0, GameState.carry_capacity())
	var ratio: float = weight_after / cap
	if ratio > 1.0:
		return ["⚠ 과적! 걸음이 크게 느려집니다 (×%.2f)" % Balance.weight_mult(ratio), Color(0.8, 0.12, 0.05)]
	if ratio > 0.7:
		return ["⚠ 짐이 무거워 걸음이 느려집니다 (×%.2f)" % Balance.weight_mult(ratio), Color(0.75, 0.45, 0.05)]
	return ["", Color(0.3, 0.2, 0.1)]


## 거래창 패널 — 상점 주인 아래(주인이 없으면 열 전체)
static func _fill_cart(host, top: float) -> void:
	var buying: bool = host.mode == "shop"
	var cart: Dictionary = host.cart_buy if buying else host.cart_sell
	var tot: Dictionary = buy_totals(host) if buying else sell_totals(host)
	var panel := PanelContainer.new()
	panel.position = Vector2(0, top)
	panel.size = Vector2(300, 500.0 - top)
	var sb = host._flat(Color("fff5da"), Color("ae8549"), 2)
	sb.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", sb)
	host.keeper.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var head := Label.new()
	head.text = "%s 장부　·　%d종" % ["매입" if buying else "판매", cart.size()]
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_stylebox_override("normal", host._flat(Assets.INDIGO, Assets.BRASS, 1))
	head.add_theme_font_size_override("font_size", 21)
	head.add_theme_color_override("font_color", Color("fff2d0"))
	v.add_child(head)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 3)
	sc.add_child(rows)
	if cart.is_empty():
		var hint := Label.new()
		hint.text = "물건과 수량을 고른 뒤\n[거래창에 담기]를 누르세요."
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_font_size_override("font_size", 18)
		hint.add_theme_color_override("font_color", Color(0.45, 0.35, 0.2))
		rows.add_child(hint)
	for id in cart.keys():
		var sid := String(id)
		var q: int = int(cart[id])
		var line_money: int = 0
		if buying:
			for e in ShopShelf.list_at(host.shop_fac):
				if String(e["id"]) == sid:
					line_money = int(e["price"]) * q
		else:
			line_money = TradeSystem.sell_quote(sid, q)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		rows.add_child(row)
		var nm := Label.new()
		nm.text = "%s ×%d\n%d냥" % [GameState.item_display_name(sid) if not buying else DataDB.display_name(sid), q, line_money]
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.tooltip_text = nm.text
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color(0.2, 0.1, 0.02))
		row.add_child(nm)
		var minus: Button = host._btn("−", 34, func():
			cart[sid] = int(cart[sid]) - 1
			if int(cart[sid]) <= 0:
				cart.erase(sid)
			host.refresh())
		minus.custom_minimum_size = Vector2(34, 34)
		row.add_child(minus)
		var del: Button = host._btn("✕", 34, func():
			cart.erase(sid)
			host.refresh())
		del.custom_minimum_size = Vector2(34, 34)
		row.add_child(del)
	var sum := Label.new()
	var after_w: float = GameState.carry_weight() + (float(tot["weight"]) if buying else -float(tot["weight"]))
	if buying:
		sum.text = "총 %d냥 (엽전 %d → %d)" % [int(tot["money"]), GameState.money, GameState.money - int(tot["money"])]
	else:
		sum.text = "총 +%d냥 (엽전 %d → %d)" % [int(tot["money"]), GameState.money, GameState.money + int(tot["money"])]
	sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sum.add_theme_font_size_override("font_size", 20)
	sum.add_theme_color_override("font_color", Color("963a22") if buying else Assets.JADE)
	sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sum)
	var wl := Label.new()
	wl.text = "짐 %.1f → %.1f / %.0f" % [GameState.carry_weight(), after_w, GameState.carry_capacity()]
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wl.add_theme_font_size_override("font_size", 16)
	wl.add_theme_color_override("font_color", Color(0.4, 0.3, 0.15))
	v.add_child(wl)
	var wn: Array = weight_warn(after_w)
	if String(wn[0]) != "":
		var wnl := Label.new()
		wnl.text = String(wn[0])
		wnl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wnl.add_theme_font_size_override("font_size", 16)
		wnl.add_theme_color_override("font_color", wn[1])
		v.add_child(wnl)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 6)
	v.add_child(brow)
	var go: Button = host._btn("결제하기" if buying else "판매하기", 150, func(): _checkout(host))
	go.custom_minimum_size = Vector2(150, 46)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.disabled = cart.is_empty() or (buying and int(tot["money"]) > GameState.money)
	if buying and int(tot["money"]) > GameState.money:
		go.text = "엽전이 모자랍니다"
	go.add_theme_font_size_override("font_size", 22)
	brow.add_child(go)
	var clr: Button = host._btn("비우기", 80, func():
		cart.clear()
		host.refresh())
	clr.custom_minimum_size = Vector2(80, 46)
	clr.disabled = cart.is_empty()
	brow.add_child(clr)


## 거래창을 한꺼번에 처리한다
static func _checkout(host) -> void:
	var gs = GameState
	var buying: bool = host.mode == "shop"
	var cart: Dictionary = host.cart_buy if buying else host.cart_sell
	if cart.is_empty():
		return
	var n_done := 0
	var m0: int = gs.money
	if buying:
		var tot: Dictionary = buy_totals(host)
		if int(tot["money"]) > gs.money:
			gs.note("엽전이 모자랍니다.")
			return
		for e in ShopShelf.list_at(host.shop_fac):
			var q: int = int(cart.get(String(e["id"]), 0))
			if q > 0 and TradeSystem.buy(e, q):
				n_done += 1
		gs.note("【결제】 %d가지 · 총 %d냥" % [n_done, m0 - gs.money])
	else:
		for id in cart.keys():
			if TradeSystem.sell(String(id), mini(int(cart[id]), gs.count(String(id)))):
				n_done += 1
		gs.note("【판매】 %d가지 · 총 +%d냥" % [n_done, gs.money - m0])
	cart.clear()
	host.refresh()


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
