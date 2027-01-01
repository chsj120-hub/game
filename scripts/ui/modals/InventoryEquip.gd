class_name InventoryEquip
extends RefCounted
## 배낭의 장비·동료 화면 (GridInventoryModal 에서 분리).


static func _worn(host, slot: String) -> String:
	return String(GameState.equipped.get(slot, GameState.life_gear.get(slot, "")))


static func _fits(_host, id: String, slot: String) -> bool:
	return Inventory.fits_slot(id, slot)


static func _doll_label(host, text: String, pos: Vector2, size_: Vector2, fs: int, color: Color, center := false) -> void:
	var l = host._small(text, fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_color_override("font_color", color)
	l.position = pos
	l.size = size_
	host.doll.add_child(l)


## 능력치 하나: 마우스를 올리면 풍선 도움말, 누르면 오른쪽에 설명
static func _stat_btn(host, v: Array, at: Vector2, tip: String) -> void:
	var b := Button.new()
	b.text = String(v[1])
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = InventorySkill._wrap(tip)
	var on: bool = host.stat_sel == String(v[0])
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, UiKit.box(Color(1.0, 0.86, 0.52, 1.0 if on else (0.5 if st == "hover" else 0.0)), Color.TRANSPARENT, 0, 6, 2, 2))
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Assets.INDIGO if at.y < 360.0 else Assets.JADE)
	b.add_theme_font_size_override("font_size", 20 if at.y < 360.0 else 18)
	b.position = at
	b.size = Vector2(float(v[3]), 32)
	b.pressed.connect(host._select_stat.bind(String(v[0])))
	host.doll.add_child(b)


## 누른 능력치의 설명(고른 장비 설명 대신)
static func _show_stat(host) -> void:
	host._clear(host.detail)
	host._detail_text(String(HelpText.STAT_NAME.get(host.stat_sel, "")), Assets.INDIGO, 27)
	host._detail_text(HelpText.stat(host.stat_sel, GameState.hero_combat_stats()), Assets.UI_INK, 20)


static func _fill_equip(host) -> void:
	var gs := GameState
	var sc: Dictionary = DataDB.class_row(gs.class_id)
	var backing := Panel.new()
	backing.position = Vector2(112, 0)
	backing.size = Vector2(312, 414)
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.add_theme_stylebox_override("panel", host._flat(Color("f9ebca"), Color("b08748"), 2))
	host.doll.add_child(backing)
	var art := TextureRect.new()
	var hero_tex: Texture2D = Assets.mandeok_portrait() if gs.hero_name == "김만덕" else DialogueSystem.speaker("hero").get("portrait")
	art.texture = hero_tex if hero_tex != null else Assets.tex(String(sc.get("portrait", "res://assets/portraits/hero_%s.png" % gs.class_id)))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = Vector2(112, 6)
	art.size = Vector2(312, 294)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.doll.add_child(art)
	var hs := gs.hero_combat_stats()
	var plate: Label = host._small(gs.hero_name, 23)
	plate.position = Vector2(116, 294)
	plate.size = Vector2(304, 38)
	plate.clip_text = true
	plate.tooltip_text = gs.hero_name
	plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plate.add_theme_stylebox_override("normal", host._flat(Assets.INDIGO, Assets.BRASS, 1))
	plate.add_theme_color_override("font_color", Color("fff2d0"))
	host.doll.add_child(plate)
	var vals := [["hp", "체력 %d" % int(hs["hp"]), 0.0, 104.0], ["atk", "공격 %d" % int(hs["atk"]), 104.0, 104.0], ["def", "방어 %d" % int(hs["def"]), 208.0, 104.0],
		["move", "이동 %d" % int(SurvivalSystem.speed_now("road")), 0.0, 86.0], ["load", "짐 %.1f/%.0f" % [gs.carry_weight(), gs.carry_capacity()], 86.0, 128.0], ["crit", "급소 %d%%" % int(round(float(hs["crit"]) * 100.0)), 214.0, 98.0]]
	for i in vals.size():
		_stat_btn(host, vals[i], Vector2(112.0 + float(vals[i][2]), 338.0 if i < 3 else 374.0), HelpText.stat(String(vals[i][0]), hs))
	for h in host.SLOT_HEADS:
		host._doll_label(String(h[0]), h[1], Vector2(220, 22), 17, Color(0.45, 0.2, 0.04))
	for slot in GameState.EQUIP_SLOTS + GameState.LIFE_SLOTS:
		var cur = host._worn(slot)
		var kind = String(host.SLOT_KO.get(slot, slot))
		var tip := "%s (비어 있음)" % kind
		if cur != "":
			tip = "%s\n%s\n%s" % [kind, gs.item_display_name(cur), host._stats_text(cur)]
		var b = host._cell(cur, gs.item_display_name(cur) if cur != "" else "", "", tip, slot == host.sel_slot, false, false, kind)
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
		host._add_cell(sid, gs.item_display_name(sid), "착용" if sid == worn_here else "", tip2, host._select.bind(sid), sid == host.sel, sid == worn_here, err != "")
	if host.sel == "":
		host._detail_text("장비는 상점이나 제작으로 얻습니다.", Color(0.4, 0.3, 0.15), 18)
		return
	host._detail_head(host.sel, gs.item_display_name(host.sel), host._traits_text(host.sel))
	for ln in host._gear_effect_lines(host.sel):
		host._detail_text(ln, Color(0.12, 0.35, 0.15), 18)
	if host.sel != worn_here and worn_here != "":
		var cmp = host._compare_text(host.sel, worn_here)
		if cmp != "":
			host._detail_text("%s 대비 변화\n%s" % [gs.item_display_name(worn_here), cmp], Assets.INDIGO, 20)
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
