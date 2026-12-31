class_name InventoryStash
extends RefCounted
## 거점 보관함·진열실·택배 창고 (GridInventoryModal 의 stash | showcase | depot 모드).
## 왼쪽 = 가진 것(배낭), 오른쪽 = 맡긴 것. 아이콘 칸을 끌어다 반대쪽에 놓거나, 눌러서 [맡기기]/[꺼내기].

const COLS := 4


## 왼쪽 칸에 보일 물건 id 들 / 오른쪽 칸에 보일 물건 id 들
static func _left_ids(host) -> Array:
	var gs = GameState
	var out := []
	if host.mode == "showcase":
		out = OutpostSystem.showcase_candidates()
	else:
		for id in gs.inventory.keys():
			if OutpostSystem.stashable(String(id)) > 0:
				out.append(String(id))
	out.sort_custom(func(a, b): return gs.item_display_name(String(a)) < gs.item_display_name(String(b)))
	return out


static func _right_ids(host) -> Array:
	var gs = GameState
	var out: Array = gs.showcase.duplicate() if host.mode == "showcase" else gs.stash.keys()
	out.sort_custom(func(a, b): return gs.item_display_name(String(a)) < gs.item_display_name(String(b)))
	return out


## 한 칸을 옮긴다. from = "left" | "right". 안내가 있으면 note 로 남긴다
static func move(host, id: String, from: String, n: int) -> void:
	var err := ""
	if host.mode == "showcase":
		err = OutpostSystem.showcase_put(id) if from == "left" else OutpostSystem.showcase_take(id)
	else:
		err = OutpostSystem.stash_put(id, n) if from == "left" else OutpostSystem.stash_take(id, n)
	if err != "":
		GameState.note(err)
	host.qty = 1
	host.refresh()


static func _can_drop(data: Variant, zone: String) -> bool:
	return data is Dictionary and data.has("id") and String(data.get("side", "")) != zone


static func _wire_zone(host, c: Control, zone: String) -> void:
	c.set_drag_forwarding(Callable(), func(_at, data): return _can_drop(data, zone),
		func(_at, data): move(host, String(data["id"]), String(data["side"]), 9999))


## 칸 하나: 누르면 고르기, 끌면 반대쪽으로 옮기기
static func _wire_cell(host, b: Button, id: String, side: String) -> void:
	b.pressed.connect(func():
		host.sel = id
		host.panel_side = side
		host.qty = 1
		host.refresh())
	b.set_drag_forwarding(
		func(_at):
			var p := TextureRect.new()
			p.texture = Assets.any_icon(id)
			p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			p.custom_minimum_size = Vector2(64, 64)
			p.size = Vector2(64, 64)
			b.set_drag_preview(p)
			return {"id": id, "side": side},
		func(_at, data): return _can_drop(data, side),
		func(_at, data): move(host, String(data["id"]), String(data["side"]), 9999))


static func _badge(host, id: String, side: String) -> String:
	var gs = GameState
	if host.mode == "showcase":
		return ""
	if side == "left":
		return "×%d" % OutpostSystem.stashable(id)
	return "×%d" % int(gs.stash.get(id, 0))


static func _fill_left(host, ids: Array, title: String) -> void:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 6)
	host.doll.add_child(v)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	v.add_child(l)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var g := GridContainer.new()
	g.columns = COLS
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	sc.add_child(g)
	if ids.is_empty():
		var e := Label.new()
		e.text = "옮길 물건이 없습니다."
		e.add_theme_font_size_override("font_size", 20)
		g.add_child(e)
	for id in ids:
		var sid := String(id)
		var b: Button = host._cell(sid, GameState.item_display_name(sid), _badge(host, sid, "left"), GameState.item_display_name(sid), sid == host.sel and host.panel_side == "left", false, false, "")
		_wire_cell(host, b, sid, "left")
		g.add_child(b)
	_wire_zone(host, host.doll, "left")
	_wire_zone(host, sc, "left")


static func _fill_right(host, ids: Array) -> void:
	host.grid.columns = COLS
	for id in ids:
		var sid := String(id)
		var tip := GameState.item_display_name(sid)
		var fr := ""
		if host.mode == "stash" and GameState.stash_fresh.has(sid):
			fr = " · 신선 %d%%" % int(round(float(GameState.stash_fresh[sid].get("fresh", 100.0))))
			tip += fr
		var b: Button = host._cell(sid, GameState.item_display_name(sid), _badge(host, sid, "right"), tip, sid == host.sel and host.panel_side == "right", false, false, "")
		_wire_cell(host, b, sid, "right")
		host.grid.add_child(b)
	_wire_zone(host, host.scroll, "right")


static func _fill(host) -> void:
	var gs = GameState
	var showcase: bool = host.mode == "showcase"
	var left := _left_ids(host)
	var right := _right_ids(host)
	host.filter_row.hide()
	host.sort_row.hide()
	host.doll.visible = true
	host.keeper.visible = false
	if showcase:
		host.title_lbl.text = "진열실 — " + OutpostSystem.building_name()
		host.info_lbl.text = "진열 %d/%d점 · 《답사록》을 올리면 3점마다 명성 (가방에서 빠지며 도감·업적에는 영향 없음)" % [gs.showcase.size(), OutpostSystem.showcase_slots()]
	else:
		OutpostSystem.stash_age()
		host.title_lbl.text = "보관함 — " + OutpostSystem.building_name()
		host.info_lbl.text = "보관 %d/%d종 · 맡기면 짐 무게에서 빠집니다. 상하는 음식은 맡긴 날수만큼 신선도가 줄어 0이 되면 버려집니다. 아이콘을 끌어다 놓으세요." % [gs.stash.size(), OutpostSystem.stash_capacity()]
	_fill_left(host, left, "진열할 수 있는 유물" if showcase else "배낭")
	host.doll.custom_minimum_size = Vector2(470, 530)
	host.empty_lbl.visible = true
	host.empty_lbl.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	var head := ("진열 중 %d/%d점" % [gs.showcase.size(), OutpostSystem.showcase_slots()]) if showcase else ("보관함 %d/%d종" % [gs.stash.size(), OutpostSystem.stash_capacity()])
	host.empty_lbl.text = head + ("" if not right.is_empty() else ("\n비었습니다 — 왼쪽 유물을 끌어다 놓으세요." if showcase else "\n비었습니다 — 배낭 물건을 끌어다 놓으세요."))
	if not (host.sel in left) and not (host.sel in right):
		host.sel = ""
	if host.sel != "" and host.panel_side == "left" and not (host.sel in left):
		host.sel = ""
	if host.sel != "" and host.panel_side == "right" and not (host.sel in right):
		host.sel = ""
	_fill_right(host, right)
	if host.sel == "":
		return
	var id: String = host.sel
	var side: String = host.panel_side
	var note := ""
	if side == "right" and not showcase:
		note = "보관 %d개" % int(gs.stash.get(id, 0))
		if gs.stash_fresh.has(id):
			note += " · 신선 %d%%" % int(round(float(gs.stash_fresh[id].get("fresh", 100.0))))
	elif side == "left" and not showcase:
		note = "가진 것 %d개" % OutpostSystem.stashable(id)
	host._detail_head(id, gs.item_display_name(id), note)
	if showcase:
		host._action("진열하기" if side == "left" else "거두기", false, func(): move(host, id, side, 1))
		return
	var mx: int = OutpostSystem.stashable(id) if side == "left" else int(gs.stash.get(id, 0))
	host.qty = clampi(host.qty, 1, maxi(1, mx))
	host._qty_row(mx)
	var qn: int = host.qty
	host._action(("맡기기 ×%d" if side == "left" else "꺼내기 ×%d") % qn, mx <= 0, func(): move(host, id, side, qn))


# ---------------------------------------------------------------- 택배 창고
static func _fill_depot(host) -> void:
	var gs = GameState
	host.filter_row.hide()
	host.sort_row.hide()
	host.doll.visible = false
	host.keeper.visible = false
	host.grid.columns = 6
	host.title_lbl.text = "택배 창고 — " + OutpostSystem.building_name()
	var arr := HomesteadDepot.arrived().size()
	host.info_lbl.text = "이전 회차에 남긴 장비·가보입니다. 택배비를 내고 며칠 뒤 이 거점으로 받습니다(등급이 높을수록 비싸고 오래 걸림). 주문 %d/%d건 · 도착한 택배 %d건" % [HomesteadDepot.parcels().size(), HomesteadDepot.MAX_PENDING, arr]
	host.auto_btn.visible = arr > 0
	host.auto_btn.text = "★ 도착한 택배 %d건 받기" % arr
	var lines := []
	for p in HomesteadDepot.parcels():
		var left := int(p.get("due", 0)) - gs.day()
		if left > 0:
			lines.append("배송 중 ▸ %s (%d일 남음)" % [DataDB.display_name(String(p["id"])), left])
	var ids: Array = HomesteadDepot.depot().keys()
	ids.sort()
	host.empty_lbl.visible = ids.is_empty() or not lines.is_empty()
	host.empty_lbl.text = "\n".join(lines) if not lines.is_empty() else "남아 있는 물건이 없습니다. 은퇴할 때 장비·가보가 이곳에 쌓입니다."
	if not (host.sel in ids):
		host.sel = String(ids[0]) if not ids.is_empty() else ""
	for id in ids:
		var sid := String(id)
		var qn := int(HomesteadDepot.depot()[sid].get("qty", 1))
		host._add_cell(sid, HomesteadDepot.name_of(sid), "×%d" % qn, "%s\n%d냥 · %d일" % [HomesteadDepot.name_of(sid), HomesteadDepot.fee_of(sid), HomesteadDepot.days_of(sid)], host._select.bind(sid), sid == host.sel)
	if host.sel == "":
		return
	var cur: String = host.sel
	host._detail_head(cur, HomesteadDepot.name_of(cur), "남은 수 %d개" % int(HomesteadDepot.depot()[cur].get("qty", 1)))
	host._detail_text("택배비 %d냥 · %d일" % [HomesteadDepot.fee_of(cur), HomesteadDepot.days_of(cur)], Color(0.2, 0.1, 0.02), 26)
	host._action("부치기", false, func():
		var err := HomesteadDepot.order(cur)
		if err != "":
			GameState.note(err)
		host.refresh())
