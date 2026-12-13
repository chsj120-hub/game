class_name InventoryEquip
extends RefCounted
## 배낭의 장비·동료 화면 (GridInventoryModal 에서 분리).


static func _worn(host, slot: String) -> String:
	return String(GameState.equipped.get(slot, GameState.life_gear.get(slot, "")))


static func _fits(host, id: String, slot: String) -> bool:
	if slot in GameState.ACC_SLOTS:
		return String(DataDB.get_row(id).get("slot", "")) in ["accessory", "book"]
	return GameState.slot_for(id) == slot


static func _doll_label(host, text: String, pos: Vector2, size_: Vector2, fs: int, color: Color, center := false) -> void:
	var l = host._small(text, fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_color_override("font_color", color)
	l.position = pos
	l.size = size_
	host.doll.add_child(l)


static func _fill_equip(host) -> void:
	var gs := GameState
	var sc: Dictionary = DataDB.class_row(gs.class_id)
	var art := TextureRect.new()
	art.texture = Assets.tex(String(sc.get("portrait", "res://assets/portraits/hero_%s.png" % gs.class_id)))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = Vector2(112, 0)
	art.size = Vector2(312, 330)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.doll.add_child(art)
	var hs := gs.hero_combat_stats()
	host._doll_label("체력 %d · 공격 %d · 방어 %d\n이동 %d · 짐 %.0f" % [int(hs["hp"]), int(hs["atk"]), int(hs["def"]), int(SurvivalSystem.speed_now("road")), gs.carry_capacity()],
		Vector2(112, 340), Vector2(312, 60), 19, Color(0.12, 0.3, 0.12), true)
	for h in host.SLOT_HEADS:
		host._doll_label(String(h[0]), h[1], Vector2(220, 22), 17, Color(0.45, 0.2, 0.04))
	for slot in GameState.EQUIP_SLOTS + GameState.LIFE_SLOTS:
		var cur = host._worn(slot)
		var kind = String(host.SLOT_KO.get(slot, slot))
		var tip := "%s (비어 있음)" % kind
		if cur != "":
			tip = "%s\n%s\n%s" % [kind, gs.item_display_name(cur), host._stats_text(cur)]
		var b = host._cell(cur, gs.item_display_name(cur) if cur != "" else "", "", tip, slot == host.sel_slot and host.sel_comp == "", false, false, kind)
		b.custom_minimum_size = Vector2(104, 92)
		b.position = host.SLOT_POS.get(slot, Vector2.ZERO)
		b.size = Vector2(104, 92)
		if cur != "":  # 낀 칸에도 무슨 자리인지 남긴다
			var tag = host._small(kind, 13)
			tag.add_theme_color_override("font_color", Color(0.45, 0.3, 0.12))
			tag.position = Vector2(5, 1)
			b.add_child(tag)
			for ch in b.get_children():
				if ch is TextureRect:
					ch.position = Vector2(24, 12)
					ch.size = Vector2(56, 52)
				elif ch is Label and ch != tag:
					ch.position.y = 66
		b.pressed.connect(host._select_slot.bind(slot))
		host.doll.add_child(b)

	var worn_here = host._worn(host.sel_slot)
	var ids = gs.inventory.keys().filter(func(i): return host._fits(String(i), host.sel_slot))
	if worn_here != "" and not (worn_here in ids):
		ids.push_front(worn_here)
	host.empty_lbl.visible = true
	host.empty_lbl.text = "%s에 쓸 수 있는 것" % host.SLOT_KO.get(host.sel_slot, host.sel_slot) if not ids.is_empty() else "%s에 쓸 장비가 배낭에 없습니다." % host.SLOT_KO.get(host.sel_slot, host.sel_slot)
	if not (host.sel in ids):
		host.sel = worn_here if worn_here != "" else (String(ids[0]) if not ids.is_empty() else "")
	for id in ids:
		var sid := String(id)
		var err = "" if sid == worn_here else gs.can_equip(sid, host.sel_slot)
		var tip2 = gs.item_display_name(sid) + "\n" + host._stats_text(sid)
		if err != "":
			tip2 += "\n✕ " + err
		host._add_cell(sid, gs.item_display_name(sid), "착용" if sid == worn_here else "", tip2, host._select.bind(sid), sid == host.sel and host.sel_comp == "", sid == worn_here, err != "")
	host._fill_companions()
	if host.sel_comp != "":
		host._companion_detail(host.sel_comp)
		return
	if host.sel == "":
		host._detail_text("장비는 상점이나 제작으로 얻습니다.", Color(0.4, 0.3, 0.15), 18)
		return
	host._detail_head(host.sel, gs.item_display_name(host.sel), host._traits_text(host.sel))
	for ln in host._gear_effect_lines(host.sel):
		host._detail_text(ln, Color(0.12, 0.35, 0.15), 18)
	if host.sel != worn_here and worn_here != "":
		var cmp = host._compare_text(host.sel, worn_here)
		if cmp != "":
			host._detail_text("지금 것과 비교: " + cmp, Color(0.1, 0.25, 0.55), 18)
	if host.sel_slot == "mount" and host.sel == worn_here:
		host._detail_text("기력 %d" % int(gs.mount_stamina), Color(0.2, 0.1, 0.02))
	var sid2 = host.sel
	if sid2 == worn_here:
		host._action("벗기", false, func():
			GameState.unequip(host.sel_slot)
			host.refresh())
	else:
		var err2 = gs.can_equip(sid2, host.sel_slot)
		if err2 != "":
			host._detail_text("✕ " + err2, Color(0.65, 0.15, 0.05))
		host._action("착용", err2 != "", func():
			GameState.equip(sid2, host.sel_slot)
			host.refresh())


## 동료는 장비를 갈아 끼우지 않고, 저마다 전용 유물 하나를 지닌다(인연 퀘스트로 깨어남)
static func _fill_companions(host) -> void:
	var head := Label.new()
	head.text = "동료 전용 유물 (동료마다 1개)"
	head.add_theme_font_size_override("font_size", 18)
	head.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	host.comp_box.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	host.comp_box.add_child(row)
	for i in 3:
		var cid := String(GameState.party[i]) if i < GameState.party.size() else ""
		var b := Button.new()
		b.custom_minimum_size = Vector2(144, 128)
		var on := cid != "" and CompanionSystem.is_awakened(cid)
		var border = host.USABLE_GREEN if on else Color(0.72, 0.6, 0.42)
		if cid != "" and cid == host.sel_comp:
			border = Color(0.9, 0.42, 0.05)
		var sb = host._flat(Color(1.0, 0.97, 0.89), border, 4 if cid == host.sel_comp and cid != "" else 2)
		for k in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(k, sb)
		if cid == "":
			b.disabled = true
			var el = host._small("동료 없음", 16)
			el.position = Vector2(2, 50)
			el.size = Vector2(140, 22)
			b.add_child(el)
		else:
			var face := TextureRect.new()
			face.texture = Assets.portrait(cid)
			face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			face.position = Vector2(36, 4)
			face.size = Vector2(72, 76)
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(face)
			var nm = host._small(DataDB.display_name(cid), 15)
			nm.position = Vector2(4, 82)
			nm.size = Vector2(136, 20)
			b.add_child(nm)
			var stt = host._small("유물 깨어남" if on else "🔒 잠김", 14)
			stt.position = Vector2(4, 102)
			stt.size = Vector2(136, 20)
			b.add_child(stt)
			b.tooltip_text = String(DataDB.get_row(cid).get("signature_item", "전용 유물"))
			b.pressed.connect(func():
				host.sel_comp = cid
				host.refresh())
		row.add_child(b)


static func _companion_detail(host, cid: String) -> void:
	var r := DataDB.get_row(cid)
	var face := TextureRect.new()
	face.texture = Assets.portrait(cid)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(150, 170)
	host.detail.add_child(face)
	host._detail_text(DataDB.display_name(cid), Color(0.45, 0.2, 0.04), 26)
	host._detail_text("전용 유물: " + String(r.get("signature_item", "없음")), Color(0.3, 0.2, 0.1), 20)
	var parts := PackedStringArray()
	var bonus: Dictionary = r.get("signature_bonus", {})
	for k in bonus.keys():
		parts.append("%s +%d%%" % [host.STAT_KO.get(k, k), int(round(float(bonus[k]) * 100))])
	host._detail_text(" · ".join(parts), Color(0.12, 0.35, 0.15), 19)
	host._detail_text("지금 효과가 적용되고 있습니다." if CompanionSystem.is_awakened(cid) else "친밀도 50에서 열리는 인연 퀘스트를 마치면 효과가 켜집니다.", Color(0.4, 0.3, 0.15), 18)
