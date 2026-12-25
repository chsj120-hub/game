class_name TradeLedgerModal
extends Control
## 무역 장부 2탭 모달:
##  0: 시세 장부(아이콘 칸) — 내 짐의 최고 매각처·가 본 장터 시세
##  1: 장터 소식 — 5일장 시세 변동 + 24절기 대형 장시
##  (라이벌 상단 계약·소문은 객주의 [상단 계약·소문]으로 옮겼다)

var tab: int = 0
var title_lbl: Label
var info_lbl: Label
var list_box: VBoxContainer
var _tab_btns: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(424, 24)
	panel.size = Vector2(1400, 676)
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var icon := TextureRect.new()
	icon.texture = Assets.ui_icon("ledger")
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(icon)
	title_lbl = Label.new()
	title_lbl.text = "팔도 무역 장부"
	Assets.title(title_lbl, 32)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	head.add_child(title_lbl)
	var close_b := Button.new()
	close_b.text = "닫기 ✕"
	close_b.custom_minimum_size = Vector2(110, 40)
	close_b.pressed.connect(close)
	head.add_child(close_b)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	var names := ["시세 장부", "장터 소식"]
	for i in names.size():
		var tb := Button.new()
		tb.text = names[i]
		tb.custom_minimum_size = Vector2(220, 40)
		tb.pressed.connect(_set_tab.bind(i))
		tabs.add_child(tb)
		_tab_btns.append(tb)

	info_lbl = Label.new()
	info_lbl.add_theme_font_size_override("font_size", 21)
	v.add_child(info_lbl)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1300, 470)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)
	hide()


func open(initial_tab: int = 0) -> void:
	tab = clampi(initial_tab, 0, 1)
	MarketEventSystem.ensure_cycle()
	refresh()
	show()
	move_to_front()


func close() -> void:
	hide()


func _set_tab(i: int) -> void:
	tab = i
	AudioManager.play_sfx("page_turn")
	refresh()


func refresh() -> void:
	for i in _tab_btns.size():
		(_tab_btns[i] as Button).modulate = Color(1.2, 1.05, 0.7) if i == tab else Color(1, 1, 1)
	for c in list_box.get_children():
		c.queue_free()
	var gs := GameState
	info_lbl.text = "현재 위치: %s (%s) · %s · 쌀 시세 %d냥 · 장 주기 #%d" % [DataDB.display_name(gs.current_node), DataDB.display_name(gs.current_region), gs.solar_term(), Balance.regional_rice_price(gs.current_region), TradeSystem.market_cycle_id() + 1]
	match tab:
		0: _build_ledger()
		1: _build_news()


func _build_ledger() -> void:
	var gs := GameState
	var held_specs := []
	for id in gs.inventory.keys():
		if DataDB.sheet_of(String(id)) == "03_specialties.json:specialties":
			held_specs.append(String(id))
	if not held_specs.is_empty():
		_add_head("내 짐 — 어디에 팔면 좋은가")
		var fl := _flow()
		for sid in held_specs:
			var h := MarketEventSystem.best_sell_hint(sid)
			var sub := "여기 %d냥" % TradeSystem.sell_price(sid)
			if not h.is_empty():
				sub += "\n▲ %s %d냥" % [DataDB.display_name(String(h["region"])), int(h["price"])]
			_chip(fl, Assets.any_icon(sid), "%s ×%d" % [DataDB.display_name(sid), gs.count(sid)], sub, Color(0.85, 0.58, 0.12))
	if gs.has_life_passive("pas_sang"):
		_add_head("보부상 통문 — 원산지에서 사서 먼 곳에 팔기")
		var fl2 := _flow()
		for rrow in DataDB.regions():
			var rkey := String(rrow["id"])
			for sp in DataDB.table("03_specialties.json", "specialties"):
				if String(sp.get("region", "")) == rkey:
					var spid := String(sp["id"])
					var best_h := MarketEventSystem.best_sell_hint(spid)
					_chip(fl2, Assets.any_icon(spid), DataDB.display_name(spid), "%s %d냥\n▲ %s %d냥" % [DataDB.display_name(rkey), TradeSystem.sell_price_at(spid, rkey), DataDB.display_name(String(best_h.get("region", rkey))), int(best_h.get("price", 0))], Color(0.55, 0.4, 0.22))
					break
	_add_head("가 본 장터의 시세 (%d / 17 권역)" % gs.price_ledger.size())
	if gs.price_ledger.is_empty():
		_add_row("아직 시세 기록이 없습니다. 장터가 있는 거점에 들르면 적어 둡니다.")
		return
	for reg in gs.price_ledger.keys():
		var rec: Dictionary = gs.price_ledger[reg]
		var lab := Label.new()
		lab.text = "%s · %s  (%d일차)" % [DataDB.display_name(String(reg)), DataDB.display_name(String(rec.get("node", ""))), int(rec.get("day", 1))]
		lab.add_theme_font_size_override("font_size", 22)
		lab.add_theme_color_override("font_color", Color(0.35, 0.18, 0.05))
		list_box.add_child(lab)
		var fl3 := _flow()
		var items: Dictionary = rec.get("items", {})
		var n := 0
		for iid in items.keys():
			var it: Dictionary = items[iid]
			_chip(fl3, Assets.any_icon(String(iid)), DataDB.display_name(String(iid)), "사 %d · 팔 %d" % [int(it.get("buy", 0)), int(it.get("sell", 0))], Color(0.55, 0.4, 0.22))
			n += 1
			if n >= 8:
				break


## 5일장 시세 변동 + 24절기 대형 장시를 칸으로
func _build_news() -> void:
	_add_head("이번 장의 소식")
	var fl := _flow()
	for b in GameState.market_booms:
		var reg := DataDB.display_name(String(b.get("region", "*"))) if String(b.get("region", "*")) != "*" else "팔도 전역"
		_chip(fl, Assets.ui_icon("ledger"), "%s · %s" % [reg, b.get("name", "")], "매도 ×%.2f · 매입 ×%.2f\n%s" % [float(b.get("sell_mult", 1.0)), float(b.get("buy_mult", 1.0)), RivalSystem.boom_reason(b)], Color(0.55, 0.4, 0.22), 300)
	if GameState.market_booms.is_empty():
		_add_row("이번 장에는 특별한 소식이 없습니다.")
	if RivalSystem.active():
		var here := GameState.current_region
		_add_row("%s의 %s %d/100 — %s" % [DataDB.display_name(here), RivalSystem.turf_name(), RivalSystem.turf(here), "겨루는 이들이 일을 가져가지 않습니다." if RivalSystem.secure(here) else "맡지 않은 청부는 장날에 다른 이들이 먼저 가져갈 수 있습니다."])
	var term := GameState.solar_term()
	_add_head("대형 장시 달력 (지금 절기: %s)" % term)
	var fl2 := _flow()
	for f in MarketEventSystem.doc().get("seasonal_fairs", []):
		var open_now: bool = term in f.get("solar_terms", [])
		_chip(fl2, Assets.ui_icon("ledger"), ("★ " if open_now else "") + String(f.get("name", "")), "%s\n%s 매입 −%d%% · 매도 +%d%%" % [DataDB.display_name(String(f.get("node", ""))), "·".join(PackedStringArray(f.get("solar_terms", []))), int(round(float(f.get("buy_discount", 0)) * 100)), int(round(float(f.get("sell_bonus", 0)) * 100))],
			Color(0.85, 0.58, 0.12) if open_now else Color(0.55, 0.4, 0.22), 300)


func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 10)
	f.add_theme_constant_override("v_separation", 10)
	f.custom_minimum_size = Vector2(1280, 0)
	list_box.add_child(f)
	return f


## 아이콘 + 이름 + 두 줄 풀이의 작은 카드
func _chip(parent: Control, icon: Texture2D, title: String, sub: String, border_col: Color, w: int = 200) -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(w, 96)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.89, 0.92)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	if icon:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.custom_minimum_size = Vector2(52, 52)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	var l := Label.new()
	l.text = title + "\n" + sub
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(0.25, 0.12, 0.04))
	h.add_child(l)
	parent.add_child(p)


func _add_head(text: String) -> void:
	var l := Label.new()
	l.text = text
	Assets.title(l, 28)
	l.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	list_box.add_child(l)


func _add_row(text: String, icon: Texture2D = null, border_col: Color = Color(0.55, 0.4, 0.22, 0.55)) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.96, 0.89, 0.92)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	if icon:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.custom_minimum_size = Vector2(48, 48)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 20)
	h.add_child(l)
	list_box.add_child(p)
