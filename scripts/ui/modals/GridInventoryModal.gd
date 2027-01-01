class_name GridInventoryModal
extends Control
## 상점 · 매각 · 배낭 · 장착 공용 모달. 왼쪽은 작은 아이콘 칸, 오른쪽은 고른 물건 설명과 결정 버튼.
## 칸 아래에 물건 이름을 작게 남긴다(찾기·자동 테스트용).

signal close_requested  ## [닫기 ✕]: Main 이 받아 시설 선택까지 함께 푼다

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

var mode: String = "shop"   ## shop | sell | bag | equip | relic | craft | stash | showcase | depot
var panel_side: String = "left"  ## 보관함·진열실에서 고른 칸이 있는 쪽(left 배낭 | right 보관)
var shop_fac: String = ""   ## 연 가게. 비면 거점 전체
var qty: int = 1
var cat_filter: String = "all"
var sel: String = ""        ## 고른 물건 id
var sel_slot: String = "weapon"
var skill_slot: String = "a0"  ## [기술] 쪽에서 고른 자리(InventorySkill)
var stat_sel: String = ""      ## 장착 화면에서 누른 능력치(설명을 보여 준다)
var equip_tab: Button
var skill_tab: Button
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
var detail_scroll: ScrollContainer
var _detail_key := ""
var keeper: Control         ## 상점 주인과 대사
var keeper_line: int = 0
var cart_buy: Dictionary = {}   ## 거래창(사기): 물건 id -> 개수. [결제하기]를 눌러야 실제로 산다
var cart_sell: Dictionary = {}  ## 거래창(팔기)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # 창 바깥의 시설·아래 버튼은 그대로 눌린다(뒤를 어둡게 덮지 않는다)
	var panel := PanelContainer.new()
	panel.position = Vector2(424, 20)
	panel.size = Vector2(1476, 684)
	panel.add_theme_stylebox_override("panel", Assets.panel_style("window",Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	title_lbl = Label.new()
	Assets.title(title_lbl, 30)
	head.add_child(title_lbl)
	UiKit.window_head(head, title_lbl)
	tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	head.add_child(tab_row)
	buy_tab = _btn("사기", 120, _switch.bind("shop"))
	tab_row.add_child(buy_tab)
	sell_tab = _btn("팔기", 120, _switch.bind("sell"))
	tab_row.add_child(sell_tab)
	equip_tab = _btn("장비", 120, _switch.bind("equip"))
	tab_row.add_child(equip_tab)
	skill_tab = _btn("기술", 120, _switch.bind("skill"))
	skill_tab.tooltip_text = "싸움에서 쓸 기술과 몸에 익힌 솜씨를 보고 갈아 끼웁니다"
	tab_row.add_child(skill_tab)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	auto_btn = _btn("", 200, _on_extra_action)
	head.add_child(auto_btn)
	head.add_child(_btn("닫기 ✕", 120, close_requested.emit))

	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 16)
	v.add_child(sub)
	info_lbl = Label.new()
	info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lbl.custom_minimum_size = Vector2(400, 0)
	info_lbl.add_theme_font_size_override("font_size", 21)
	info_lbl.add_theme_color_override("font_color", Assets.INDIGO)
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
	empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_lbl.custom_minimum_size = Vector2(300, 0)
	left.add_child(empty_lbl)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(390, 0)
	var sb := _flat(Color("fff5da"), Color("ae8549"), 2)
	sb.set_content_margin_all(12)
	sb.border_width_top = 5
	box.add_theme_stylebox_override("panel", sb)
	body.add_child(box)
	detail_scroll = ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.follow_focus = true
	box.add_child(detail_scroll)
	detail = VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	detail.add_theme_constant_override("separation", 5)
	detail_scroll.add_child(detail)
	hide()


func open_shop(fac: String = "") -> void:
	shop_fac = fac
	cart_buy = {}
	cart_sell = {}
	_open("shop")


func open_sell(fac: String = "") -> void:
	shop_fac = fac
	cart_buy = {}
	cart_sell = {}
	_open("sell")


func open_bag() -> void:
	shop_fac = ""
	_open("bag")


## 거점 보관함·진열실·택배 창고 (아이콘 칸을 끌어다 옮긴다)
func open_stash() -> void:
	shop_fac = ""
	panel_side = "left"
	_open("stash")


func open_showcase() -> void:
	shop_fac = ""
	panel_side = "left"
	_open("showcase")


func open_depot() -> void:
	shop_fac = ""
	_open("depot")


## 유물 봉납·매각. fac: gwana | hyanggyo | antique | black_market
func open_relic(fac: String) -> void:
	shop_fac = fac
	_open("relic")


var craft_cb: Callable        ## 제작 단추가 눌리면 부른다(card)
var craft_sel: String = ""     ## 다시 열 때 같은 것을 고른 채로
var extra_sel: String = ""     ## 더 넣을 재료
var craft_place: String = ""   ## 시설 id · camp · landmark
var craft_tip: String = ""     ## 처음 한 번 보여 주는 안내
var craft_combo: bool = false  ## true 면 '새 조합' 화면(배낭에서 재료를 골라 짐작해 본다)
var combo_slots: Array = ["", "", "", "", ""]
var craft_count: int = 1       ## 소모품 한 번에 만들 개수
var combo_msg: String = ""      ## 새 조합 시도 결과 안내


func open_craft(cb: Callable) -> void:
	shop_fac = ""
	craft_cb = cb
	extra_sel = ""
	craft_count = 1
	craft_combo = false
	combo_msg = ""
	combo_slots = ["", "", "", "", ""]
	_open("craft")


func open_equip() -> void:
	shop_fac = ""
	sel_slot = "weapon"
	_open("equip")


## 기술 갈아 끼우기(인물과 장비의 [기술] 쪽)
func open_skills() -> void:
	shop_fac = ""
	skill_slot = "a0"
	_open("skill")


func close() -> void:
	cart_buy = {}
	cart_sell = {}
	hide()


func _open(m: String) -> void:
	mode = m
	_detail_key = ""
	cat_filter = ""  # 처음 열 때: 물건이 많으면 첫 종류, 적으면 전체
	sel = ""
	stat_sel = ""
	qty = 1
	if m == "shop" and DemoMode.buying():  # 체험: 급한 주문에 쓸 미역을 골라 둔 채 연다
		cat_filter = "specialty"
		sel = "sp_jeju_miyeok"
		qty = 10
	if m == "shop" or (m == "sell" and not visible):
		keeper_line = randi() % 1000 if keeper_line == 0 else keeper_line + 1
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
	stat_sel = ""
	qty = 1
	refresh()


func _select_slot(slot: String) -> void:
	sel_slot = slot
	sel = ""
	stat_sel = ""
	refresh()


func _select_skill_slot(slot: String) -> void:
	skill_slot = slot
	sel = ""
	refresh()


func _select_stat(key: String) -> void:
	stat_sel = key
	refresh()


func _step_qty(d: int, mx: int) -> void:
	qty = clampi(qty + d, 1, maxi(1, mx))
	refresh()


func _on_extra_action() -> void:
	if mode == "bag":
		GameState.auto_eat = not GameState.auto_eat
		refresh()
	elif mode == "depot":
		HomesteadDepot.collect()
		refresh()
	elif mode == "sell":  # 팔아도 되는 것을 모두 거래창에 담는다(결제는 [판매하기])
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
			cart_sell[sid] = GameState.count(sid)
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


## 짐이 많을 때 붙이는 경고 꼬리말 (걸음이 느려짐을 알린다)
func _weight_tag(ratio: float) -> String:
	if ratio > 1.0:
		return " · ⚠ 과적! 걸음 ×%.2f" % Balance.weight_mult(ratio)
	if ratio > 0.7:
		return " · ⚠ 무거움 걸음 ×%.2f" % Balance.weight_mult(ratio)
	return ""


func refresh() -> void:
	var gs := GameState
	_clear(grid)
	_clear(detail)
	_clear(doll)
	sort_row.visible = false  # 배낭에서만 _build_sort_row 가 켠다
	var cw := gs.carry_weight()
	var cap := maxf(1.0, gs.carry_capacity())
	weight_bar.max_value = cap
	weight_bar.value = minf(cw, cap)
	var wr := cw / cap
	var load_color := Color("983d28") if wr > 1.0 else (Color("a66b23") if wr > 0.7 else Assets.JADE)
	if weight_bar.get_meta("load_color", Color.TRANSPARENT) != load_color:  # 빛깔이 바뀔 때만 다시 입힌다
		weight_bar.set_meta("load_color", load_color)
		weight_bar.begin_bulk_theme_override()
		weight_bar.add_theme_stylebox_override("background", _flat(Assets.INDIGO, Color("aa8246"), 2))
		weight_bar.add_theme_stylebox_override("fill", _flat(load_color, Color("aa8246"), 2))
		weight_bar.add_theme_color_override("font_color", Color("fff5da"))
		weight_bar.end_bulk_theme_override()
	weight_bar.tooltip_text = "짐 %.1f / %.0f%s" % [cw, cap, _weight_tag(wr)]
	var trading := mode in ["shop", "sell"]
	var person := mode in ["equip", "skill"]
	tab_row.visible = trading or person
	buy_tab.visible = trading and (shop_fac == "" or shop_fac in ShopShelf.SELLERS)
	sell_tab.visible = trading and TradeSystem.can_sell_here()
	equip_tab.visible = person
	skill_tab.visible = person
	_mark(equip_tab, mode == "equip")
	_mark(skill_tab, mode == "skill")
	weight_bar.visible = mode != "skill"
	_mark(buy_tab, mode == "shop")
	_mark(sell_tab, mode == "sell")
	auto_btn.visible = mode in ["sell", "bag"]
	doll.visible = person
	doll.custom_minimum_size = Vector2(540, 530)
	empty_lbl.remove_theme_color_override("font_color")
	var theme_d: Dictionary = ShopShelf.theme_of(shop_fac) if trading else {}
	keeper.visible = trading  # 주인이 없는 가게도 거래창은 보인다
	grid.columns = 1 if mode == "skill" else (4 if mode == "equip" else (5 if keeper.visible else 8))
	grid.add_theme_constant_override("h_separation", 4 if mode == "equip" else 6)
	detail_scroll.get_parent().custom_minimum_size.x = 370 if person else 390
	_clear(keeper)
	if keeper.visible:
		if not theme_d.is_empty():
			_fill_keeper(theme_d)
		InventoryShop._fill_cart(self, 220.0 if not theme_d.is_empty() else 0.0)
	var place := "%s %s" % [DataDB.display_name(gs.current_node), FacilitySystem.name_of(shop_fac) if shop_fac != "" else "상점"]
	if shop_fac == "luxury":
		place = FacilitySystem.name_of(shop_fac)
	match mode:
		"shop":
			title_lbl.text = place
			var fairs := MarketEventSystem.active_fairs(gs.current_node)
			var fair_txt := " · 【%s】" % String(fairs[0]["name"]) if not fairs.is_empty() else ""
			info_lbl.text = "엽전 %d냥 · 짐 %.1f / %.0f%s%s" % [gs.money, cw, cap, fair_txt, _weight_tag(cw / cap)]
			_fill_shop()
		"sell":
			title_lbl.text = place if shop_fac != "" else "%s 매각" % DataDB.display_name(gs.current_node)
			info_lbl.text = "엽전 %d냥 · 원산지에서 멀수록 비싸게 팔립니다%s" % [gs.money, _weight_tag(cw / cap)]
			auto_btn.text = "한꺼번에 담기"
			auto_btn.tooltip_text = "특산물·먹을 것·착용 중인 것은 남기고 모두 거래창에 담습니다"
			_fill_sell()
		"bag":
			title_lbl.text = "배낭"
			info_lbl.text = "엽전 %d냥 · 포만 %d · 짐 %.1f / %.0f%s · 초록 테두리는 바로 쓸 수 있는 것" % [gs.money, int(gs.satiety), cw, cap, _weight_tag(cw / cap)]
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
			info_lbl.text = "초록 = 지금 만들 수 있는 것 · [새 조합] = 비전서 없이 재료를 골라 시도"
			_fill_craft()
		"equip":
			title_lbl.text = "인물과 장비"
			info_lbl.text = "칸을 누르면 쓸 수 있는 장비가, 능력치를 누르면 설명이 나옵니다"
			filter_row.hide()
			sort_row.hide()
			_fill_equip()
			if stat_sel != "":
				InventoryEquip._show_stat(self)
		"skill":
			title_lbl.text = "인물과 장비"
			info_lbl.text = "자리를 고르고, 가운데에서 끼울 기술을 고른 뒤 [갈아 끼우기]를 누르세요"
			filter_row.hide()
			InventorySkill._fill(self)
		"stash", "showcase":
			auto_btn.visible = false
			empty_lbl.visible = false
			InventoryStash._fill(self)
		"depot":
			empty_lbl.visible = false
			InventoryStash._fill_depot(self)

	# 수량을 바꿀 때는 읽던 위치를 지키고 다른 물건을 고르면 처음부터 보여 준다.
	var key := "%s|%s|%s|%s|%s|%s" % [mode, sel_slot, panel_side, sel, skill_slot, stat_sel]
	if key != _detail_key:
		_detail_key = key
		detail_scroll.scroll_vertical = 0


# ---------------------------------------------------------------- 상점
func _fill_keeper(t: Dictionary) -> void:
	InventoryShop._fill_keeper(self, t)


func _fill_shop() -> void:
	InventoryShop._fill_shop(self)


# ---------------------------------------------------------------- 팔기
func _fill_sell() -> void:
	InventoryShop._fill_sell(self)


# ---------------------------------------------------------------- 배낭
## 정렬 키 값(같으면 이름순으로 안정되게)
func _sort_value(id: String) -> Variant:
	return InventoryShop._sort_value(self, id)


func _build_sort_row() -> void:
	InventoryShop._build_sort_row(self)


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
	return InventoryCraft._craft_icon_id(self, c)


func _mat_icon_id(m: Dictionary) -> String:
	return InventoryCraft._mat_icon_id(self, m)


func _fill_craft() -> void:
	InventoryCraft._fill_craft(self)


# ---------------------------------------------------------------- 유물
func _relic_items() -> Array:
	return InventoryCraft._relic_items(self)


func _fill_relic() -> void:
	InventoryCraft._fill_relic(self)


# ---------------------------------------------------------------- 장착
func _worn(slot: String) -> String:
	return InventoryEquip._worn(self, slot)


func _fits(id: String, slot: String) -> bool:
	return InventoryEquip._fits(self, id, slot)


func _doll_label(text: String, pos: Vector2, size_: Vector2, fs: int, color: Color, center := false) -> void:
	InventoryEquip._doll_label(self, text, pos, size_, fs, color, center)


func _fill_equip() -> void:
	InventoryEquip._fill_equip(self)



## 설명이 이름으로 시작하면 이름을 떼고 괄호 속 수치만 남긴다
static func _skill_desc(sk: Dictionary) -> String:
	return InventoryText._skill_desc(sk)


## 장비가 주는 패시브·액티브(고정 + 제작으로 붙은 것)를 한 줄씩. 같은 종류는 높은 등급만 켜진다는 안내 포함.
func _gear_effect_lines(id: String) -> PackedStringArray:
	return InventoryText._gear_effect_lines(self, id)


func _traits_text(id: String) -> String:
	return InventoryText._traits_text(self, id)


func _compare_text(a_id: String, b_id: String) -> String:
	return InventoryText._compare_text(self, a_id, b_id)


# ---------------------------------------------------------------- 공용 부품
func _usable(id: String) -> bool:
	var r := DataDB.get_row(id)
	return r.has("effect") or r.has("satiety")


func _tier(id: String) -> int:
	return clampi(int(DataDB.get_row(id).get("tier", 1)), 1, 5)


func _stats_text(id: String) -> String:
	return InventoryText._stats_text(self, id)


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
		var nm := _small(label, 17)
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
		var bd := _small(badge, 16)
		var tag := _flat(Assets.INDIGO, Assets.BRASS, 1)
		tag.set_content_margin(SIDE_LEFT, 5)
		tag.set_content_margin(SIDE_RIGHT, 5)
		bd.add_theme_stylebox_override("normal", tag)
		bd.add_theme_color_override("font_color", Color("fff5da"))
		bd.clip_text = true
		bd.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bd.size = Vector2(minf(94, bd.get_theme_font("font").get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14), 23)
		bd.position = Vector2(99 - bd.size.x, 4)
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
	ic.custom_minimum_size = Vector2(68, 68) if mode in ["shop", "sell"] else Vector2(88, 88)
	detail.add_child(ic)


func _detail_head(id: String, name_text: String, note: String) -> void:
	_detail_icon(id)
	_detail_text(name_text, Assets.INDIGO, 27)
	var r := DataDB.get_row(id)
	_detail_text("%d등급 · 무게 %.1f" % [_tier(id), GameState.item_weight(id)], Color(0.4, 0.3, 0.15), 19)
	var st := _stats_text(id)
	if st != "":
		_detail_text(st, Color(0.12, 0.35, 0.15), 19)
	var desc := (String(r.get("desc", r.get("note", ""))) + "\n" + MuseumLink.short(id)).strip_edges()
	if desc.length() > 45:  # 긴 설명은 남는 자리에서만 스크롤해 아래 결정 버튼이 가려지지 않게 한다
		if detail.get_child(0) is TextureRect:  # 설명이 길면 물건 그림을 줄여 자리를 낸다
			(detail.get_child(0) as TextureRect).custom_minimum_size = Vector2(34, 34)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.custom_minimum_size = Vector2(0, 55)
		detail.add_child(sc)
		_detail_text(desc, Assets.UI_INK, 19)
		var body_lbl: Label = detail.get_child(detail.get_child_count() - 1)
		body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body_lbl.reparent(sc, false)
	elif desc != "":
		_detail_text(desc, Assets.UI_INK, 19)
	if note != "":
		_detail_text(note, Color(0.4, 0.3, 0.15), 19)


func _detail_text(text: String, color: Color, fs := 20) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if fs >= 25 and Assets.font_bold:
		l.add_theme_font_override("font", Assets.font_bold)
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
	UiKit.pick(b, on)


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
