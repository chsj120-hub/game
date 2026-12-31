class_name InventoryCraft
extends RefCounted
## 배낭 제작·유물 화면 (GridInventoryModal 에서 분리).


static func _craft_icon_id(host, c: Dictionary) -> String:
	var out = String(c.get("output", ""))
	if out != "":
		return out
	var mats: Array = c.get("materials", [])
	return host._mat_icon_id(mats[0]) if not mats.is_empty() else ""


static func _mat_icon_id(host, m: Dictionary) -> String:
	if m.has("id"):
		return String(m["id"])
	var items: Array = GameState.material_candidates(m)["items"]
	for x in items:
		if GameState.count(String(x)) > 0:
			return String(x)
	return String(items[0]) if not items.is_empty() else ""


static func _text_cell(host, ghost: String, badge: String, tip: String, cb: Callable) -> void:
	var b: Button = host._cell("", "", badge, tip, false, true, false, ghost)
	b.pressed.connect(cb)
	host.grid.add_child(b)


static func _role_tag(host, b: Button, text: String) -> void:
	var tag = host._small(text, 13)
	tag.add_theme_color_override("font_color", Color(0.45, 0.3, 0.12))
	tag.position = Vector2(5, 1)
	b.add_child(tag)


const COMBO_ROLES := ["주재료", "부재료", "부재료", "양념·보조", "촉매"]


static func _place_title(host) -> String:
	var p := String(host.craft_place)
	if p == "camp":
		return "야영 요리·수선"
	if p == "landmark":
		return "명장 공방"
	return FacilitySystem.name_of(p)


## 배낭 재료 목록(새 조합에서 고른다): 입은 장비·행장은 뺀다
static func _combo_pool() -> Array:
	var gs = GameState
	var worn = gs.equipped.values() + gs.life_gear.values()
	var out := []
	for id in gs.inventory.keys():
		var sid := String(id)
		if sid in worn or gs.count(sid) <= 0:
			continue
		var sh := DataDB.sheet_of(sid)
		if sh in ["04_food_staples.json:foods", "10_herbs.json:herbs", "05_materials.json:materials", "03_specialties.json:specialties"]:
			if sid in [CraftingSystem.UNKNOWN_FOOD, CraftingSystem.UNKNOWN_MED]:
				continue
			out.append(sid)
	return out


static func _fill_craft(host) -> void:
	var gs = GameState
	host._clear(host.filter_row)
	host.filter_row.show()
	var sub = host._btn("상위 재료 대체: %s" % {"off": "안 씀", "confirm": "물어보기", "auto": "자동"}.get(gs.substitute_mode, ""), 260, func():
		var order = ["confirm", "auto", "off"]
		GameState.substitute_mode = order[(order.find(GameState.substitute_mode) + 1) % order.size()]
		host.refresh())
	sub.tooltip_text = "재료가 모자랄 때 같은 갈래의 더 좋은 재료를 대신 쓸지"
	host.filter_row.add_child(sub)
	if host.craft_combo:
		_fill_combo(host)
		return

	var ready = []
	var waiting = []
	for c in CraftingSystem.known_recipes():
		if CraftingSystem.made_at(c, host.craft_place):
			(ready if CraftingSystem.check(c) == "" else waiting).append(c)
	var cards = ready + waiting
	host.empty_lbl.visible = true
	host.empty_lbl.text = "배운 제작법 — 처음 만드는 것은 [새 조합]으로 시도해 보세요." if not cards.is_empty() else "등록된 제작법이 없습니다. 비전서를 쓰거나 [새 조합]으로 시도해 보세요."
	var by_id = {}
	for c in cards:
		by_id[String(c["id"])] = c
	if not by_id.has(host.craft_sel):
		host.craft_sel = String(cards[0]["id"]) if not cards.is_empty() else ""
		host.extra_sel = ""
	_text_cell(host, "새 조합", "?", "배낭에서 재료를 직접 골라 짐작해 봅니다.\n맞으면 제작법이 도감에 등록됩니다.", func():
		host.craft_combo = true
		host.combo_slots = ["", "", "", "", ""]
		host.refresh())
	for c in cards:
		var cid = String(c["id"])
		var ok = CraftingSystem.check(c) == ""
		host._add_cell(host._craft_icon_id(c), String(c["name"]), "", String(c["name"]), func():
			host.craft_sel = cid
			host.extra_sel = ""
			host.craft_count = 1
			host.refresh(), cid == host.craft_sel, ok, not ok)
	if host.craft_tip != "":
		host._detail_text(host.craft_tip, Color(0.1, 0.25, 0.55), 17)
	if host.craft_sel == "":
		host._detail_text("%s — 제작법 목록이 비어 있습니다.\n왼쪽 [새 조합]에서 재료를 골라 시도해 보세요." % _place_title(host), Color(0.4, 0.3, 0.15), 18)
		return
	var card: Dictionary = by_id[host.craft_sel]
	var mats: Array = card.get("materials", [])
	var icon_id = host._craft_icon_id(card)
	host._detail_icon(icon_id)
	host._detail_text(String(card["name"]), Color(0.45, 0.2, 0.04), 25)
	host._detail_text("%s에서 만듭니다" % CraftingSystem.place_text(card), Color(0.4, 0.3, 0.15), 16)
	var fee: int = CraftingSystem.labor_fee(card)
	if fee > 0:
		host._detail_text("장인 품삯 %d냥 (가진 돈 %d냥)" % [fee, gs.money], Color(0.45, 0.25, 0.02) if gs.money >= fee else Color(0.65, 0.15, 0.05), 17)
	var st = host._stats_text(String(card.get("output", "")))
	if st != "":
		host._detail_text(st, Color(0.12, 0.35, 0.15), 18)

	# 추가 재료는 개당 1개씩 더 드니, 고른 재료까지 넣고 한 번에 만들 수 있는 수를 먼저 정한다
	if host.extra_sel != "" and not (host.extra_sel in CraftingSystem.extra_candidates(card)):
		host.extra_sel = ""
	var counted = card.duplicate()
	counted["extra"] = host.extra_sel
	var maxb: int = CraftingSystem.max_batch(counted)
	host.craft_count = clampi(host.craft_count, 1, maxb)
	host._detail_text("재료 %d가지 (아래 칸 위의 글이 역할입니다)" % mats.size(), Color(0.4, 0.3, 0.15), 16)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	host.detail.add_child(row)
	var mult = 1.0 if card["kind"] == "unpack" else CraftingSystem.material_mult()
	var qn: int = host.craft_count if card["kind"] in ["food", "medicine", "material", "capture"] else 1
	for i in mats.size():
		var m = mats[i]
		var need = maxi(1, int(ceil(int(m["qty"]) * mult))) * qn
		var owned = 0
		for x in gs.material_candidates(m)["items"]:
			owned += gs.count(String(x))
		var enough = owned >= need
		var label = gs.material_label(m)
		var b = host._cell(host._mat_icon_id(m), label, "%d/%d" % [owned, need], "%s\n가진 것 %d · 필요 %d" % [label, owned, need], false, enough, not enough, "")
		b.custom_minimum_size = Vector2(104, 108)
		_role_tag(host, b, COMBO_ROLES[mini(i, 2)] if i < 3 else "부재료")
		row.add_child(b)

	if card["kind"] in ["forge", "food", "medicine"]:  # 재료 줄 끝에 추가 재료 칸
		var extras = CraftingSystem.extra_candidates(card)
		if not (host.extra_sel in extras):
			host.extra_sel = ""
		var plus = Label.new()
		plus.text = "＋"
		plus.add_theme_font_size_override("font_size", 24)
		plus.add_theme_color_override("font_color", Color(0.1, 0.25, 0.55))
		row.add_child(plus)
		var xb = host._cell(host.extra_sel, gs.item_display_name(host.extra_sel) if host.extra_sel != "" else "", "", "눌러서 더 넣을 재료를 바꿉니다", false, host.extra_sel != "", false, "추가" if not extras.is_empty() else "없음")
		xb.custom_minimum_size = Vector2(104, 108)
		xb.disabled = extras.is_empty()
		_role_tag(host, xb, "추가 재료")
		xb.pressed.connect(func():
			var i = extras.find(host.extra_sel) + 1
			host.extra_sel = String(extras[i]) if i < extras.size() else ""
			host.refresh())
		row.add_child(xb)
		if not extras.is_empty():
			host._detail_text("추가 재료를 넣으면 성능이 오르고 특성이 붙습니다" if host.extra_sel == "" else "성능이 오릅니다 (하나 만들 때마다 1개 더 씀)", Color(0.1, 0.25, 0.55), 16)
			for pv in CraftingSystem.extra_preview(card, host.extra_sel):
				host._detail_text("◇ " + pv, Color(0.12, 0.35, 0.15), 16)

	if maxb > 1:
		var qrow = HBoxContainer.new()
		qrow.alignment = BoxContainer.ALIGNMENT_CENTER
		qrow.add_theme_constant_override("separation", 10)
		host.detail.add_child(qrow)
		qrow.add_child(host._btn("－", 56, func():
			host.craft_count = maxi(1, host.craft_count - 1)
			host.refresh()))
		var ql = host._small("%d개" % host.craft_count, 22)
		ql.custom_minimum_size = Vector2(90, 40)
		qrow.add_child(ql)
		qrow.add_child(host._btn("＋", 56, func():
			host.craft_count = mini(maxb, host.craft_count + 1)
			host.refresh()))
		qrow.add_child(host._btn("최대", 70, func():
			host.craft_count = maxb
			host.refresh()))
	var err = CraftingSystem.check(card)
	if err != "":
		host._detail_text("✕ " + ("재료가 모자랍니다" if err.begins_with("재료 부족") else err), Color(0.65, 0.15, 0.05), 17)
	host._action("만들기" if qn <= 1 else "%d개 만들기" % qn, err != "", func():
		var c = card.duplicate()
		c["extra"] = host.extra_sel
		c["count"] = host.craft_count
		host.craft_cb.call(c))


## 새 조합: 레시피를 보여 주지 않는다. 배낭에서 재료를 골라 5칸에 넣고 시도한다.
static func _fill_combo(host) -> void:
	var gs = GameState
	_text_cell(host, "← 제작법", "", "등록된 제작법 목록으로 돌아갑니다", func():
		host.craft_combo = false
		host.refresh())
	var pool := _combo_pool()
	var in_slots: Array = host.combo_slots
	host.empty_lbl.visible = true
	host.empty_lbl.text = "배낭의 재료를 눌러 칸에 넣으세요 (아래 칸을 누르면 뺍니다)" if not pool.is_empty() else "넣을 수 있는 재료가 배낭에 없습니다."
	for sid in pool:
		var id := String(sid)
		var on = id in in_slots
		host._add_cell(id, gs.item_display_name(id), "×%d" % gs.count(id), gs.item_display_name(id), func():
			if id in host.combo_slots:
				host.combo_slots[host.combo_slots.find(id)] = ""
			else:
				var k = host.combo_slots.find("")
				if k >= 0:
					host.combo_slots[k] = id
			host.refresh(), on, on, false)
	if host.combo_msg != "":
		host._detail_text(host.combo_msg, Color(0.65, 0.15, 0.05), 17)
	host._detail_text("%s · 새 조합" % _place_title(host), Color(0.45, 0.2, 0.04), 25)
	host._detail_text("비전서가 없으면 확률로 만들어집니다. 성공하면 제작법이 도감에 등록됩니다.", Color(0.6, 0.25, 0.05), 16)
	host._detail_text("음식·약은 어설프게 맞추면 '알 수 없는 음식'이 되고, 장비·도구는 확실하지 않으면 재료만 사라집니다.", Color(0.4, 0.3, 0.15), 15)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	host.detail.add_child(row)
	var any := false
	for i in CraftingSystem.COMBO_SLOTS:
		var sid := String(host.combo_slots[i])
		any = any or sid != ""
		var b = host._cell(sid, gs.item_display_name(sid) if sid != "" else "", "", "눌러서 뺍니다" if sid != "" else "배낭의 재료를 눌러 넣습니다", false, sid != "", false, COMBO_ROLES[i])
		b.custom_minimum_size = Vector2(104, 108)
		if sid != "":
			_role_tag(host, b, COMBO_ROLES[i])
		var slot_i: int = i
		b.pressed.connect(func():
			host.combo_slots[slot_i] = ""
			host.refresh())
		row.add_child(b)
	host._action("조합 시도", not any, func():
		var res = CraftingSystem.try_combo(host.craft_place, host.combo_slots)
		if String(res.get("msg", "")) != "":
			host.combo_msg = String(res["msg"])
		else:
			host.combo_msg = ""
		if bool(res.get("ok", false)):
			host.combo_slots = ["", "", "", "", ""]
			if String(res.get("result", "")) == "success":
				host.craft_combo = false
		host.refresh())



static func _relic_items(host) -> Array:
	return HeritageSystem.pending().map(func(h): return String(DataDB.get_row(String(h)).get("reward", "")))


static func _fill_relic(host) -> void:
	var gs = GameState
	var list = HeritageSystem.pending().filter(func(h): return gs.count(String(DataDB.get_row(String(h)).get("reward", ""))) > 0)
	host.empty_lbl.visible = list.is_empty()
	host.empty_lbl.text = "가진 유물이 없습니다. 유산을 답사하면 유물을 얻습니다."
	if not (host.sel in list):
		host.sel = String(list[0]) if not list.is_empty() else ""
	for h in list:
		var hid = String(h)
		host._add_cell(hid, DataDB.display_name(hid), "", DataDB.display_name(hid), host._select.bind(hid), hid == host.sel)
	if host.sel == "":
		return
	var her = DataDB.get_row(host.sel)
	var pv = HeritageSystem.preview(host.sel)
	var choice = "donate" if host.shop_fac in HeritageSystem.DONATE_VENUES else ("sell_black" if host.shop_fac == "black_market" else "sell")
	host._detail_icon(host.sel)
	host._detail_text(DataDB.display_name(host.sel), Color(0.45, 0.2, 0.04), 26)
	host._detail_text("%s · %s" % ["★".repeat(host._tier(host.sel)), DataDB.display_name(String(her.get("reward", "")))], Color(0.4, 0.3, 0.15), 18)
	var desc = String(her.get("desc", ""))
	host._detail_text(desc.left(70) + ("…" if desc.length() > 70 else ""), Color(0.3, 0.2, 0.1), 17)
	var err = ""
	if choice == "donate":
		err = String(pv["donate"])
		host._detail_text("명성 약 +%d" % int(pv["reputation"]), Color(0.12, 0.35, 0.15), 26)
	else:
		var money = int(pv["money"] * (1.25 if choice == "sell_black" else 1.0))
		host._detail_text("약 %d냥" % money, Color(0.2, 0.1, 0.02), 26)
		if choice == "sell_black":
			host._detail_text("값을 더 주지만 적발될 수 있습니다", Color(0.65, 0.15, 0.05), 17)
	if err != "":
		host._detail_text("✕ " + err, Color(0.65, 0.15, 0.05), 17)
	var hid2 = host.sel
	host._action("봉납하기" if choice == "donate" else "매각하기", err != "", func():
		var e = HeritageSystem.resolve(hid2, choice)
		if e != "":
			GameState.note(e)
		host.refresh())
