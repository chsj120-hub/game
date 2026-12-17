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

	var ready = []
	var waiting = []
	for c in CraftingSystem.known_recipes() + CraftingSystem.experiment_recipes():
		if CraftingSystem.made_at(c, host.craft_place):
			(ready if CraftingSystem.check(c) == "" else waiting).append(c)
	var cards = ready + waiting
	host.empty_lbl.visible = cards.is_empty()
	host.empty_lbl.text = "여기서 만들 수 있는 것이 없습니다. 비전서를 얻거나 다른 제작 시설을 찾아보세요."
	var by_id = {}
	for c in cards:
		by_id[String(c["id"])] = c
	if not by_id.has(host.craft_sel):
		host.craft_sel = String(cards[0]["id"]) if not cards.is_empty() else ""
		host.extra_sel = ""
	for c in cards:
		var cid = String(c["id"])
		var ok = CraftingSystem.check(c) == ""
		host._add_cell(host._craft_icon_id(c), String(c["name"]), "?" if c.get("experiment", false) else "", String(c["name"]), func():
			host.craft_sel = cid
			host.extra_sel = ""
			host.refresh(), cid == host.craft_sel, ok, not ok)
	if host.craft_tip != "":
		host._detail_text(host.craft_tip, Color(0.1, 0.25, 0.55), 17)
	if host.craft_sel == "":
		return
	var card: Dictionary = by_id[host.craft_sel]
	var mats: Array = card.get("materials", [])
	var icon_id = host._craft_icon_id(card)
	host._detail_icon(icon_id)
	host._detail_text(String(card["name"]), Color(0.45, 0.2, 0.04), 25)
	var st = host._stats_text(String(card.get("output", "")))
	if st != "":
		host._detail_text(st, Color(0.12, 0.35, 0.15), 18)

	host._detail_text("재료 %d가지" % mats.size(), Color(0.4, 0.3, 0.15), 17)
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	host.detail.add_child(row)
	var mult = 1.0 if card["kind"] == "unpack" else CraftingSystem.material_mult()
	for m in mats:
		var need = maxi(1, int(ceil(int(m["qty"]) * mult)))
		var owned = 0
		for x in gs.material_candidates(m)["items"]:
			owned += gs.count(String(x))
		var enough = owned >= need
		var label = gs.material_label(m)
		var b = host._cell(host._mat_icon_id(m), label, "%d/%d" % [owned, need], "%s\n가진 것 %d · 필요 %d" % [label, owned, need], false, enough, not enough, "")
		b.custom_minimum_size = Vector2(104, 108)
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
		xb.disabled = extras.is_empty()
		xb.pressed.connect(func():
			var i = extras.find(host.extra_sel) + 1
			host.extra_sel = String(extras[i]) if i < extras.size() else ""
			host.refresh())
		row.add_child(xb)
		if not extras.is_empty():
			host._detail_text("재료를 1개 더 넣으면 성능이 오릅니다" if host.extra_sel == "" else "성능이 오릅니다 (1개 더 씀)", Color(0.1, 0.25, 0.55), 16)
			for pv in CraftingSystem.extra_preview(card, host.extra_sel):
				host._detail_text("◇ " + pv, Color(0.12, 0.35, 0.15), 16)

	var experiment: bool = card.get("experiment", false)
	if experiment:
		host._detail_text("비전서가 없어 실패할 수도 있습니다.\n성공하면 제작서가 남습니다.", Color(0.6, 0.25, 0.05), 16)
	var err = CraftingSystem.check(card)
	if err != "":
		host._detail_text("✕ " + ("재료가 모자랍니다" if err.begins_with("재료 부족") else err), Color(0.65, 0.15, 0.05), 17)
	host._action("시도하기" if experiment else "만들기", err != "", func():
		var c = card.duplicate()
		c["extra"] = host.extra_sel
		host.craft_cb.call(c))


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
