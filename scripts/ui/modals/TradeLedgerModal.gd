class_name TradeLedgerModal
extends Control
## 무역 장부 4탭 모달:
##  0: 방문 시세 장부 · 최고 매각 권역 추천
##  1: 5일장 시세 변동(유행·품귀·풍년)
##  2: 24절기 대형 장시/축제 달력
##  3: 3대 라이벌 상단(송상·만상·내상) 계약 납품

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
	var names := ["방문 시세 장부", "5일장 시세 변동", "24절기 대형 장시", "3대 라이벌 상단"]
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
	tab = clampi(initial_tab, 0, 3)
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
		1: _build_booms()
		2: _build_fairs()
		3: _build_rivals()


func _build_ledger() -> void:
	var gs := GameState
	var held_specs := []
	for id in gs.inventory.keys():
		if DataDB.sheet_of(String(id)) == "03_specialties.json:specialties":
			held_specs.append(String(id))
	if not held_specs.is_empty():
		_add_head("보유 특산물 최고 매각 추천 (장부 기록 기준)")
		for sid in held_specs:
			var h := MarketEventSystem.best_sell_hint(sid)
			var txt := "%s ×%d — 현재가 %d냥" % [DataDB.display_name(sid), gs.count(sid), TradeSystem.sell_price(sid)]
			if not h.is_empty():
				var tag := "팔도 통문" if bool(h.get("nationwide", false)) else "%d일차 기록" % int(h["day"])
				txt += "  │  최고가: %s (%d냥, %s)" % [DataDB.display_name(String(h["region"])), int(h["price"]), tag]
			_add_row(txt, Assets.any_icon(sid))
	if gs.has_life_passive("pas_sang"):
		_add_head("【보부상 통문】 팔도 17권역 실시간 특산물 시세")
		for rrow in DataDB.regions():
			var rkey := String(rrow["id"])
			var summary := []
			for sp in DataDB.table("03_specialties.json", "specialties"):
				if String(sp.get("region", "")) == rkey:
					var spid := String(sp["id"])
					var best_h := MarketEventSystem.best_sell_hint(spid)
					var dest := DataDB.display_name(String(best_h.get("region", rkey)))
					summary.append("%s(원산 %d → %s %d)" % [DataDB.display_name(spid), TradeSystem.sell_price_at(spid, rkey), dest, int(best_h.get("price", 0))])
			if not summary.is_empty():
				_add_row("【%s】 %s" % [DataDB.display_name(rkey), ", ".join(PackedStringArray(summary.slice(0, 4)))])
	_add_head("방문 장터 기록 (%d / 17 권역)" % gs.price_ledger.size())
	if gs.price_ledger.is_empty():
		_add_row("아직 장터 시세 기록이 없습니다. 상설시장·5일장이 있는 거점에 들르면 자동 기록됩니다.")
		return
	for reg in gs.price_ledger.keys():
		var rec: Dictionary = gs.price_ledger[reg]
		var items: Dictionary = rec.get("items", {})
		var summary := []
		for iid in items.keys():
			var it: Dictionary = items[iid]
			summary.append("%s(매입 %d/매도 %d)" % [DataDB.display_name(String(iid)), int(it.get("buy", 0)), int(it.get("sell", 0))])
		_add_row("【%s · %s】 (%d일차)\n%s" % [DataDB.display_name(String(reg)), DataDB.display_name(String(rec.get("node", ""))), int(rec.get("day", 1)), ", ".join(PackedStringArray(summary.slice(0, 6)))])


func _build_booms() -> void:
	_add_head("이번 5일장 시세 변동 (%d건)" % GameState.market_booms.size())
	for b in GameState.market_booms:
		var reg := DataDB.display_name(String(b.get("region", "*"))) if String(b.get("region", "*")) != "*" else "팔도 전역"
		_add_row("【%s】 %s — 매도 ×%.2f · 매입 ×%.2f\n%s" % [reg, b.get("name", ""), float(b.get("sell_mult", 1.0)), float(b.get("buy_mult", 1.0)), b.get("desc", "")])


func _build_fairs() -> void:
	var term := GameState.solar_term()
	_add_head("조선 팔도 24절기 대형 장시 (현재 절기: %s)" % term)
	for f in MarketEventSystem.doc().get("seasonal_fairs", []):
		var open_now: bool = term in f.get("solar_terms", [])
		var badge := "★ 개장 중! " if open_now else ""
		_add_row("%s【%s】 %s (%s)\n절기: %s · 매입 −%d%% · 매도 +%d%%\n%s" % [
			badge, f.get("name", ""), DataDB.display_name(String(f.get("node", ""))), DataDB.display_name(String(f.get("region", ""))),
			"·".join(PackedStringArray(f.get("solar_terms", []))), int(round(float(f.get("buy_discount", 0)) * 100)), int(round(float(f.get("sell_bonus", 0)) * 100)), f.get("desc", "")
		], null, Color(0.85, 0.58, 0.12) if open_now else Color(0.55, 0.4, 0.22))


func _build_rivals() -> void:
	_add_head("3대 라이벌 상단 주기별 납품 계약")
	var contracts: Dictionary = GameState.rival_state.get("contracts", {})
	for rid in contracts.keys():
		var c: Dictionary = contracts[rid]
		var iid := String(c.get("item_id", ""))
		var qty := int(c.get("qty", 1))
		var nd := String(c.get("node", ""))
		var here := GameState.current_node == nd
		var done := bool(c.get("done", false))
		var base := float(DataDB.get_row(iid).get("base_price", 20))
		var pay := maxi(20, int(round(base * qty * float(c.get("reward_mult", 1.6)))))
		var txt := "%s — 요청: %s ×%d → 납품처 %s (%s)\n보상: %d냥 · 명성 +%d · 상태: %s" % [
			c.get("name", rid), DataDB.display_name(iid), qty, DataDB.display_name(nd), DataDB.display_name(String(c.get("region", ""))),
			pay, int(c.get("rep_bonus", 120)), "완료" if done else ("보유 %d/%d" % [GameState.count(iid), qty])
		]
		if not done and here and GameState.has_item(iid, qty):
			var btn := Button.new()
			btn.text = txt + "\n▶ 지금 납품하기"
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(1260, 74)
			btn.pressed.connect(func():
				var err := MarketEventSystem.fulfill_rival(String(rid))
				if err != "":
					GameState.note(err)
				refresh())
			list_box.add_child(btn)
		else:
			_add_row(txt, Assets.any_icon(iid))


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
