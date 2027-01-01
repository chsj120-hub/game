class_name BattleSpecial
extends RefCounted
## 전투 '특수 행동' 창: 적 하나를 대상으로 아는 방법(비용 표시) / 모르는 방법 찾기(기색·돈·물건) / 포획.
## 조건과 비용은 모두 SpecialSystem.check()/pay() 를 쓴다.

const COL_READY := Color("ffd873")
const COL_LACK := Color("a3260f")
const BAG_SHEETS := ["04_food_staples.json:foods", "10_herbs.json:herbs", "05_materials.json:materials", "03_specialties.json:specialties"]


static func _check(host, e: Combatant, g: Dictionary, ap := -1) -> Dictionary:
	return SpecialSystem.check(g, e, host.engine, ap if ap >= 0 else (host.current.ap if host.current else 0), host.used_gimmicks)


## 이 적에게 아는 방법이 있나 → {state: ready|lack|"", g, res}. 바로 쓸 수 있는 방법, 아직 안 쓴 방법 차례로 고른다
static func state_of(host, e: Combatant, ap := -1) -> Dictionary:
	var lack := {"state": ""}
	for g in SpecialSystem.known(e.id):
		var r := _check(host, e, g, ap)
		if r["ok"]:
			return {"state": "ready", "g": g, "res": r}
		if lack["state"] == "" or (lack["res"]["used"] and not r["used"]):
			lack = {"state": "lack", "g": g, "res": r}
	return lack


## 고른 적 → 바로 통하는 적 → 첫 번째 적
static func target(host) -> Combatant:
	var t: Combatant = host.selected_target
	if t and t.side == "enemy" and t.is_alive():
		return t
	var foes: Array = host.engine.living(host.engine.enemies)
	for e in foes:
		if state_of(host, e)["state"] == "ready":
			return e
	return foes[0] if not foes.is_empty() else null


static func _short(e: Combatant, g: Dictionary, c: Dictionary) -> String:
	var ct := SpecialSystem.cost_text(c)
	if String(g["type"]) in SpecialSystem.TALK_TYPES:
		return (SpecialSystem.method_name(g, DataDB.get_row(e.id)) + " " + ct).strip_edges()
	return ct


## 적 이름판 위 꼬리표 {text, ready} — 아는 방법이 있을 때만
static func plate_tag(host, e: Combatant) -> Dictionary:
	if host.engine == null or e.side != "enemy" or not e.is_alive():
		return {}
	if not host._tag_cache.has(e.uid):  # 그릴 때마다 다시 세지 않는다(_refresh_state 가 비운다)
		var s := state_of(host, e, 99)  # 행동력은 차례마다 바뀌므로 여기서는 따지지 않는다
		var ready: bool = s["state"] == "ready"
		var hide: bool = s["state"] == "" or s["res"]["used"] or SpecialSystem.debuff_turns(e) > 0
		host._tag_cache[e.uid] = {} if hide else {"ready": ready, "text": ("통함 · " if ready else "약점 · ") + _short(e, s["g"], s["res"]["cost"])}
	return host._tag_cache[e.uid]


## 명령 창의 [특수 행동] 단추
static func main_button(host) -> Button:
	var t := target(host)
	var s: Dictionary = state_of(host, t) if t else {"state": ""}
	var state := String(s["state"])
	var sub := "돈·물건·말"
	match state:
		"ready":
			sub = "통함! %s (행동력 %d)" % [_short(t, s["g"], s["res"]["cost"]), int(s["res"]["cost"]["ap"])]
		"lack":
			var held: bool = s["res"]["used"] or SpecialSystem.debuff_turns(t) > 0
			sub = String(s["res"]["why"]) if held else "약점 %s · %s" % [_short(t, s["g"], s["res"]["cost"]), s["res"]["why"]]
		_:
			if t and not SpecialSystem.unknown(t.id).is_empty():
				sub = "약점 모름"
	var b := BattleCard.tile(host, "특수 행동", sub, "special", host._open_special, host.current.ap < 1, COL_LACK if state in ["ready", "lack"] else UiKit.INK,
		{"ready": "통함!", "lack": "약점을 앎"}.get(state, sub))
	b.tooltip_text = "%s고른 적 하나에게 돈·물건·말로 싸움을 그치게 하거나 사로잡습니다" % ("%s: %s\n" % [t.name, sub] if t else "")
	if state == "ready":
		UiKit.glow(b, true)
	return b


## 단추 위에 놓는 안내 글(길면 두 줄)
static func _hint(host, text: String) -> void:
	var l := Label.new()
	l.text = text
	var w: float = host.LIST.size.x - 14.0
	l.custom_minimum_size = Vector2(w, 26.0 * clampi(ceili(host.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x * 1.04 / w), 1, 2))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = 2
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_color", COL_READY)
	host.bar.add_child(l)


static func open(host) -> void:
	host._clear_bar()
	host.sub_menu = "special"
	var e := target(host)
	if e == null:
		host._show_commands()
		return
	host.selected_target = e
	var row := DataDB.get_row(e.id)
	host.info_label.text = "대상 %s · 행동력 %d — 고른 적 하나에게만 씁니다(다른 적을 누르면 바뀝니다)" % [e.name, host.current.ap]
	var clue := SpecialSystem.clue_text(e.id) if SpecialSystem.looked(e.id) else ""
	if clue != "":
		_hint(host, "실마리: " + clue)
	elif e.is_boss():
		_hint(host, "우두머리는 물러나지 않고 %d턴 약해집니다. 첫 차례보다 큰 기술이 오기 직전에 쓰면 좋습니다" % SpecialSystem.boss_turns())
	elif host.engine.driven_off > 0:
		_hint(host, "먼저 물러난 이를 본 적은 더 많이 바랍니다 — 돈과 물건이 1.5배 듭니다")
	for g in SpecialSystem.known(e.id):
		var r := _check(host, e, g)
		var ct := SpecialSystem.cost_text(r["cost"])
		var item := String(r["cost"]["item"])
		var ic: Texture2D = Assets.any_icon(item) if item != "" else (Assets.tex("res://assets/ui/stat/coin.png") if int(r["cost"]["money"]) > 0 else Assets.act_icon("perform" if g["type"] == "purify" else "party"))
		var why := "" if r["ok"] else String(r["why"])
		var b := BattleCard.row(host, SpecialSystem.method_name(g, row), "%s%s" % [ct + " · " if ct != "" else "", SpecialSystem.effect_text(g, row)], ic, int(r["cost"]["ap"]), "아직 안 됨" if why.length() > 9 else why, use.bind(host, e, g))
		if why.length() > 9:  # 긴 까닭은 아래 두 줄 자리에 온전히 적는다
			(b.get_child(b.get_child_count() - 1) as Label).text = "%s%s" % [ct + " · " if ct != "" else "", why]
		b.clip_text = true
		b.text = " ".join(PackedStringArray([b.text, ct, why]))
		b.tooltip_text = "%s\n통하면: %s%s" % [String(g.get("note", "")), SpecialSystem.effect_text(g, row), "\n큰 기술이 오기 직전에 쓰면 좋습니다" if e.is_boss() else ""]
		if r["ok"]:
			UiKit.glow(b, true)
	var left := SpecialSystem.unknown(e.id)
	if not left.is_empty():
		var shut := "이미 약해짐" if SpecialSystem.debuff_turns(e) > 0 else ("행동력 1 필요" if host.current.ap < 1 else "")
		if not SpecialSystem.looked(e.id):
			BattleCard.row(host, "기색 살피기", "무엇에 끌리고 무엇을 꺼리는지 실마리를 얻는다", Assets.act_icon("search"), 1, shut, look.bind(host, e))
		if not SpecialSystem.refused(e.id, "money") and not SpecialSystem.known(e.id).any(func(g): return g["type"] == "bribe"):
			BattleCard.row(host, "돈 건네 보기", "얼마를 바라는지 돈을 내밀어 본다", Assets.tex("res://assets/ui/stat/coin.png"), 1, shut, open_money.bind(host, e))
		BattleCard.row(host, "배낭에서 물건 내밀기", "좋아하거나 꺼리는 물건을 찾아본다", Assets.act_icon("bag"), 1, shut, open_bag.bind(host, e))
	BattleCard.row(host, "포획", "체력 30% 이하일 때 도구로 사로잡는다. 우두머리는 안 됨", Assets.act_icon("hunt"), 2, "" if host.current.ap >= 2 else "행동력 2 필요", host._open_capture)
	host._show_back(host._show_commands)
	host._refresh_state()


# ------------------------------------------------------------ 모르는 방법 찾기
static func open_money(host, e: Combatant) -> void:
	host._clear_bar()
	var have: int = GameState.money - host.engine.money_spent
	host.info_label.text = "%s에게 얼마를 건넬까요? 가진 돈 %d냥" % [e.name, have]
	_hint(host, "모자라거나 받지 않으면 돈은 돌려받고 행동력 1만 잃습니다. 더 준 돈은 돌려받지 못합니다")
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = have
	spin.step = 1
	spin.suffix = "냥"
	spin.value = mini(20, have)
	spin.custom_minimum_size = Vector2(212, 54)
	spin.get_line_edit().add_theme_font_size_override("font_size", 24)
	host.bar.add_child(spin)
	for n in [10, 50, 100]:
		host._add_btn("+%d" % n, func(): spin.value += n, Vector2(150, 54))
	host._add_btn("비우기", func(): spin.value = 0, Vector2(212, 54))
	var give: Button = host._add_btn("이 돈을 건네기 · 행동력 1", func():
		spin.apply()
		offer_money(host, e, int(spin.value)), Vector2(466, 54))
	give.disabled = have <= 0
	host._show_back(open.bind(host))


static func open_bag(host, e: Combatant) -> void:
	host._clear_bar()
	host.info_label.text = "%s에게 무엇을 내밀까요? 통하지 않으면 물건은 그대로이고 행동력 1만 잃습니다" % e.name
	var clue := SpecialSystem.clue_text(e.id) if SpecialSystem.looked(e.id) else ""
	if clue != "":
		_hint(host, "실마리: " + clue)
	var ids := bag_items(host)
	host._show_back(open.bind(host))
	for id in ids:
		var no := SpecialSystem.refused(e.id, id)
		var b := BattleCard.row(host, "%s ×%d" % [GameState.item_display_name(id), int(host.engine.items[id])], "건네 본다", Assets.any_icon(id), 1, "안 통함" if no else "", offer_item.bind(host, e, id))
		b.tooltip_text = String(DataDB.get_row(id).get("desc", ""))
	if ids.is_empty():
		host.info_label.text = "내밀 만한 재료·음식·약초·교역품이 배낭에 없습니다"


static func bag_items(host) -> Array:
	var out := []
	for raw in host.engine.items.keys():
		if int(host.engine.items[raw]) > 0 and String(DataDB.get_row(String(raw)).get("_sheet", "")) in BAG_SHEETS:
			out.append(String(raw))
	out.sort_custom(func(a, b):
		var sa := BAG_SHEETS.find(String(DataDB.get_row(a)["_sheet"]))
		var sb := BAG_SHEETS.find(String(DataDB.get_row(b)["_sheet"]))
		return sa < sb if sa != sb else a < b)
	return out


static func look(host, e: Combatant) -> void:
	SpecialSystem.spend_ap(host.current, 1)
	var before := SpecialSystem.known(e.id).size()
	SpecialSystem.look(e.id)
	var clue := SpecialSystem.clue_text(e.id)
	var got := SpecialSystem.known(e.id).size() - before
	_log(host, "%s의 기색을 살폈다.%s%s" % [e.name, " 말이나 의식이 통할 만한 상대다." if got > 0 else "", " " + clue + "." if clue != "" else ""])
	_again(host)


static func offer_money(host, e: Combatant, amount: int) -> void:
	if amount <= 0 or amount > GameState.money - host.engine.money_spent:
		return
	for g in SpecialSystem.methods(e.id):
		if String(g["type"]) != "bribe":
			continue
		var c := SpecialSystem.cost(g, DataDB.get_row(e.id), host.engine)
		var need := int(c["money"])
		if amount < need:
			SpecialSystem.spend_ap(host.current, 1)
			_log(host, "%s — %s" % [e.name, "돈을 세어 보더니 조금만 더 얹으라는 눈치다." if amount * 10 >= need * 7 else ("코웃음을 치지만 눈은 돈주머니를 떠나지 않는다." if amount * 2 >= need else "이까짓 푼돈이냐며 화를 낸다.")])
			_again(host)
			return
		c["money"] = amount  # 더 준 돈은 돌려받지 못한다
		_success(host, e, g, c)
		return
	SpecialSystem.spend_ap(host.current, 1)
	SpecialSystem.refuse(e.id, "money")
	_log(host, "%s — 돈에는 눈길도 주지 않는다." % e.name)
	_again(host)


static func offer_item(host, e: Combatant, item: String) -> void:
	for g in SpecialSystem.methods(e.id):
		if not (String(g["type"]) in SpecialSystem.ITEM_TYPES) or String(g["item"]) != item:
			continue
		var c := SpecialSystem.cost(g, DataDB.get_row(e.id), host.engine)
		if int(host.engine.items.get(item, 0)) < int(c["qty"]):  # 맞는 물건이지만 모자라다: 물건·기회는 그대로, 도감에는 적는다
			SpecialSystem.spend_ap(host.current, 1)
			SpecialSystem.learn(e.id, g)
			_log(host, "%s에게 %s 통한다! 다만 %d개는 있어야 한다. 적 도감에 적었다." % [e.name, TownsfolkSystem._j(DataDB.display_name(item), "이", "가"), int(c["qty"])])
			_again(host)
			return
		_success(host, e, g, c)
		return
	SpecialSystem.spend_ap(host.current, 1)
	SpecialSystem.refuse(e.id, item)
	_log(host, "%s — %s에는 아무 반응이 없다." % [e.name, DataDB.display_name(item)])
	_again(host)


# ------------------------------------------------------------ 아는 방법 쓰기
static func use(host, e: Combatant, g: Dictionary) -> void:
	var r := _check(host, e, g)
	if not r["ok"]:
		open(host)
		return
	if not (String(g["type"]) in ["purify", "riddle", "debate"]):
		_success(host, e, g, r["cost"])
		return
	var mg_id := String(g.get("minigame", ""))
	var mg: MinigameBase = MinigameBase.create("rhythm", DataDB.battle_minigames.get("rhythm", {}), "제령") if mg_id in ["", "rhythm"] else MinigameBase.create_from_catalog(mg_id)
	if mg == null:
		_success(host, e, g, r["cost"])
		return
	host._clear_bar()
	host.add_child(mg)
	mg.finished.connect(func(ok: bool): minigame_done(host, e, g, ok))


## 문답·장단은 실패하면 그 싸움에서 그 적에게 다시 쓸 수 없다(행동력도 든다)
static func minigame_done(host, e: Combatant, g: Dictionary, ok: bool) -> void:
	var c := SpecialSystem.cost(g, DataDB.get_row(e.id), host.engine)  # 단추에 적힌 값과 같게(먼저 물러난 이가 있으면 더 든다)
	if ok:
		_success(host, e, g, c)
		return
	host.used_gimmicks["%d:%s" % [e.uid, SpecialSystem.key(g)]] = true
	SpecialSystem.spend_ap(host.current, int(c["ap"]))
	_log(host, "%s — %s에 실패했다. 이 싸움에서는 다시 통하지 않는다." % [e.name, SpecialSystem.method_name(g, DataDB.get_row(e.id))])
	host._continue_turn()


static func _success(host, e: Combatant, g: Dictionary, c: Dictionary) -> void:
	host.used_gimmicks["%d:%s" % [e.uid, SpecialSystem.key(g)]] = true
	SpecialSystem.pay(c, host.engine, host.current)
	var ct := SpecialSystem.cost_text(c)
	_log(host, "%s %s%s — %s" % [e.name, SpecialSystem.method_name(g, DataDB.get_row(e.id)), "(%s)" % ct if ct != "" else "", String(g.get("note", "통했다!"))])
	if SpecialSystem.learn(e.id, g):
		_log(host, "【적 도감】 %s에게 통하는 방법을 적었다." % DataDB.display_name(e.id))
	AudioManager.play_sfx("heal")
	host.engine.apply_special(e, g)
	if not e.is_alive() and host.selected_target == e:
		host.selected_target = null
	host._continue_turn()


## 헛손질 뒤: 행동력이 남았으면 같은 창에 머문다
static func _again(host) -> void:
	if host.current.ap >= 1:
		open(host)
	else:
		host._continue_turn()


static func _log(host, text: String) -> void:
	host.log_text(text)
