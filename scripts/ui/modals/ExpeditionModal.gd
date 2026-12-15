class_name ExpeditionModal
extends Control
## 동료 · 행단 5직책 · 친밀도(bond) · 객주 막사 통합 모달.

const POST_ORDER := ["guide", "steward", "medic", "guard", "chronicler"]

var info_lbl: Label
var posts_row: HBoxContainer
var party_box: VBoxContainer
var barracks_box: VBoxContainer
var pick_layer: PanelContainer
var pick_title: Label
var pick_list: VBoxContainer
var _picking_post: String = ""
var _days: int = 7  ## 파견 기간(7=일주일, 30=한 달)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(416, 20)
	panel.size = Vector2(1496, 684)
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var icon := TextureRect.new()
	icon.texture = Assets.ui_icon("expedition")
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(icon)
	var tl := Label.new()
	tl.text = "행단 편성 · 동료 · 객주 막사"
	Assets.title(tl, 32)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	head.add_child(tl)
	var close_b := Button.new()
	close_b.text = "닫기 ✕"
	close_b.custom_minimum_size = Vector2(110, 40)
	close_b.pressed.connect(close)
	head.add_child(close_b)

	info_lbl = Label.new()
	info_lbl.add_theme_font_size_override("font_size", 21)
	v.add_child(info_lbl)

	var plbl := Label.new()
	plbl.text = "▣ 행단 5직책 (적합 동료 배치 시 효과 ×1.5 · 친밀도에 따라 최대 ×1.15)"
	Assets.title(plbl, 26)
	plbl.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	v.add_child(plbl)

	posts_row = HBoxContainer.new()
	posts_row.add_theme_constant_override("separation", 10)
	v.add_child(posts_row)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1400, 360)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	var h1 := Label.new()
	h1.text = "▣ 동행 파티 (최대 3인)"
	Assets.title(h1, 26)
	h1.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	body.add_child(h1)
	party_box = VBoxContainer.new()
	party_box.add_theme_constant_override("separation", 8)
	body.add_child(party_box)
	var h2 := Label.new()
	h2.text = "▣ 객주 막사 대기 동료"
	Assets.title(h2, 26)
	h2.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	body.add_child(h2)
	barracks_box = VBoxContainer.new()
	barracks_box.add_theme_constant_override("separation", 8)
	body.add_child(barracks_box)

	_build_picker()
	hide()


func _build_picker() -> void:
	pick_layer = PanelContainer.new()
	pick_layer.position = Vector2(560, 120)
	pick_layer.size = Vector2(800, 460)
	pick_layer.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	pick_layer.hide()
	add_child(pick_layer)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pick_layer.add_child(v)
	var hd := HBoxContainer.new()
	v.add_child(hd)
	pick_title = Label.new()
	Assets.title(pick_title, 30)
	pick_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hd.add_child(pick_title)
	var cb := Button.new()
	cb.text = "닫기"
	cb.pressed.connect(func(): pick_layer.hide())
	hd.add_child(cb)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	pick_list = VBoxContainer.new()
	pick_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(pick_list)


func open() -> void:
	pick_layer.hide()
	refresh()
	show()
	move_to_front()


func close() -> void:
	pick_layer.hide()
	hide()


func refresh() -> void:
	var gs := GameState
	OutpostSystem.settle_due()
	var here := CompanionSystem.can_use_barracks()
	info_lbl.text = "파티 %d/3 · 막사 %d/%d슬롯 %s · 동료 짐 무게 +%d\n파견소: %s%s" % [
		gs.party.size(), gs.barracks.size(), CompanionSystem.barracks_slots(),
		"(파티 편성 가능)" if here else "(파티 편성은 객주·주막·병영에서)", int(gs.companion_carry()),
		OutpostSystem.menu_hint(), "" if OutpostSystem.at_home() else " · 거점 밖: 편지 요금 추가"
	]
	for c in posts_row.get_children():
		c.queue_free()
	for p in POST_ORDER:
		_add_post_card(p)
	for c in party_box.get_children():
		c.queue_free()
	if gs.party.is_empty():
		var el := Label.new()
		el.text = "동행 중인 동료가 없습니다."
		party_box.add_child(el)
	for cid in gs.party:
		_add_party_row(String(cid), here)
	for c in barracks_box.get_children():
		c.queue_free()
	if gs.barracks.is_empty():
		var el2 := Label.new()
		el2.text = "막사에 대기 중인 동료가 없습니다."
		barracks_box.add_child(el2)
	for cid in gs.barracks:
		_add_barracks_row(String(cid), here)


func _add_post_card(post: String) -> void:
	var meta: Dictionary = CompanionSystem.POSTS[post]
	var cid := String(GameState.expedition_posts.get(post, ""))
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(272, 134)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.89, 0.96)
	sb.border_color = Color(0.82, 0.62, 0.2) if cid != "" else Color(0.55, 0.4, 0.22, 0.5)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var t := Label.new()
	t.text = String(meta["name"])
	Assets.title(t, 26)
	t.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	v.add_child(t)
	var d := Label.new()
	d.text = String(meta["desc"])
	d.add_theme_font_size_override("font_size", 18)
	v.add_child(d)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	v.add_child(hb)
	if cid != "":
		var pt := Assets.party_sprite(cid)
		if pt:
			var tr := TextureRect.new()
			tr.texture = pt
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.custom_minimum_size = Vector2(64, 64)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			hb.add_child(tr)
		var fit := " ★적합" if CompanionSystem.post_match(cid, post) else ""
		var nm := Label.new()
		nm.text = "%s%s\n친밀 ×%.2f" % [DataDB.display_name(cid), fit, CompanionSystem.bond_mult(cid)]
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 18)
		hb.add_child(nm)
		var clr := Button.new()
		clr.text = "해제"
		clr.pressed.connect(func():
			CompanionSystem.clear_post(post)
			refresh())
		hb.add_child(clr)
	else:
		var b := Button.new()
		b.text = "동료 배치 +"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_open_picker.bind(post))
		hb.add_child(b)
	posts_row.add_child(card)


func _clear_pick_list() -> void:
	for c in pick_list.get_children():
		pick_list.remove_child(c)
		c.queue_free()


func _open_picker(post: String) -> void:
	_picking_post = post
	pick_title.text = "%s 직책 배치 — 동료 선택" % String(CompanionSystem.POSTS[post]["name"])
	_clear_pick_list()
	for cid in GameState.companions.keys():
		var c := String(cid)
		if GameState.dispatch.has(c):
			continue
		var fit := " ★적합(×1.5)" if CompanionSystem.post_match(c, post) else ""
		var b := Button.new()
		b.text = "%s%s — 친밀도 %d/100" % [DataDB.display_name(c), fit, CompanionSystem.bond_of(c)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(720, 42)
		b.pressed.connect(func():
			var err := CompanionSystem.assign_post(_picking_post, c)
			if err != "":
				GameState.note(err)
			pick_layer.hide()
			refresh())
		pick_list.add_child(b)
	if pick_list.get_child_count() == 0:
		var l := Label.new()
		l.text = "배치 가능한 동료가 없습니다."
		pick_list.add_child(l)
	pick_layer.show()
	pick_layer.move_to_front()


func _open_gift_picker(cid: String) -> void:
	pick_title.text = "%s에게 선물 건네기 (현재 친밀도 %d/%d)" % [DataDB.display_name(cid), CompanionSystem.bond_of(cid), CompanionSystem.bond_cap(cid)]
	_clear_pick_list()
	var gs := GameState
	for raw_id in gs.inventory.keys():
		var iid := String(raw_id)
		if int(gs.inventory[raw_id]) <= 0 or not CompanionSystem.is_gift_item(iid):
			continue
		var pv := CompanionSystem.gift_bond_preview(cid, iid)
		var tag := " ★선호" if bool(pv["matched"]) else ""
		var b := Button.new()
		b.text = "%s ×%d%s — 친밀도 +%d" % [gs.item_display_name(iid), int(gs.inventory[raw_id]), tag, int(pv["final"])]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(720, 42)
		b.pressed.connect(func():
			var err := CompanionSystem.give_gift(cid, iid, false)
			if err != "":
				GameState.note(err)
			pick_layer.hide()
			refresh())
		pick_list.add_child(b)
	if pick_list.get_child_count() == 0:
		var l := Label.new()
		l.text = "선물 가능한 아이템(선물·풍미 소모품·특산물)이 없습니다."
		pick_list.add_child(l)
	pick_layer.show()
	pick_layer.move_to_front()


func _open_skill_picker(cid: String) -> void:
	pick_title.text = "%s 전투 협공 기술 선택 (1종 장착)" % DataDB.display_name(cid)
	_clear_pick_list()
	var cur := CompanionSystem.selected_skill(cid)
	for raw_sid in CompanionSystem.skills_of(cid):
		var sid := String(raw_sid)
		var sk := DataDB.skill(sid)
		var b := Button.new()
		b.text = "%s%s [%dAP] — %s" % ["✔ " if sid == cur else "", String(sk.get("name", sid)), int(sk.get("ap_cost", 1)), String(sk.get("desc", ""))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(760, 44)
		b.pressed.connect(func():
			CompanionSystem.set_selected_skill(cid, sid)
			pick_layer.hide()
			refresh())
		pick_list.add_child(b)
	pick_layer.show()
	pick_layer.move_to_front()


func _open_dismiss_confirm(cid: String) -> void:
	var nm := DataDB.display_name(cid)
	var ct := CompanionSystem.tier_of(cid)
	var bond := CompanionSystem.bond_of(cid)
	pick_title.text = "⚠ 동료 해고 경고 — %s" % nm
	_clear_pick_list()
	var warn := Label.new()
	warn.text = "%s 동료를 해고하시겠습니까?\n\n• 해고 시 현재 등급(%d등급)과 친밀도(%d)·각성 상태가 모두 초기화됩니다.\n• 다시 합류시키려면 처음 영입 퀘스트부터 다시 시작해야 합니다." % [nm, ct, bond]
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.custom_minimum_size = Vector2(740, 100)
	warn.add_theme_font_size_override("font_size", 19)
	warn.add_theme_color_override("font_color", Color(0.62, 0.12, 0.08))
	pick_list.add_child(warn)
	var ok_btn := Button.new()
	ok_btn.text = "예, 해고합니다 (등급·친밀도 초기화)"
	ok_btn.custom_minimum_size = Vector2(720, 44)
	ok_btn.pressed.connect(func():
		var err := CompanionSystem.dismiss_companion(cid)
		if err != "":
			GameState.note(err)
		pick_layer.hide()
		refresh())
	pick_list.add_child(ok_btn)
	var cancel_btn := Button.new()
	cancel_btn.text = "아니오, 유지합니다"
	cancel_btn.custom_minimum_size = Vector2(720, 44)
	cancel_btn.pressed.connect(func(): pick_layer.hide())
	pick_list.add_child(cancel_btn)
	pick_layer.show()
	pick_layer.move_to_front()


func _add_party_row(cid: String, here: bool) -> void:
	var row := DataDB.get_row(cid)
	var ct := CompanionSystem.tier_of(cid)
	var star := int(GameState.companions.get(cid, {}).get("star", 1))
	var bond := CompanionSystem.bond_of(cid)
	var awk := CompanionSystem.is_awakened(cid)
	var sig_name := String(row.get("signature_item", ""))
	var sig_txt := ""
	if sig_name != "":
		sig_txt = "\n★ 전용 유물: %s [활성]" % sig_name if awk else "\n🔒 전용 유물: %s (친밀도 50 인연 퀘스트)" % sig_name
	var cb_: Variant = row.get("carry_bonus", row.get("capture_profile", {}).get("companion_bonuses", {}).get("carry", 0))
	var nq := CompanionSystem.next_promotion(cid)
	var nxt := "최고 등급" if nq.is_empty() else "승급: %s (%s)" % [String(nq["name"]), CompanionSystem.promotion_lock(cid, nq) if CompanionSystem.promotion_lock(cid, nq) != "" else "퀘스트 수락 가능"]
	var sel_sk := CompanionSystem.selected_skill(cid)
	var sel_nm := String(DataDB.skill(sel_sk).get("name", sel_sk)) if sel_sk != "" else "-"
	var wage_txt := "일급 0냥(영령)" if CompanionSystem.is_spirit(cid) else ("일급 %d냥" % CompanionSystem.daily_wage_of(cid))
	var badge := CompanionSystem.kind_badge(cid)
	var bprefix := (badge + " ") if badge != "" else ""
	var box := _card_row(cid, "%s%d등급 ★%d %s (숙련 ×%.2f · %s · 짐 +%d)\n지식 %s · 친밀도 %d/%d · 협공: %s · %s%s" % [
		bprefix, ct, star, DataDB.display_name(cid), Balance.companion_skill_mult(ct, star), wage_txt, int(cb_),
		CompanionSystem.knowledge_text(cid), bond, CompanionSystem.bond_cap(cid), sel_nm, nxt, sig_txt
	])
	if CompanionSystem.skills_of(cid).size() > 1:
		var sk_btn := Button.new()
		sk_btn.text = "기예 변경"
		sk_btn.custom_minimum_size = Vector2(96, 40)
		sk_btn.pressed.connect(_open_skill_picker.bind(cid))
		box.add_child(sk_btn)
	var gift_btn := Button.new()
	gift_btn.text = "선물"
	gift_btn.custom_minimum_size = Vector2(80, 40)
	var gift_done := int(GameState.daily_limits.get("gift:" + cid, -1)) == GameState.day()
	gift_btn.disabled = not CompanionSystem.can_gift_here() or gift_done
	gift_btn.tooltip_text = "오늘 선물 완료" if gift_done else ("주막·객주·누각에서 선물 전달" if not CompanionSystem.can_gift_here() else "보유 선물 전달")
	gift_btn.pressed.connect(_open_gift_picker.bind(cid))
	box.add_child(gift_btn)
	var btn := Button.new()
	btn.text = "막사로"
	btn.disabled = not here
	btn.custom_minimum_size = Vector2(110, 40)
	btn.pressed.connect(func():
		var err := CompanionSystem.to_barracks(cid)
		if err != "":
			GameState.note(err)
		refresh())
	box.add_child(btn)


func _add_barracks_row(cid: String, here: bool) -> void:
	var dp: Dictionary = GameState.dispatch.get(cid, {})
	var dp_txt := " · 파견: " + OutpostSystem.status_text(cid) if not dp.is_empty() else ""
	var is_sp := CompanionSystem.is_spirit(cid)
	var badge := CompanionSystem.kind_badge(cid)
	var bprefix := (badge + " ") if badge != "" else ""
	var upk_txt := "월 유지비 0냥(영령)" if is_sp else ("월 유지비 %d냥" % CompanionSystem.monthly_barracks_upkeep(cid))
	var box := _card_row(cid, "%s%d등급 ★%d %s — 막사 대기%s · %s (친밀도 %d/%d)" % [
		bprefix, CompanionSystem.tier_of(cid), int(GameState.companions.get(cid, {}).get("star", 1)),
		DataDB.display_name(cid), dp_txt, upk_txt, CompanionSystem.bond_of(cid), CompanionSystem.bond_cap(cid)
	])
	var to_p := Button.new()
	to_p.text = "동행"
	to_p.disabled = not here or not dp.is_empty()
	to_p.pressed.connect(func():
		var err := CompanionSystem.to_party(cid)
		if err != "":
			GameState.note(err)
		refresh())
	box.add_child(to_p)
	var dis_btn := Button.new()
	dis_btn.text = "해고"
	dis_btn.disabled = not dp.is_empty()
	dis_btn.tooltip_text = "파견 복귀 후 해고 가능" if not dp.is_empty() else "해고 시 등급·친밀도 초기화 (영입 퀘스트부터 재시작)"
	dis_btn.pressed.connect(_open_dismiss_confirm.bind(cid))
	box.add_child(dis_btn)
	if not dp.is_empty() or is_sp:
		return
	var per := Button.new()
	per.text = "기간: " + String(OutpostSystem.PERIODS[_days]["name"])
	per.pressed.connect(func():
		_days = 30 if _days == 7 else 7
		refresh())
	box.add_child(per)
	var jobs := HFlowContainer.new()  # 파견 종류가 많아 카드 아래 줄바꿈 행에 놓는다
	barracks_box.add_child(jobs)
	for dt in OutpostSystem.open_ids():
		var def := OutpostSystem.type_def(String(dt))
		var q := OutpostSystem.quote(String(dt), _days)
		var db_btn := Button.new()
		db_btn.text = "%s%s %d냥" % ["★ " if def.has("node") else "", def["name"], int(q["total"])]
		db_btn.tooltip_text = "%s수당 %d + 편지 %d냥 · %d일간 묶임" % [String(def.get("desc", "")) + "\n" if def.has("desc") else "", int(q["fee"]), int(q["letter"]), _days]
		db_btn.pressed.connect(func():
			var err := CompanionSystem.send_dispatch(cid, String(dt), _days)
			if err != "":
				GameState.note(err)
			refresh())
		jobs.add_child(db_btn)


func _card_row(cid: String, text: String) -> HBoxContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.89, 0.92)
	sb.border_color = Color(0.55, 0.4, 0.22, 0.5)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var pt := Assets.party_sprite(cid)
	if pt:
		var tr := TextureRect.new()
		tr.texture = pt
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.custom_minimum_size = Vector2(88, 88)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 20)
	h.add_child(l)
	if DataDB.node_has(GameState.current_node, "gaekju") or true:
		pass
	if cid in GameState.party:
		party_box.add_child(p)
	else:
		barracks_box.add_child(p)
	return h
