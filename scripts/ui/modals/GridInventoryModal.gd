class_name GridInventoryModal
extends Control
## 상점 · 매각 · 배낭 · 장착 공용 모달. 왼쪽은 작은 아이콘 칸, 오른쪽은 고른 물건 설명과 결정 버튼.
## 칸 아래에 물건 이름을 작게 남긴다(찾기·자동 테스트용).

const TIER_COLORS := {
	1: Color(0.62, 0.52, 0.36),
	2: Color(0.25, 0.6, 0.35),
	3: Color(0.22, 0.48, 0.78),
	4: Color(0.58, 0.3, 0.74),
	5: Color(0.88, 0.64, 0.15),
}
const USABLE_GREEN := Color(0.1, 0.65, 0.25)
const CELL := Vector2(104, 108)
const CATS := [["specialty", "특산"], ["food", "식량"], ["equip", "장비·도구"], ["book", "책"], ["mat", "재료·약초"], ["misc", "선물·잡화"]]
const SLOT_KO := {"weapon": "무기", "armor": "갑주", "shoes": "신발", "mount": "탈것", "acc1": "장신구1", "acc2": "장신구2",
	"acc3": "장신구3", "nav": "지남", "carry": "운반", "camp": "야영", "record": "답사록"}
## 장착 화면에서 칸이 놓이는 자리(인물 양옆과 아래)와 묶음 제목
const SLOT_POS := {"weapon": Vector2(0, 24), "armor": Vector2(0, 122), "shoes": Vector2(0, 220), "mount": Vector2(0, 340),
	"acc1": Vector2(436, 24), "acc2": Vector2(436, 122), "acc3": Vector2(436, 220),
	"nav": Vector2(112, 448), "carry": Vector2(220, 448), "camp": Vector2(328, 448), "record": Vector2(436, 448)}
const SLOT_HEADS := [["장비", Vector2(0, 0)], ["장신구 3칸", Vector2(436, 0)], ["탈것", Vector2(0, 318)], ["행장 4칸 (여행 도구)", Vector2(112, 424)]]
const STAT_KO := {"atk": "공격", "def": "방어", "hp": "체력", "spd": "빠르기", "crit": "급소", "res": "저항",
	"flat_red": "피해 감소", "def_ignore": "방어 무시", "reputation_gain": "명성", "fatigue_gain": "피로", "res_all": "모든 저항",
	"trade_price": "장사 이문", "def_pct": "방어", "travel_cost": "여행 비용", "carry_capacity": "짐 한도", "food_decay": "음식 상함",
	"spd_bonus": "이동 속도", "money_gain": "돈벌이", "atk_pct": "공격", "capture_rate": "포획", "speed_mult": "속도",
	"heal_bonus": "치유", "hp_pct": "체력", "exp_gain": "수련", "gwana_rep_mult": "관아 명성"}
const ELEMENT_KO := {"fire": "불", "water": "물", "wood": "나무", "metal": "쇠", "earth": "흙", "thunder": "번개", "holy": "신성", "yin": "음", "wind": "바람"}
const AFF_KO := {"yu": "유", "bul": "불", "seon": "선"}

var mode: String = "shop"   ## shop | sell | bag | equip | relic | craft
var shop_fac: String = ""   ## 연 가게. 비면 거점 전체
var qty: int = 1
var cat_filter: String = "all"
var sel: String = ""        ## 고른 물건 id
var sel_slot: String = "weapon"
var sel_comp: String = ""    ## 장착 화면에서 고른 동료
var comp_box: VBoxContainer  ## 동료 전용 유물
var title_lbl: Label
var info_lbl: Label
var weight_bar: ProgressBar
var tab_row: HBoxContainer
var buy_tab: Button
var sell_tab: Button
var auto_btn: Button
var filter_row: HBoxContainer
var sort_row: HBoxContainer  ## 배낭: 정렬·등급·쓸 수 있는 것 거르기
## 배낭 정렬 기준(창을 닫았다 열어도 유지)
const SORTS := [["tier", "등급"], ["cat", "종류"], ["weight", "무게"], ["name", "이름"], ["count", "수량"], ["price", "값어치"], ["total_w", "무게 합계"]]
var bag_sort := "tier"
var bag_desc := true
var bag_tier := 0          ## 0 = 모든 등급, 1~5 = 그 등급만
var bag_usable_only := false
var scroll: ScrollContainer
var grid: GridContainer
var empty_lbl: Label
var doll: Control           ## 장착 화면의 인물+칸
var detail: VBoxContainer
var keeper: Control         ## 상점 주인과 대사
var keeper_line: int = 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.position = Vector2(424, 20)
	panel.size = Vector2(1476, 684)
	panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	title_lbl = Label.new()
	Assets.title(title_lbl, 30)
	title_lbl.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	head.add_child(title_lbl)
	tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	head.add_child(tab_row)
	buy_tab = _btn("사기", 120, _switch.bind("shop"))
	tab_row.add_child(buy_tab)
	sell_tab = _btn("팔기", 120, _switch.bind("sell"))
	tab_row.add_child(sell_tab)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	auto_btn = _btn("", 200, _on_extra_action)
	head.add_child(auto_btn)
	head.add_child(_btn("닫기 ✕", 120, close))

	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 16)
	v.add_child(sub)
	info_lbl = Label.new()
	info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_lbl.add_theme_font_size_override("font_size", 21)
	sub.add_child(info_lbl)
	weight_bar = ProgressBar.new()
	weight_bar.custom_minimum_size = Vector2(280, 22)
	weight_bar.show_percentage = true
	sub.add_child(weight_bar)

	filter_row = HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	v.add_child(filter_row)
	sort_row = HBoxContainer.new()
	sort_row.add_theme_constant_override("separation", 8)
	v.add_child(sort_row)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	doll = Control.new()
	doll.custom_minimum_size = Vector2(540, 530)
	body.add_child(doll)
	keeper = Control.new()
	keeper.custom_minimum_size = Vector2(300, 500)
	keeper.clip_contents = true
	body.add_child(keeper)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	empty_lbl = Label.new()
	empty_lbl.add_theme_font_size_override("font_size", 22)
	left.add_child(empty_lbl)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	comp_box = VBoxContainer.new()
	left.add_child(comp_box)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(380, 0)
	var sb := _flat(Color(1.0, 0.96, 0.86), Color(0.72, 0.55, 0.3), 2)
	sb.set_content_margin_all(14)
	box.add_theme_stylebox_override("panel", sb)
	body.add_child(box)
	detail = VBoxContainer.new()
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	detail.add_theme_constant_override("separation", 5)
	box.add_child(detail)
	hide()


func open_shop(fac: String = "") -> void:
	shop_fac = fac
	_open("shop")


func open_sell(fac: String = "") -> void:
	shop_fac = fac
	_open("sell")


func open_bag() -> void:
	shop_fac = ""
	_open("bag")


## 유물 봉납·매각. fac: gwana | hyanggyo | antique | black_market
func open_relic(fac: String) -> void:
	shop_fac = fac
	_open("relic")


var craft_cb: Callable        ## 제작 단추가 눌리면 부른다(card)
var craft_sel: String = ""     ## 다시 열 때 같은 것을 고른 채로
var extra_sel: String = ""     ## 더 넣을 재료


func open_craft(cb: Callable) -> void:
	shop_fac = ""
	craft_cb = cb
	extra_sel = ""
	_open("craft")


func open_equip() -> void:
	shop_fac = ""
	sel_slot = "weapon"
	_open("equip")


func close() -> void:
	hide()


func _open(m: String) -> void:
	mode = m
	cat_filter = ""  # 처음 열 때: 물건이 많으면 첫 종류, 적으면 전체
	sel = ""
	sel_comp = ""
	qty = 1
	if m == "shop" or (m == "sell" and not visible):
		keeper_line = randi()
	scroll.scroll_vertical = 0
	refresh()
	show()
	move_to_front()


func _switch(m: String) -> void:
	_open(m)


func _set_filter(f: String) -> void:
	cat_filter = f
	sel = ""
	scroll.scroll_vertical = 0
	refresh()


func _select(id: String) -> void:
	sel = id
	sel_comp = ""
	qty = 1
	refresh()


func _select_slot(slot: String) -> void:
	sel_slot = slot
	sel_comp = ""
	sel = ""
	refresh()


func _step_qty(d: int, mx: int) -> void:
	qty = clampi(qty + d, 1, maxi(1, mx))
	refresh()


func _on_extra_action() -> void:
	if mode == "bag":
		GameState.auto_eat = not GameState.auto_eat
		refresh()
	elif mode == "sell":
		var worn := GameState.equipped.values() + GameState.life_gear.values()
		for id in GameState.inventory.keys():
			var sid := String(id)
			if sid in worn or sid in _relic_items():
				continue
			if DataDB.sheet_of(sid) == "03_specialties.json:specialties":
				continue
			var r := DataDB.get_row(sid)
			if r.has("effect") or r.has("satiety"):
				continue
			TradeSystem.sell(sid, GameState.count(sid))
		refresh()


func _category(id: String) -> String:
	if id.begins_with("gift_") or id.begins_with("gth_") or id.begins_with("flv_"):
		return "misc"
	match DataDB.sheet_of(id):
		"03_specialties.json:specialties": return "specialty"
		"04_food_staples.json:foods", "11_food_recipes.json:recipes", "09_herbal_recipes.json:recipes": return "food"
		"15_recipe_books.json:books": return "book"
		"05_materials.json:materials", "10_herbs.json:herbs":
			return "equip" if id.begins_with("item_") else "mat"
		"02_equipment.json:items", "06_life_gear.json:life_gear", "07_mounts.json:mounts", "08_capture_tools.json:tools", "16_mojak_gear.json:mojak": return "equip"
	return "misc"


## 들어 있는 종류의 단추만 만든다(두 종류 이상일 때)
func _build_filters(ids: Array) -> void:
	_clear(filter_row)
	var count := {}
	for id in ids:
		var c := _category(String(id))
		count[c] = int(count.get(c, 0)) + 1
	if cat_filter == "":
		cat_filter = "all"
		if mode == "shop" and ids.size() > 40:  # 가장 자주 사는 식량부터
			for c in ["food", "specialty", "equip", "mat"]:
				if count.has(c):
					cat_filter = c
					break
	if cat_filter != "all" and not count.has(cat_filter):
		cat_filter = "all"
	filter_row.visible = count.size() > 1 or mode == "bag"
	var tabs := [["all", "전체", ids.size()]]
	for c in CATS:
		if count.has(c[0]):
			tabs.append([c[0], c[1], count[c[0]]])
	for t in tabs:
		var b := _btn("%s %d" % [t[1], t[2]], 120, _set_filter.bind(t[0]))
		_mark(b, t[0] == cat_filter)
		filter_row.add_child(b)


func refresh() -> void:
	var gs := GameState
	_clear(grid)
	_clear(detail)
	_clear(doll)
	_clear(comp_box)
	comp_box.visible = mode == "equip"
	sort_row.visible = false  # 배낭에서만 _build_sort_row 가 켠다
	var cw := gs.carry_weight()
	var cap := maxf(1.0, gs.carry_capacity())
	weight_bar.max_value = cap
	weight_bar.value = minf(cw, cap)
	var trading := mode in ["shop", "sell"]
	tab_row.visible = trading
	buy_tab.visible = shop_fac == "" or shop_fac in ShopShelf.SELLERS
	sell_tab.visible = TradeSystem.can_sell_here()
	_mark(buy_tab, mode == "shop")
	_mark(sell_tab, mode == "sell")
	auto_btn.visible = mode in ["sell", "bag"]
	doll.visible = mode == "equip"
	var theme_d: Dictionary = ShopShelf.theme_of(shop_fac) if trading else {}
	keeper.visible = not theme_d.is_empty()
	grid.columns = 4 if mode == "equip" else (5 if keeper.visible else 8)
	title_lbl.add_theme_color_override("font_color", theme_d["color"].darkened(0.15) if keeper.visible else Color(0.45, 0.2, 0.04))
	_clear(keeper)
	if keeper.visible:
		_fill_keeper(theme_d)
	var place := "%s %s" % [DataDB.display_name(gs.current_node), FacilitySystem.name_of(shop_fac) if shop_fac != "" else "상점"]
	if shop_fac == "luxury":
		place = FacilitySystem.name_of(shop_fac)
	match mode:
		"shop":
			title_lbl.text = place
			var fairs := MarketEventSystem.active_fairs(gs.current_node)
			var fair_txt := " · 【%s】" % String(fairs[0]["name"]) if not fairs.is_empty() else ""
			info_lbl.text = "엽전 %d냥 · 짐 %.1f / %.0f%s" % [gs.money, cw, cap, fair_txt]
			_fill_shop()
		"sell":
			title_lbl.text = place if shop_fac != "" else "%s 매각" % DataDB.display_name(gs.current_node)
			info_lbl.text = "엽전 %d냥 · 원산지에서 멀수록 비싸게 팔립니다" % gs.money
			auto_btn.text = "한꺼번에 팔기"
			auto_btn.tooltip_text = "특산물·먹을 것·착용 중인 것은 남기고 모두 팝니다"
			_fill_sell()
		"bag":
			title_lbl.text = "배낭"
			info_lbl.text = "엽전 %d냥 · 포만 %d · 짐 %.1f / %.0f · 초록 테두리는 바로 쓸 수 있는 것" % [gs.money, int(gs.satiety), cw, cap]
			auto_btn.text = "자동 섭취: " + ("켜짐" if gs.auto_eat else "꺼짐")
			auto_btn.tooltip_text = ""
			_fill_bag()
		"relic":
			var donate := shop_fac in HeritageSystem.DONATE_VENUES
			title_lbl.text = "%s %s — 유물 %s" % [DataDB.display_name(gs.current_node), FacilitySystem.NAMES.get(shop_fac, shop_fac), "봉납" if donate else "매각"]
			info_lbl.text = "바치면 명성을 얻어 신분 승급에 도움이 됩니다" if donate else "팔면 바로 엽전이 됩니다"
			filter_row.hide()
			sort_row.hide()
			_fill_relic()
		"craft":
			title_lbl.text = "제작"
			info_lbl.text = "초록 = 지금 만들 수 있는 것 · ? = 비전서 없이 시도 (비전서 %d권)" % gs.owned_books().size()
			_fill_craft()
		"equip":
			title_lbl.text = "장착"
			info_lbl.text = "왼쪽 칸을 누르면 그 자리에 쓸 수 있는 장비가 나옵니다"
			filter_row.hide()
			sort_row.hide()
			_fill_equip()


# ---------------------------------------------------------------- 상점
func _fill_keeper(t: Dictionary) -> void:
	var color: Color = t["color"]
	var size_ := Vector2(300, 500)
	var back := TextureRect.new()
	back.texture = Assets.tex("res://assets/scenes/facility/%s.png" % t["bg"])
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.size = size_
	back.modulate = Color(0.82, 0.82, 0.82)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keeper.add_child(back)
	var wash := ColorRect.new()
	wash.color = Color(color, 0.28)
	wash.size = size_
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keeper.add_child(wash)
	var who := TextureRect.new()
	who.texture = Assets.portrait(String(t["npc"]))
	who.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	who.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	who.position = Vector2(10, 108)
	who.size = Vector2(280, 350)
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keeper.add_child(who)
	var lines: Array = t["lines"]
	var bubble := Button.new()
	bubble.text = String(lines[keeper_line % lines.size()])
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.tooltip_text = "누르면 다른 말을 합니다"
	bubble.position = Vector2(10, 10)
	bubble.size = Vector2(280, 96)
	bubble.add_theme_font_size_override("font_size", 20)
	var bsb := _flat(Color(1.0, 0.98, 0.92, 0.96), color, 3)
	bsb.set_content_margin_all(10)
	for k in ["normal", "hover", "pressed"]:
		bubble.add_theme_stylebox_override(k, bsb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		bubble.add_theme_color_override(k, Color(0.22, 0.12, 0.03))
	bubble.pressed.connect(func():
		keeper_line += 1
		refresh())
	keeper.add_child(bubble)
	var plate := Label.new()
	plate.text = String(t["keeper"])
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Assets.title(plate, 24)
	plate.add_theme_color_override("font_color", Color(1, 0.94, 0.78))
	plate.add_theme_stylebox_override("normal", _flat(color.darkened(0.2), Color(1.0, 0.86, 0.5), 3))
	plate.position = Vector2(60, 452)
	plate.size = Vector2(180, 42)
	keeper.add_child(plate)
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", _flat(Color(0, 0, 0, 0), color, 6))
	frame.size = size_
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keeper.add_child(frame)


func _fill_shop() -> void:
	var list := ShopShelf.list_at(shop_fac)
	_build_filters(list.map(func(e): return String(e["id"])))
	var shown := list.filter(func(e): return cat_filter == "all" or _category(String(e["id"])) == cat_filter)
	empty_lbl.visible = shown.is_empty()
	empty_lbl.text = "지금 이 가게에는 팔 물건이 없습니다."
	var cur := {}
	for e in shown:
		if String(e["id"]) == sel:
			cur = e
	if cur.is_empty() and not shown.is_empty():
		cur = shown[0]
		sel = String(cur["id"])
	for e in shown:
		var sid := String(e["id"])
		var locked := String(e["lock"]) != ""
		var tip := "%s\n%d냥 · 재고 %d" % [e["name"], int(e["price"]), int(e["stock"])]
		if locked:
			tip += "\n✕ " + String(e["lock"])
		_add_cell(sid, String(e["name"]), "%d냥" % int(e["price"]), tip, _select.bind(sid), sid == sel, false, locked)
	if cur.is_empty():
		return
	var pr := int(cur["price"])
	var lock := String(cur["lock"])
	var mx := maxi(1, mini(int(cur["stock"]), floori(float(GameState.money) / maxi(1, pr))))
	qty = clampi(qty, 1, mx)
	_detail_head(String(cur["id"]), String(cur["name"]), "재고 %d · 가진 것 %d" % [int(cur["stock"]), GameState.count(String(cur["id"]))])
	if lock != "":
		_detail_text("✕ " + lock, Color(0.65, 0.15, 0.05))
		return
	_qty_row(mx)
	_detail_text("%d냥" % (pr * qty), Color(0.2, 0.1, 0.02), 28)
	_action("사기" if GameState.money >= pr else "엽전이 모자랍니다", GameState.money < pr, func():
		TradeSystem.buy(cur, qty)
		refresh())


# ---------------------------------------------------------------- 팔기
func _fill_sell() -> void:
	var gs := GameState
	var worn := gs.equipped.values() + gs.life_gear.values()
	var relics := _relic_items()  # 유물은 골동상의 [유물 매각]으로만
	var ids := gs.inventory.keys().filter(func(i): return not (i in worn) and not (i in relics))
	_build_filters(ids)
	var shown := ids.filter(func(i): return cat_filter == "all" or _category(String(i)) == cat_filter)
	empty_lbl.visible = shown.is_empty()
	empty_lbl.text = "팔 물건이 없습니다."
	if not (sel in shown):
		sel = String(shown[0]) if not shown.is_empty() else ""
	for id in shown:
		var sid := String(id)
		var sp := TradeSystem.sell_price(sid)
		_add_cell(sid, gs.item_display_name(sid), "×%d" % gs.count(sid), "%s ×%d\n개당 %d냥" % [gs.item_display_name(sid), gs.count(sid), sp], _select.bind(sid), sid == sel)
	if sel == "":
		return
	var have := gs.count(sel)
	qty = clampi(qty, 1, maxi(1, have))
	var note := "개당 %d냥" % TradeSystem.sell_price(sel)
	if gs.freshness.has(sel):
		note += " · 신선 %d%%" % int(gs.freshness[sel])
	var sm := TradeSystem.saturation_mult(sel)
	if sm < 0.999:
		note += " · 많이 팔아 −%d%%" % int(round((1.0 - sm) * 100))
	_detail_head(sel, gs.item_display_name(sel), note)
	_qty_row(have)
	_detail_text("약 %d냥" % (TradeSystem.sell_price(sel) * qty), Color(0.2, 0.1, 0.02), 28)
	var sid2 := sel
	_action("팔기", false, func():
		TradeSystem.sell(sid2, mini(qty, GameState.count(sid2)))
		refresh())


# ---------------------------------------------------------------- 배낭
## 정렬 키 값(같으면 이름순으로 안정되게)
func _sort_value(id: String) -> Variant:
	var gs := GameState
	match bag_sort:
		"cat":
			var order := ["specialty", "food", "equip", "book", "mat", "misc"]
			return order.find(_category(id))
		"weight": return gs.item_weight(id)
		"total_w": return gs.item_weight(id) * gs.count(id)
		"name": return gs.item_display_name(id)
		"count": return gs.count(id)
		"price": return int(DataDB.get_row(id).get("price", 0))
	return _tier(id)


func _build_sort_row() -> void:
	_clear(sort_row)
	sort_row.visible = mode == "bag"
	if mode != "bag":
		return
	var lbl := Label.new()
	lbl.text = "정렬"
	sort_row.add_child(lbl)
	for s in SORTS:
		var b := _btn(String(s[1]), 84, func():
			if bag_sort == String(s[0]):
				bag_desc = not bag_desc  # 같은 기준을 다시 누르면 방향 뒤집기
			else:
				bag_sort = String(s[0])
				bag_desc = String(s[0]) != "name" and String(s[0]) != "cat"
			refresh())
		b.custom_minimum_size = Vector2(84, 36)
		_mark(b, bag_sort == String(s[0]))
		sort_row.add_child(b)
	var dir := _btn("▼ 큰 것부터" if bag_desc else "▲ 작은 것부터", 130, func():
		bag_desc = not bag_desc
		refresh())
	dir.custom_minimum_size = Vector2(130, 36)
	sort_row.add_child(dir)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(18, 1)
	sort_row.add_child(sp)
	var tb := _btn("등급 전체" if bag_tier == 0 else "%d등급만" % bag_tier, 100, func():
		bag_tier = (bag_tier + 1) % 6
		sel = ""
		refresh())
	tb.custom_minimum_size = Vector2(100, 36)
	tb.tooltip_text = "누를 때마다 전체 → 1등급 → … → 5등급"
	_mark(tb, bag_tier != 0)
	sort_row.add_child(tb)
	var ub := _btn("쓸 수 있는 것만" if bag_usable_only else "쓸 수 있는 것: 모두", 150, func():
		bag_usable_only = not bag_usable_only
		sel = ""
		refresh())
	ub.custom_minimum_size = Vector2(150, 36)
	_mark(ub, bag_usable_only)
	sort_row.add_child(ub)


func _fill_bag() -> void:
	var gs := GameState
	var ids := gs.inventory.keys()
	ids.sort_custom(func(a, b):
		var va = _sort_value(String(a))
		var vb = _sort_value(String(b))
		if va == vb:
			return gs.item_display_name(String(a)) < gs.item_display_name(String(b))
		return (va > vb) if bag_desc else (va < vb))
	_build_filters(ids)
	_build_sort_row()
	var shown := ids.filter(func(i): return (cat_filter == "all" or _category(String(i)) == cat_filter) and (bag_tier == 0 or _tier(String(i)) == bag_tier) and (not bag_usable_only or _usable(String(i))))
	empty_lbl.visible = shown.is_empty()
	empty_lbl.text = "배낭이 비었습니다."
	if not (sel in shown):
		sel = String(shown[0]) if not shown.is_empty() else ""
	for id in shown:
		var sid := String(id)
		var usable := _usable(sid)
		var tip := "%s ×%d\n%d등급 · 무게 %.1f" % [gs.item_display_name(sid), gs.count(sid), _tier(sid), gs.item_weight(sid)]
		if usable:
			tip += "\n바로 쓸 수 있습니다"
		_add_cell(sid, gs.item_display_name(sid), "×%d" % gs.count(sid), tip, _select.bind(sid), sid == sel, usable)
	if sel == "":
		return
	var note := "%d개 가짐" % gs.count(sel)
	if gs.freshness.has(sel):
		note += " · 신선 %d%%" % int(gs.freshness[sel])
	_detail_head(sel, gs.item_display_name(sel), note)
	if _usable(sel):
		var sid2 := sel
		_action("사용", false, func():
			CraftingSystem.use_consumable(sid2)
			refresh())


# ---------------------------------------------------------------- 제작
func _craft_icon_id(c: Dictionary) -> String:
	var out := String(c.get("output", ""))
	if out != "":
		return out
	var mats: Array = c.get("materials", [])
	return _mat_icon_id(mats[0]) if not mats.is_empty() else ""


func _mat_icon_id(m: Dictionary) -> String:
	if m.has("id"):
		return String(m["id"])
	var items: Array = GameState.material_candidates(m)["items"]
	for x in items:
		if GameState.count(String(x)) > 0:
			return String(x)
	return String(items[0]) if not items.is_empty() else ""


func _fill_craft() -> void:
	var gs := GameState
	_clear(filter_row)
	filter_row.show()
	var sub := _btn("상위 재료 대체: %s" % {"off": "안 씀", "confirm": "물어보기", "auto": "자동"}.get(gs.substitute_mode, ""), 260, func():
		var order := ["confirm", "auto", "off"]
		GameState.substitute_mode = order[(order.find(GameState.substitute_mode) + 1) % order.size()]
		refresh())
	sub.tooltip_text = "재료가 모자랄 때 같은 갈래의 더 좋은 재료를 대신 쓸지"
	filter_row.add_child(sub)

	var ready := []
	var waiting := []
	for c in CraftingSystem.known_recipes() + CraftingSystem.experiment_recipes():
		(ready if CraftingSystem.check(c) == "" else waiting).append(c)
	var cards := ready + waiting
	empty_lbl.visible = cards.is_empty()
	empty_lbl.text = "만들 수 있는 것이 없습니다. 비전서를 얻거나 재료를 모아 보세요."
	var by_id := {}
	for c in cards:
		by_id[String(c["id"])] = c
	if not by_id.has(craft_sel):
		craft_sel = String(cards[0]["id"]) if not cards.is_empty() else ""
		extra_sel = ""
	for c in cards:
		var cid := String(c["id"])
		var ok := CraftingSystem.check(c) == ""
		_add_cell(_craft_icon_id(c), String(c["name"]), "?" if c.get("experiment", false) else "", String(c["name"]), func():
			craft_sel = cid
			extra_sel = ""
			refresh(), cid == craft_sel, ok, not ok)
	if craft_sel == "":
		return
	var card: Dictionary = by_id[craft_sel]
	var mats: Array = card.get("materials", [])
	var icon_id := _craft_icon_id(card)
	_detail_icon(icon_id)
	_detail_text(String(card["name"]), Color(0.45, 0.2, 0.04), 25)
	var st := _stats_text(String(card.get("output", "")))
	if st != "":
		_detail_text(st, Color(0.12, 0.35, 0.15), 18)

	_detail_text("재료 %d가지" % mats.size(), Color(0.4, 0.3, 0.15), 17)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	detail.add_child(row)
	var mult := 1.0 if card["kind"] == "unpack" else CraftingSystem.material_mult()
	for m in mats:
		var need := maxi(1, int(ceil(int(m["qty"]) * mult)))
		var owned := 0
		for x in gs.material_candidates(m)["items"]:
			owned += gs.count(String(x))
		var enough := owned >= need
		var label := gs.material_label(m)
		var b := _cell(_mat_icon_id(m), label, "%d/%d" % [owned, need], "%s\n가진 것 %d · 필요 %d" % [label, owned, need], false, enough, not enough, "")
		b.custom_minimum_size = Vector2(104, 108)
		row.add_child(b)

	if card["kind"] in ["forge", "food", "medicine"]:  # 재료 줄 끝에 추가 재료 칸
		var extras := CraftingSystem.extra_candidates(card)
		if not (extra_sel in extras):
			extra_sel = ""
		var plus := Label.new()
		plus.text = "＋"
		plus.add_theme_font_size_override("font_size", 24)
		plus.add_theme_color_override("font_color", Color(0.1, 0.25, 0.55))
		row.add_child(plus)
		var xb := _cell(extra_sel, gs.item_display_name(extra_sel) if extra_sel != "" else "", "", "눌러서 더 넣을 재료를 바꿉니다", false, extra_sel != "", false, "추가" if not extras.is_empty() else "없음")
		xb.disabled = extras.is_empty()
		xb.pressed.connect(func():
			var i := extras.find(extra_sel) + 1
			extra_sel = String(extras[i]) if i < extras.size() else ""
			refresh())
		row.add_child(xb)
		if not extras.is_empty():
			_detail_text("재료를 1개 더 넣으면 성능이 오릅니다" if extra_sel == "" else "성능이 오릅니다 (1개 더 씀)", Color(0.1, 0.25, 0.55), 16)
			for pv in CraftingSystem.extra_preview(card, extra_sel):
				_detail_text("◇ " + pv, Color(0.12, 0.35, 0.15), 16)

	var experiment: bool = card.get("experiment", false)
	if experiment:
		_detail_text("비전서가 없어 실패할 수도 있습니다.\n성공하면 제작서가 남습니다.", Color(0.6, 0.25, 0.05), 16)
	var err := CraftingSystem.check(card)
	if err != "":
		_detail_text("✕ " + ("재료가 모자랍니다" if err.begins_with("재료 부족") else err), Color(0.65, 0.15, 0.05), 17)
	_action("시도하기" if experiment else "만들기", err != "", func():
		var c := card.duplicate()
		c["extra"] = extra_sel
		craft_cb.call(c))


# ---------------------------------------------------------------- 유물
func _relic_items() -> Array:
	return HeritageSystem.pending().map(func(h): return String(DataDB.get_row(String(h)).get("reward", "")))


func _fill_relic() -> void:
	var gs := GameState
	var list := HeritageSystem.pending().filter(func(h): return gs.count(String(DataDB.get_row(String(h)).get("reward", ""))) > 0)
	empty_lbl.visible = list.is_empty()
	empty_lbl.text = "가진 유물이 없습니다. 유산을 답사하면 유물을 얻습니다."
	if not (sel in list):
		sel = String(list[0]) if not list.is_empty() else ""
	for h in list:
		var hid := String(h)
		_add_cell(hid, DataDB.display_name(hid), "", DataDB.display_name(hid), _select.bind(hid), hid == sel)
	if sel == "":
		return
	var her := DataDB.get_row(sel)
	var pv := HeritageSystem.preview(sel)
	var choice := "donate" if shop_fac in HeritageSystem.DONATE_VENUES else ("sell_black" if shop_fac == "black_market" else "sell")
	_detail_icon(sel)
	_detail_text(DataDB.display_name(sel), Color(0.45, 0.2, 0.04), 26)
	_detail_text("%s · %s" % ["★".repeat(_tier(sel)), DataDB.display_name(String(her.get("reward", "")))], Color(0.4, 0.3, 0.15), 18)
	var desc := String(her.get("desc", ""))
	_detail_text(desc.left(70) + ("…" if desc.length() > 70 else ""), Color(0.3, 0.2, 0.1), 17)
	var err := ""
	if choice == "donate":
		err = String(pv["donate"])
		_detail_text("명성 약 +%d" % int(pv["reputation"]), Color(0.12, 0.35, 0.15), 26)
	else:
		var money := int(pv["money"] * (1.25 if choice == "sell_black" else 1.0))
		_detail_text("약 %d냥" % money, Color(0.2, 0.1, 0.02), 26)
		if choice == "sell_black":
			_detail_text("값을 더 주지만 적발될 수 있습니다", Color(0.65, 0.15, 0.05), 17)
	if err != "":
		_detail_text("✕ " + err, Color(0.65, 0.15, 0.05), 17)
	var hid2 := sel
	_action("봉납하기" if choice == "donate" else "매각하기", err != "", func():
		var e := HeritageSystem.resolve(hid2, choice)
		if e != "":
			GameState.note(e)
		refresh())


# ---------------------------------------------------------------- 장착
func _worn(slot: String) -> String:
	return String(GameState.equipped.get(slot, GameState.life_gear.get(slot, "")))


func _fits(id: String, slot: String) -> bool:
	if slot in GameState.ACC_SLOTS:
		return String(DataDB.get_row(id).get("slot", "")) in ["accessory", "book"]
	return GameState.slot_for(id) == slot


func _doll_label(text: String, pos: Vector2, size_: Vector2, fs: int, color: Color, center := false) -> void:
	var l := _small(text, fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_color_override("font_color", color)
	l.position = pos
	l.size = size_
	doll.add_child(l)


func _fill_equip() -> void:
	var gs := GameState
	var sc: Dictionary = DataDB.class_row(gs.class_id)
	var art := TextureRect.new()
	art.texture = Assets.tex(String(sc.get("portrait", "res://assets/portraits/hero_%s.png" % gs.class_id)))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = Vector2(112, 0)
	art.size = Vector2(312, 330)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doll.add_child(art)
	var hs := gs.hero_combat_stats()
	_doll_label("체력 %d · 공격 %d · 방어 %d\n이동 %d · 짐 %.0f" % [int(hs["hp"]), int(hs["atk"]), int(hs["def"]), int(SurvivalSystem.speed_now("road")), gs.carry_capacity()],
		Vector2(112, 340), Vector2(312, 60), 19, Color(0.12, 0.3, 0.12), true)
	for h in SLOT_HEADS:
		_doll_label(String(h[0]), h[1], Vector2(220, 22), 17, Color(0.45, 0.2, 0.04))
	for slot in GameState.EQUIP_SLOTS + GameState.LIFE_SLOTS:
		var cur := _worn(slot)
		var kind := String(SLOT_KO.get(slot, slot))
		var tip := "%s (비어 있음)" % kind
		if cur != "":
			tip = "%s\n%s\n%s" % [kind, gs.item_display_name(cur), _stats_text(cur)]
		var b := _cell(cur, gs.item_display_name(cur) if cur != "" else "", "", tip, slot == sel_slot and sel_comp == "", false, false, kind)
		b.custom_minimum_size = Vector2(104, 92)
		b.position = SLOT_POS.get(slot, Vector2.ZERO)
		b.size = Vector2(104, 92)
		if cur != "":  # 낀 칸에도 무슨 자리인지 남긴다
			var tag := _small(kind, 13)
			tag.add_theme_color_override("font_color", Color(0.45, 0.3, 0.12))
			tag.position = Vector2(5, 1)
			b.add_child(tag)
			for ch in b.get_children():
				if ch is TextureRect:
					ch.position = Vector2(24, 12)
					ch.size = Vector2(56, 52)
				elif ch is Label and ch != tag:
					ch.position.y = 66
		b.pressed.connect(_select_slot.bind(slot))
		doll.add_child(b)

	var worn_here := _worn(sel_slot)
	var ids := gs.inventory.keys().filter(func(i): return _fits(String(i), sel_slot))
	if worn_here != "" and not (worn_here in ids):
		ids.push_front(worn_here)
	empty_lbl.visible = true
	empty_lbl.text = "%s에 쓸 수 있는 것" % SLOT_KO.get(sel_slot, sel_slot) if not ids.is_empty() else "%s에 쓸 장비가 배낭에 없습니다." % SLOT_KO.get(sel_slot, sel_slot)
	if not (sel in ids):
		sel = worn_here if worn_here != "" else (String(ids[0]) if not ids.is_empty() else "")
	for id in ids:
		var sid := String(id)
		var err := "" if sid == worn_here else gs.can_equip(sid, sel_slot)
		var tip2 := gs.item_display_name(sid) + "\n" + _stats_text(sid)
		if err != "":
			tip2 += "\n✕ " + err
		_add_cell(sid, gs.item_display_name(sid), "착용" if sid == worn_here else "", tip2, _select.bind(sid), sid == sel and sel_comp == "", sid == worn_here, err != "")
	_fill_companions()
	if sel_comp != "":
		_companion_detail(sel_comp)
		return
	if sel == "":
		_detail_text("장비는 상점이나 제작으로 얻습니다.", Color(0.4, 0.3, 0.15), 18)
		return
	_detail_head(sel, gs.item_display_name(sel), _traits_text(sel))
	for ln in _gear_effect_lines(sel):
		_detail_text(ln, Color(0.12, 0.35, 0.15), 18)
	if sel != worn_here and worn_here != "":
		var cmp := _compare_text(sel, worn_here)
		if cmp != "":
			_detail_text("지금 것과 비교: " + cmp, Color(0.1, 0.25, 0.55), 18)
	if sel_slot == "mount" and sel == worn_here:
		_detail_text("기력 %d" % int(gs.mount_stamina), Color(0.2, 0.1, 0.02))
	var sid2 := sel
	if sid2 == worn_here:
		_action("벗기", false, func():
			GameState.unequip(sel_slot)
			refresh())
	else:
		var err2 := gs.can_equip(sid2, sel_slot)
		if err2 != "":
			_detail_text("✕ " + err2, Color(0.65, 0.15, 0.05))
		_action("착용", err2 != "", func():
			GameState.equip(sid2, sel_slot)
			refresh())


## 동료는 장비를 갈아 끼우지 않고, 저마다 전용 유물 하나를 지닌다(인연 퀘스트로 깨어남)
func _fill_companions() -> void:
	var head := Label.new()
	head.text = "동료 전용 유물 (동료마다 1개)"
	head.add_theme_font_size_override("font_size", 18)
	head.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
	comp_box.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	comp_box.add_child(row)
	for i in 3:
		var cid := String(GameState.party[i]) if i < GameState.party.size() else ""
		var b := Button.new()
		b.custom_minimum_size = Vector2(144, 128)
		var on := cid != "" and CompanionSystem.is_awakened(cid)
		var border := USABLE_GREEN if on else Color(0.72, 0.6, 0.42)
		if cid != "" and cid == sel_comp:
			border = Color(0.9, 0.42, 0.05)
		var sb := _flat(Color(1.0, 0.97, 0.89), border, 4 if cid == sel_comp and cid != "" else 2)
		for k in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(k, sb)
		if cid == "":
			b.disabled = true
			var el := _small("동료 없음", 16)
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
			var nm := _small(DataDB.display_name(cid), 15)
			nm.position = Vector2(4, 82)
			nm.size = Vector2(136, 20)
			b.add_child(nm)
			var stt := _small("유물 깨어남" if on else "🔒 잠김", 14)
			stt.position = Vector2(4, 102)
			stt.size = Vector2(136, 20)
			b.add_child(stt)
			b.tooltip_text = String(DataDB.get_row(cid).get("signature_item", "전용 유물"))
			b.pressed.connect(func():
				sel_comp = cid
				refresh())
		row.add_child(b)


func _companion_detail(cid: String) -> void:
	var r := DataDB.get_row(cid)
	var face := TextureRect.new()
	face.texture = Assets.portrait(cid)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(150, 170)
	detail.add_child(face)
	_detail_text(DataDB.display_name(cid), Color(0.45, 0.2, 0.04), 26)
	_detail_text("전용 유물: " + String(r.get("signature_item", "없음")), Color(0.3, 0.2, 0.1), 20)
	var parts := PackedStringArray()
	var bonus: Dictionary = r.get("signature_bonus", {})
	for k in bonus.keys():
		parts.append("%s +%d%%" % [STAT_KO.get(k, k), int(round(float(bonus[k]) * 100))])
	_detail_text(" · ".join(parts), Color(0.12, 0.35, 0.15), 19)
	_detail_text("지금 효과가 적용되고 있습니다." if CompanionSystem.is_awakened(cid) else "친밀도 50에서 열리는 인연 퀘스트를 마치면 효과가 켜집니다.", Color(0.4, 0.3, 0.15), 18)


## 설명이 이름으로 시작하면 이름을 떼고 괄호 속 수치만 남긴다
static func _skill_desc(sk: Dictionary) -> String:
	var d := String(sk.get("desc", "")).trim_prefix("패시브: ")
	var nm := String(sk.get("name", ""))
	return d.trim_prefix(nm).strip_edges() if nm != "" and d.begins_with(nm) else d


## 장비가 주는 패시브·액티브(고정 + 제작으로 붙은 것)를 한 줄씩. 같은 종류는 높은 등급만 켜진다는 안내 포함.
func _gear_effect_lines(id: String) -> PackedStringArray:
	var r := DataDB.get_row(id)
	var out := PackedStringArray()
	var mods: Dictionary = GameState.item_mods.get(id, {})
	var pas: Array = []
	var act: Array = []
	if String(r.get("passive_skill", "")) != "":
		pas.append(String(r["passive_skill"]))
	var gr: Dictionary = r.get("granted_skills", {})
	if String(gr.get("passive", "")) != "":
		pas.append(String(gr["passive"]))
	if String(gr.get("active", "")) != "":
		act.append(String(gr["active"]))
	for p in mods.get("passive", []):
		pas.append(String(p))
	if String(mods.get("active", "")) != "":
		act.append(String(mods["active"]))
	for sid in pas:
		var sk := DataDB.skill(sid)
		if sk.get("gear_only", false) or String(sk.get("owner", "")) == "gear" or String(sk.get("group", "")) != "":
			out.append("◇ 패시브 「%s」 %s" % [String(sk.get("name", sid)), String(sk.get("desc", "")).trim_prefix("패시브: ")])
	for sid in act:
		var sk := DataDB.skill(sid)
		out.append("◆ 기술 「%s」 %s — 전투 편성에 자동으로 오릅니다(칸이 차면 교체)" % [String(sk.get("name", sid)), _skill_desc(sk)])
	if String(mods.get("element", "")) != "" and ELEMENT_KO.has(String(mods["element"])):
		out.append("◇ 제작 속성: %s" % ELEMENT_KO[String(mods["element"])])
	if not out.is_empty():
		out.append("같은 종류의 패시브·기술은 가장 높은 등급 하나만 켜집니다.")
	return out


func _traits_text(id: String) -> String:
	var r := DataDB.get_row(id)
	var parts := PackedStringArray()
	var el := String(r.get("element", "none"))
	if ELEMENT_KO.has(el):
		parts.append("%s 속성" % ELEMENT_KO[el])
	var af := String(r.get("affinity", "none"))
	if AFF_KO.has(af):
		parts.append("%s 계열" % AFF_KO[af])
	var cr: Array = r.get("class_restriction", [])
	if not cr.is_empty():
		parts.append("/".join(PackedStringArray(cr.map(func(c): return DataDB.display_name(String(c))))) + " 전용")
	var ps := String(r.get("passive_skill", ""))
	if ps != "":
		parts.append("특기 「%s」" % String(DataDB.skill(ps).get("name", ps)))
	return " · ".join(parts)


func _compare_text(a_id: String, b_id: String) -> String:
	var a: Dictionary = DataDB.get_row(a_id).get("stats", {})
	var b: Dictionary = DataDB.get_row(b_id).get("stats", {})
	var keys := a.keys()
	for k in b.keys():
		if not (k in keys):
			keys.append(k)
	var parts := PackedStringArray()
	for k in keys:
		var d := float(a.get(k, 0)) - float(b.get(k, 0))
		if absf(d) < 0.001:
			continue
		var pct := maxf(absf(float(a.get(k, 0))), absf(float(b.get(k, 0)))) < 1.0
		parts.append("%s %s%d%s" % [STAT_KO.get(k, k), "▲" if d > 0 else "▼", int(round(absf(d) * (100 if pct else 1))), "%" if pct else ""])
	return " · ".join(parts)


# ---------------------------------------------------------------- 공용 부품
func _usable(id: String) -> bool:
	var r := DataDB.get_row(id)
	return r.has("effect") or r.has("satiety")


func _tier(id: String) -> int:
	return clampi(int(DataDB.get_row(id).get("tier", 1)), 1, 5)


func _stats_text(id: String) -> String:
	var r := DataDB.get_row(id)
	var parts := PackedStringArray()
	for key in ["stats", "buffs"]:
		var d = r.get(key, {})
		if d is Dictionary:
			for k in d.keys():
				var val = d[k]
				if not (val is float or val is int):
					continue
				var pct: bool = absf(float(val)) < 1.0
				parts.append("%s %s%s" % [STAT_KO.get(k, k), "+" if float(val) > 0 else "", ("%d%%" % int(round(float(val) * 100))) if pct else str(int(round(float(val))))])
	if r.has("v_mount"):
		parts.append("탈것 속도 %d" % int(r["v_mount"]))
	if float(r.get("satiety", 0)) > 0:
		parts.append("포만 +%d" % int(r["satiety"]))
	return " · ".join(parts)


func _add_cell(id: String, label: String, badge: String, tip: String, cb: Callable, selected: bool, green := false, locked := false) -> void:
	var b := _cell(id, label, badge, tip, selected, green, locked, "")
	b.pressed.connect(cb)
	grid.add_child(b)


## 아이콘 칸 하나: 그림 + 작은 이름 + 오른쪽 위 숫자. id 가 비면 빈칸(ghost 글자)
func _cell(id: String, label: String, badge: String, tip: String, selected: bool, green: bool, locked: bool, ghost: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = CELL
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_ALL
	var border: Color = TIER_COLORS.get(_tier(id), TIER_COLORS[1]) if id != "" else Color(0.72, 0.6, 0.42)
	var bg := Color(1.0, 0.97, 0.89)
	var width := 2
	if mode == "bag":  # 배낭에서 초록은 '쓸 수 있음' 하나뿐. 등급은 툴팁에
		border = Color(0.72, 0.6, 0.42)
	if green:
		border = USABLE_GREEN
		bg = Color(0.91, 0.98, 0.84)
		width = 4
	if selected:
		border = Color(0.9, 0.42, 0.05)
		bg = Color(1.0, 0.86, 0.52)
		width = 5
	var sb := _flat(bg, border, width)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", _flat(Color(1.0, 0.9, 0.66), border, maxi(3, width)))
	b.add_theme_stylebox_override("pressed", sb)
	if id != "":
		var ic := TextureRect.new()
		var t := Assets.any_icon(id)
		ic.texture = t if t else Assets.act_icon("unknown")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(20, 8)
		ic.size = Vector2(64, 62)
		ic.modulate = Color(1, 1, 1, 0.4) if locked else Color(1, 1, 1)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		var nm := _small(label, 15)
		nm.clip_text = true  # 크기보다 먼저 켜야 긴 이름이 칸 밖으로 안 나간다
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.position = Vector2(5, CELL.y - 34)
		nm.size = Vector2(94, 22)
		b.add_child(nm)
	else:
		var gl := _small(ghost, 19)
		gl.add_theme_color_override("font_color", Color(0.55, 0.44, 0.28))
		gl.position = Vector2(2, 36)
		gl.size = Vector2(100, 28)
		b.add_child(gl)
	if badge != "":
		var bd := _small(badge, 15)
		bd.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bd.position = Vector2(4, 2)
		bd.size = Vector2(94, 20)
		bd.add_theme_color_override("font_outline_color", Color(1, 0.98, 0.9))
		bd.add_theme_constant_override("outline_size", 6)
		b.add_child(bd)
	return b


func _small(text: String, fs: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", Assets.UI_INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _detail_icon(id: String) -> void:
	var ic := TextureRect.new()
	var t := Assets.any_icon(id)
	ic.texture = t if t else Assets.act_icon("unknown")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(88, 88)
	detail.add_child(ic)


func _detail_head(id: String, name_text: String, note: String) -> void:
	_detail_icon(id)
	_detail_text(name_text, Color(0.45, 0.2, 0.04), 27)
	var r := DataDB.get_row(id)
	_detail_text("%d등급 · 무게 %.1f" % [_tier(id), GameState.item_weight(id)], Color(0.4, 0.3, 0.15), 19)
	var st := _stats_text(id)
	if st != "":
		_detail_text(st, Color(0.12, 0.35, 0.15), 19)
	var desc := String(r.get("desc", r.get("note", "")))
	if desc != "":
		_detail_text(desc.left(44) + ("…" if desc.length() > 44 else ""), Color(0.3, 0.2, 0.1), 17)
	if note != "":
		_detail_text(note, Color(0.4, 0.3, 0.15), 19)


func _detail_text(text: String, color: Color, fs := 20) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(350, 0)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	detail.add_child(l)


func _qty_row(mx: int) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	detail.add_child(row)
	row.add_child(_btn("−5", 60, _step_qty.bind(-5, mx)))
	row.add_child(_btn("−", 56, _step_qty.bind(-1, mx)))
	var l := Label.new()
	l.text = "%d개" % qty
	l.custom_minimum_size = Vector2(78, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 25)
	row.add_child(l)
	row.add_child(_btn("＋", 56, _step_qty.bind(1, mx)))
	row.add_child(_btn("＋5", 60, _step_qty.bind(5, mx)))


## 결정 버튼(큰 주황)
func _action(text: String, disabled: bool, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.custom_minimum_size = Vector2(280, 62)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 28)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color(1, 0.97, 0.9))
	b.add_theme_stylebox_override("normal", _flat(Color(0.75, 0.27, 0.08), Color(1.0, 0.82, 0.4), 4))
	b.add_theme_stylebox_override("hover", _flat(Color(0.86, 0.36, 0.1), Color(1.0, 0.9, 0.55), 4))
	b.add_theme_stylebox_override("pressed", _flat(Color(0.62, 0.2, 0.05), Color(1.0, 0.82, 0.4), 4))
	b.add_theme_stylebox_override("disabled", _flat(Color(0.62, 0.57, 0.5), Color(0.75, 0.7, 0.62), 4))
	b.pressed.connect(cb)
	detail.add_child(b)


func _btn(text: String, w: int, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 40)
	b.pressed.connect(cb)
	return b


func _mark(b: Button, on: bool) -> void:
	b.modulate = Color(1.2, 1.02, 0.6) if on else Color(1, 1, 1)


func _flat(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(w)
	sb.set_corner_radius_all(10)
	return sb


func _clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()
