class_name InventorySkill
extends RefCounted
## [인물과 장비]의 기술 쪽: 왼쪽에서 자리를 고르고, 가운데에서 그 자리에 끼울 기술을 고르고, 오른쪽에서 설명을 보고 갈아 끼운다.
## 자리 이름(host.skill_slot): basic · class · a0~a3(전투 기술) · p0~p2(몸에 익힌 솜씨) · f:<5단계 특기 id>

const CARD_W := 264.0
const CARD_H := 62.0


static func _equipped(kind: String) -> Array:
	return GameState.equipped_active_skills if kind == "a" else GameState.equipped_passive_skills


static func _row(kind: String, id: String) -> Dictionary:
	return DataDB.skill(id) if kind == "a" else GameState._equip_passive_row(id)


static func _icon(kind: String, id: String) -> Texture2D:
	if kind == "a":
		return Assets.tex("res://assets/ui/%s.png" % BattleCard._skill_art(id, DataDB.skill(id)))
	return Assets.act_icon("meditate")


static func _desc(row: Dictionary) -> String:
	return String(row.get("desc", "")).trim_prefix("패시브: ")


static func _innate_name() -> String:
	return String(DataDB.class_row(GameState.class_id).get("passive", {}).get("name", ""))


## 그 자리에 끼운 것("" = 빈자리)
static func _at(slot: String) -> String:
	if not (slot.left(1) in ["a", "p"]) or slot.length() != 2:
		return ""
	var arr := _equipped(slot.left(1))
	var i := int(slot.substr(1))
	return String(arr[i]) if i < arr.size() else ""


static func _fill(host) -> void:
	var gs := GameState
	var na := gs.active_skill_slots()
	var np := gs.passive_skill_slots()
	if not _valid(host.skill_slot, na, np):
		host.skill_slot = "a0"
	var y := 0.0
	_head(host, "늘 지니는 것", y)
	var basic := gs.hero_basic_skill()
	_card(host, "basic", String(DataDB.skill(basic).get("name", basic)), "기본 기술", _icon("a", basic), _desc(DataDB.skill(basic)), Vector2(0, y + 26))
	_card(host, "class", _innate_name(),"타고난 솜씨", Assets.class_icon(gs.class_id), HelpText.innate(gs.class_id), Vector2(CARD_W + 10, y + 26))
	y += 26 + CARD_H + 12
	_head(host, "전투 기술 %d / %d자리%s" % [gs.equipped_active_skills.size(), na, "" if na >= 4 else " (신분 4단계에 한 자리 더)"], y)
	y = _slots(host, "a", na, y + 26) + 12
	_head(host, "몸에 익힌 솜씨 %d / %d자리 (끼워 두면 늘 힘을 냅니다)" % [gs.equipped_passive_skills.size(), np], y)
	y = _slots(host, "p", np, y + 26) + 12
	var open: Array = DataDB.classes_doc.get("four_passives", []).filter(func(p): return gs.has_life_passive(String(p["id"])))
	if not open.is_empty():
		_head(host, "지식 5단계 특기 (자리를 차지하지 않습니다)", y)
		var w := (CARD_W * 2 + 10 - 6.0 * (mini(4, open.size()) - 1)) / mini(4, open.size())
		for i in open.size():
			var b: Button = host._btn(String(open[i]["name"]), int(w), host._select_skill_slot.bind("f:" + String(open[i]["id"])))
			b.tooltip_text = String(HelpText.FOUR.get(String(open[i]["id"]), ""))
			b.clip_text = true
			b.add_theme_font_size_override("font_size", 16)
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, UiKit.box(Color(1.0, 0.97, 0.89) if st == "normal" else Color(1.0, 0.9, 0.66), Color(0.72, 0.6, 0.42), 2, 6, 3, 2))
			b.position = Vector2((i % 4) * (w + 6), y + 26 + (i / 4) * 42)
			b.size = Vector2(w, 36)
			if host.skill_slot == "f:" + String(open[i]["id"]):
				b.add_theme_stylebox_override("normal", UiKit.box(Color(1.0, 0.86, 0.52), Color(0.9, 0.42, 0.05), 3, 6, 3, 2))
			host.doll.add_child(b)
	_choices(host)


static func _valid(slot: String, na: int, np: int) -> bool:
	if slot in ["basic", "class"] or slot.begins_with("f:"):
		return true
	return slot.length() == 2 and int(slot.substr(1)) < (na if slot.left(1) == "a" else np)


static func _head(host, text: String, y: float) -> void:
	host._doll_label(text, Vector2(0, y), Vector2(540, 24), 18, Color(0.45, 0.2, 0.04))


static func _slots(host, kind: String, n: int, y: float) -> float:
	for i in n:
		var id := _at("%s%d" % [kind, i])
		var row := _row(kind, id) if id != "" else {}
		_card(host, "%s%d" % [kind, i], String(row.get("name", id)) if id != "" else "빈자리", "%d번 자리" % (i + 1), _icon(kind, id) if id != "" else null,
			_desc(row) if id != "" else "누르고 오른쪽에서 끼울 것을 고릅니다", Vector2((i % 2) * (CARD_W + 10), y + (i / 2) * (CARD_H + 8)))
	return y + ceilf(n / 2.0) * (CARD_H + 8) - 8


static func _card(host, slot: String, nm: String, small: String, icon: Texture2D, tip: String, at: Vector2) -> void:
	var b := _tile(host, nm, small, icon, host.skill_slot == slot, CARD_W)
	b.tooltip_text = _wrap("%s\n%s" % [nm, tip])
	b.position = at
	b.size = Vector2(CARD_W, CARD_H)
	b.pressed.connect(host._select_skill_slot.bind(slot))
	host.doll.add_child(b)


static func _tile(host, nm: String, small: String, icon: Texture2D, on: bool, w: float) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, CARD_H)
	var col := Color(0.9, 0.42, 0.05) if on else Color(0.72, 0.6, 0.42)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, host._flat(Color(1.0, 0.86, 0.52) if on else (Color(1.0, 0.9, 0.66) if st == "hover" else Color(1.0, 0.97, 0.89)), col, 4 if on else 2))
	if icon != null:
		var ic := TextureRect.new()
		ic.texture = icon
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(10, 9)
		ic.size = Vector2(44, 44)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
	for t in [[nm, 20, 6.0, Assets.UI_INK], [small, 15, 35.0, Color(0.5, 0.36, 0.16)]]:
		var l: Label = host._small(t[0], t[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.add_theme_color_override("font_color", t[3])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.position = Vector2(64, t[2])
		l.size = Vector2(w - 72, 26)
		b.add_child(l)
	return b


## 가운데 목록(그 자리에 끼울 수 있는 것)과 오른쪽 설명·단추
static func _choices(host) -> void:
	var gs := GameState
	var slot: String = host.skill_slot
	host.empty_lbl.visible = true
	if slot == "basic":
		host.empty_lbl.text = "기본 기술은 늘 쓸 수 있고 바꾸지 않습니다."
		var b := gs.hero_basic_skill()
		_show(host, _icon("a", b), String(DataDB.skill(b).get("name", b)), "기본 기술", _desc(DataDB.skill(b)))
		return
	if slot == "class":
		host.empty_lbl.text = "주인공이 처음부터 지닌 솜씨입니다. 늘 힘을 내며 바꾸지 않습니다."
		_show(host, Assets.class_icon(gs.class_id), "「%s」" % _innate_name(),"타고난 솜씨", HelpText.innate(gs.class_id))
		return
	if slot.begins_with("f:"):
		var fid := slot.substr(2)
		host.empty_lbl.text = "지식이 5단계가 되면 저절로 열리고 늘 힘을 냅니다."
		for p in DataDB.classes_doc.get("four_passives", []):
			if String(p["id"]) == fid:
				_show(host, Assets.act_icon("meditate"), "「%s」" % p["name"], "지식 5단계 특기", String(HelpText.FOUR.get(fid, "")))
		return
	var kind := slot.left(1)
	var now := _at(slot)
	var ids: Array = (gs.available_active_skills() if kind == "a" else gs.learned_passives).duplicate()
	if now != "" and not (now in ids):
		ids.push_front(now)
	if not (host.sel in ids):
		host.sel = now if now != "" else ""
	host.empty_lbl.text = "%d번 자리에 끼울 %s을 고르세요" % [int(slot.substr(1)) + 1, "기술" if kind == "a" else "솜씨"]
	if ids.size() <= 1 or ids.all(func(i): return i in _equipped(kind)):
		host.empty_lbl.text += "\n(아직 바꿔 끼울 다른 것이 없습니다. %s)" % ("이야기를 진행하거나 기술이 깃든 장비를 얻으면 늘어납니다" if kind == "a" else "향교·사찰·병영에서 강론을 들으면 늘어납니다")
	for raw in ids:
		var id := String(raw)
		var i := _equipped(kind).find(id)
		var where := "지금 이 자리" if id == now else ("%d번 자리에 있음" % (i + 1) if i >= 0 else "끼우지 않음")
		var b := _tile(host, String(_row(kind, id).get("name", id)), where, _icon(kind, id), id == host.sel, 430.0)
		b.tooltip_text = _wrap(_desc(_row(kind, id)))
		b.pressed.connect(host._select.bind(id))
		host.grid.add_child(b)
	if host.sel == "":
		host._detail_text("빈자리입니다. 가운데에서 끼울 것을 고르세요.", Color(0.4, 0.3, 0.15), 20)
		return
	var row := _row(kind, host.sel)
	var note := "행동력 %d" % int(row.get("ap_cost", 1)) if kind == "a" else String(row.get("source", ""))
	_show(host, _icon(kind, host.sel), String(row.get("name", host.sel)), note, _desc(row))
	if kind == "a":
		host._detail_text("위력 1.00은 공격력 그대로, 대기는 다시 쓰기까지 쉬는 턴입니다.", Color(0.4, 0.3, 0.15), 16)
	var sid: String = host.sel
	if sid == now:
		host._action("빼기", false, func():
			if kind == "a":
				GameState.unequip_active_skill(sid)
			else:
				GameState.unequip_passive_skill(sid)
			host.sel = ""
			host.refresh())
		return
	if now != "":
		host._detail_text("지금 이 자리: %s\n%s" % [_row(kind, now).get("name", now), _desc(_row(kind, now))], Assets.INDIGO, 17)
	host._action("자리 맞바꾸기" if sid in _equipped(kind) and now != "" else ("갈아 끼우기" if now != "" else "끼우기"), sid in _equipped(kind) and now == "", func():
		put(slot, sid)
		host.refresh())


## 그 자리에 끼운다. 다른 자리에 있던 것이면 서로 자리를 바꾼다
static func put(slot: String, id: String) -> void:
	var kind := slot.left(1)
	var i := int(slot.substr(1))
	var arr := _equipped(kind)
	var j := arr.find(id)
	if j >= 0:
		if i < arr.size():
			arr[j] = arr[i]
			arr[i] = id
			GameState.stats_changed.emit()
		return
	var err := GameState.equip_active_skill(id, i) if kind == "a" else GameState.equip_passive_skill(id, i)
	if err != "":
		GameState.note(err)
	else:
		AudioManager.play_sfx("ui_click")


static func _show(host, icon: Texture2D, nm: String, kind: String, desc: String) -> void:
	var ic := TextureRect.new()
	ic.texture = icon
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(72, 72)
	host.detail.add_child(ic)
	host._detail_text(nm, Assets.INDIGO, 27)
	host._detail_text(kind, Color(0.4, 0.3, 0.15), 18)
	host._detail_text(desc, Assets.UI_INK, 20)


## 풍선 도움말이 한 줄로 길게 늘어나지 않게 끊는다
static func _wrap(t: String) -> String:
	var out := ""
	for ln in t.split("\n"):
		var n := 0
		for w in ln.split(" "):
			if n > 0 and n + w.length() > 34:
				out += "\n"
				n = 0
			elif n > 0:
				out += " "
				n += 1
			out += w
			n += w.length()
		out += "\n"
	return out.strip_edges()
