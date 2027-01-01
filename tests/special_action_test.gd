extends SceneTree
## 특수 행동(고른 적 하나 · 비용 · 약점 찾기 · 보스 약화)과 도주 벌칙 — docs/적_등장_규칙.md 10

var main: Control
var gs
var db
var bt
var SP
var BS
var fail := false
var _finished := 0  ## 끝까지 돈 항목 수 — 스크립트 오류로 끊긴 항목은 여기서 잡힌다


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[SPECIAL] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _new(cls := "cls_merchant") -> void:
	load("res://scripts/systems/NewGameSetup.gd").new_game(cls)
	gs.rng.seed = 7


## 전투를 열고 주인공 차례까지 기다린다. 가방은 시작 전에 채운다
func _fight(waves: Array, bag := {}, inst := {}) -> void:
	for id in bag:
		gs.inventory[id] = int(bag[id])
	var row := {"id": "test_special", "name": "특수 행동 시험", "waves": waves}
	row.merge(inst, true)
	main._begin_battle(row, "")
	for i in 600:
		if bt.current and bt.current.side == "ally" and not bt._busy:
			break
		await process_frame
	bt.current.ap = 5


func _end() -> void:
	main._on_battle_finished("fled", {})
	await process_frame


func _texts() -> String:
	var out := PackedStringArray()
	for ch in bt.bar.get_children():
		if ch is Button and not ch.is_queued_for_deletion():
			out.append(String(ch.text) + ("(꺼짐)" if ch.disabled else ""))
	return " | ".join(out)


func _g(id: String, key: String) -> Dictionary:
	for g in SP.methods(id):
		if SP.key(g) == key:
			return g
	return {}


func _run() -> void:
	for i in 5:
		await process_frame
	Engine.time_scale = 20.0
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	SP = load("res://scripts/systems/SpecialSystem.gd")
	BS = load("res://scripts/battle/BattleSpecial.gd")
	bt = main.battle
	root.get_node("/root/Settings").data["tutorial"] = false
	_data()
	await _lacking()
	await _only_one()
	await _money()
	await _items()
	await _boss()
	await _minigame()
	await _minigame_flow()
	_flee()
	_lore()
	_shop_and_save()
	check(_finished == 11, "열한 항목이 모두 끝까지 돌았다 (%d)" % _finished)
	print("[SPECIAL] ", "실패 있음" if fail else "모두 통과")
	quit(1 if fail else 0)


func _data() -> void:
	var none := []
	var no_item := []
	for e in db.table("12_enemies.json", "enemies"):
		if SP.methods(String(e["id"])).is_empty():
			none.append(e["id"])
		for g in SP.methods(String(e["id"])):
			if g.has("item") and not (String(db.get_row(String(g["item"])).get("_sheet", "")) in BS.BAG_SHEETS):
				no_item.append(g["item"])
	check(none.is_empty(), "모든 적에게 통하는 방법이 있다 %s" % str(none))
	check(no_item.is_empty(), "필요한 물건은 모두 배낭 제출 목록에 나온다 %s" % str(no_item))
	check(SP.family("en_bandit_red") == "en_bandit" and SP.family("en_imjin_waebyeong_ghost") == "en_imjin_waebyeong_ghost", "변종은 원종과 약점을 나누고, 계통이 다르면 따로 센다")
	var small: Dictionary = SP.cost(_g("en_dokkaebi", "lure:food_buckwheat"), db.get_row("en_dokkaebi"))
	var big: Dictionary = SP.cost(_g("en_dokkaebi_general", "lure:food_buckwheat"), db.get_row("en_dokkaebi_general"))
	check(int(big["qty"]) > int(small["qty"]), "정예는 더 많이 든다 (메밀 %d → %d)" % [small["qty"], big["qty"]])
	_finished += 1


## 조건이 모자라면 단추가 꺼지고 까닭이 보이며, 기회는 사라지지 않는다
func _lacking() -> void:
	_new()
	SP.learn("en_wolf", _g("en_wolf", "ward:item_torch"))
	await _fight([["en_wolf"]], {"item_torch": 1})
	var line := _texts()
	check("약점 관솔 횃불 4 · 3개 모자람" in line,"모자라면 명령 단추에 까닭이 보인다 (%s)" % line)
	bt._open_special()
	line = _texts()
	check("횃불" in line and "3개 모자람" in line and "(꺼짐)" in line, "방법 단추가 꺼지고 모자란 수가 보인다")
	BS.use(bt, bt.engine.enemies[0], _g("en_wolf", "ward:item_torch"))
	check(bt.used_gimmicks.is_empty() and bt.current.ap == 5 and int(bt.engine.items["item_torch"]) == 1, "모자란 채로는 기회·행동력·물건을 잃지 않는다")
	check(not BS.plate_tag(bt, bt.engine.enemies[0]).get("ready", true), "이름판 꼬리표는 '약점'(모자람)")
	bt.engine.items["item_torch"] = 4
	bt._show_commands()
	bt._refresh_state()
	check("통함!" in _texts() and "횃불 4 (행동력 1)" in _texts(), "갖추면 '통함!'과 비용이 보인다 (%s)" % _texts())
	check(BS.plate_tag(bt, bt.engine.enemies[0]).get("ready", false), "이름판 꼬리표는 '통함'")
	await _end()
	_finished += 1


## 고른 적 하나에게만. 같은 물건을 싸움에서 써도 두 몫이 모두 빠진다
func _only_one() -> void:
	_new()
	SP.learn("en_dokkaebi_small", _g("en_dokkaebi_small", "lure:food_buckwheat"))
	await _fight([["en_dokkaebi_small", "en_dokkaebi_small", "en_dokkaebi_small"]], {"food_buckwheat": 8})
	var foe = bt.engine.enemies[1]
	bt.selected_target = foe
	BS.use(bt, foe, _g("en_dokkaebi_small", "lure:food_buckwheat"))
	check(not foe.is_alive() and bt.engine.enemies[0].is_alive() and bt.engine.enemies[2].is_alive(), "셋 가운데 고른 하나만 물러난다")
	check(int(bt.engine.items["food_buckwheat"]) == 5 and gs.count("food_buckwheat") == 8, "한 마리 몫(3)만 든다")
	bt.engine.items["food_buckwheat"] = 4  # 싸움 도중 하나를 먹었다고 치자
	gs.sync_after_battle(bt.engine)
	check(gs.count("food_buckwheat") == 4, "끝나면 바친 것과 먹은 것이 모두 빠진다 (%d)" % gs.count("food_buckwheat"))
	await _end()
	_finished += 1


func _money() -> void:
	_new("cls_eosa")
	gs.money = 100
	await _fight([["en_bandit", "en_wolf"]])
	var man = bt.engine.enemies[0]
	var wolf = bt.engine.enemies[1]
	var ap: int = bt.current.ap
	BS.offer_money(bt, man, 5)
	check(bt.engine.money_spent == 0 and man.is_alive() and bt.current.ap == ap - 1, "모자란 돈은 돌려받고 행동력만 든다")
	check(SP.known("en_bandit").is_empty(), "모자란 돈으로는 액수를 알 수 없다")
	BS.offer_money(bt, man, 30)
	check(not man.is_alive() and bt.engine.money_spent == 30, "넉넉히 주면 준 만큼 들고 물러난다 (%d냥)" % bt.engine.money_spent)
	check(SP.knows("en_bandit_red", _g("en_bandit_red", "bribe")), "통한 방법은 도감에 적히고 변종에게도 통하는 줄 안다")
	bt.current.ap = 5
	BS.offer_money(bt, wolf, 30)
	bt.selected_target = wolf
	bt._open_special()
	check(bt.engine.money_spent == 30 and not ("돈 건네" in _texts()), "짐승은 돈에 관심이 없고, 다시 묻지 않는다")
	gs.sync_after_battle(bt.engine)
	check(gs.money == 70, "끝나면 돈이 빠진다 (%d)" % gs.money)
	_new("cls_merchant")
	check(int(SP.cost(_g("en_bandit", "bribe"), db.get_row("en_bandit"))["money"]) == 14, "객주는 뇌물이 30% 싸다")
	await _end()
	_finished += 1


func _items() -> void:
	_new()
	await _fight([["en_boar_herd"]], {"food_acorn": 3, "mat_iron": 2, "item_bait": 4})
	var foe = bt.engine.enemies[0]
	bt._open_special()
	check("기색 살피기" in _texts() and "배낭에서 물건" in _texts() and "약점 모름" not in _texts(), "모르는 적: 살피기·돈·물건 단추가 나온다")
	BS.look(bt, foe)
	check("산열매" in SP.clue_text("en_boar_herd") and SP.looked("en_boar_red"), "기색을 살피면 실마리가 나온다 (%s)" % SP.clue_text("en_boar_herd"))
	BS.offer_item(bt, foe, "mat_iron")
	check(int(bt.engine.items["mat_iron"]) == 2 and SP.refused("en_boar_herd", "mat_iron") and foe.is_alive(), "틀린 물건은 돌려받고 '안 통함'으로 적힌다")
	BS.offer_item(bt, foe, "food_acorn")
	check(int(bt.engine.items["food_acorn"]) == 3 and SP.knows("en_boar_herd", _g("en_boar_herd", "lure:food_acorn")) and foe.is_alive(), "맞지만 모자란 물건: 방법만 알게 되고 물건은 그대로")
	bt.current.ap = 5
	BS.offer_item(bt, foe, "item_bait")
	check(not foe.is_alive() and int(bt.engine.items["item_bait"]) == 0, "맞는 물건을 넉넉히 내밀면 물러난다")
	await _end()
	_finished += 1


## 보스는 체력을 잃지 않고 몇 턴 약해진다. 겹치지 않는다
func _boss() -> void:
	_new()
	for g in SP.methods("en_bulgasari"):
		SP.learn("en_bulgasari", g)
	await _fight([["en_bulgasari"]], {"mat_iron": 30, "item_fire_arrows": 9})
	var boss = bt.engine.enemies[0]
	var hp: float = boss.hp
	var def0: float = boss.defense()
	BS.use(bt, boss, _g("en_bulgasari", "lure:mat_iron"))
	check(boss.is_alive() and is_equal_approx(boss.hp, hp), "보스 체력은 그대로다")
	check(boss.defense() < def0 * 0.75 and SP.debuff_turns(boss) == 3, "세 턴 동안 방어가 떨어진다 (%.0f → %.0f)" % [def0, boss.defense()])
	var again: Dictionary = SP.check(_g("en_bulgasari", "ward:item_fire_arrows"), boss, bt.engine, 5, bt.used_gimmicks)
	check(not again["ok"] and "약해져" in String(again["why"]), "약해진 동안에는 다른 방법을 겹쳐 쓸 수 없다")
	for i in 3:
		boss.end_turn()
	check(SP.debuff_turns(boss) == 0 and is_equal_approx(boss.defense(), def0), "세 턴이 지나면 돌아온다")
	check(SP.check(_g("en_bulgasari", "ward:item_fire_arrows"), boss, bt.engine, 5, bt.used_gimmicks)["ok"], "그 뒤에는 다른 방법을 쓸 수 있다")
	check(not SP.check(_g("en_bulgasari", "lure:mat_iron"), boss, bt.engine, 5, bt.used_gimmicks)["ok"], "같은 방법은 한 싸움에 한 번")
	await _end()
	_finished += 1


func _minigame() -> void:
	_new()
	SP.learn("en_ghost", _g("en_ghost", "purify"))
	await _fight([["en_ghost", "en_ghost"]])
	var foe = bt.engine.enemies[0]
	var g := _g("en_ghost", "purify")
	BS.minigame_done(bt, foe, g, false)
	check(bt.current.ap == 3 and foe.is_alive(), "장단을 놓치면 행동력(2)만 든다")
	check(not SP.check(g, foe, bt.engine, 5, bt.used_gimmicks)["ok"] and SP.check(g, bt.engine.enemies[1], bt.engine, 5, bt.used_gimmicks)["ok"], "그 적에게만 다시 쓸 수 없다")
	BS.minigame_done(bt, bt.engine.enemies[1], g, true)
	check(not bt.engine.enemies[1].is_alive() and foe.is_alive(), "장단을 맞추면 그 귀신만 성불한다")
	await _end()
	# 설득: 신분이 낮으면 막히고, 암행어사는 신분을 따지지 않는 대신 피로가 든다
	var p := _g("en_bandit", "persuade")
	_new()
	await _fight([["en_bandit"]])
	check("신분 2 필요" == String(SP.check(p, bt.engine.enemies[0], bt.engine, 5, {})["why"]), "신분이 낮으면 설득이 막힌다")
	await _end()
	_new("cls_eosa")
	await _fight([["en_bandit"]])
	gs.fatigue = 10.0
	SP.learn("en_bandit", p)
	BS.use(bt, bt.engine.enemies[0], p)
	check(bt.engine.state == bt.engine.State.VICTORY and is_equal_approx(gs.fatigue, 15.0), "어사는 신분 없이 설득한다 · 피로 +5 (%.0f)" % gs.fatigue)
	await _end()
	_finished += 1


func _open_minigame() -> Control:
	for ch in bt.get_children():
		if ch.has_signal("finished") and "time_left" in ch and not ch.is_queued_for_deletion():
			return ch
	return null


## 문답·장단 단추를 누르면 미니게임이 실제로 열리고, 끝나면 결과가 그 적에게만 걸린 채 명령 창으로 돌아온다
func _minigame_flow() -> void:
	var MB = load("res://scripts/minigames/MinigameBase.gd")
	var ids := {}
	for e in db.table("12_enemies.json", "enemies"):
		for g in SP.methods(String(e["id"])):
			if String(g.get("minigame", "rhythm")) != "rhythm":
				ids[g["minigame"]] = true
	for mid in ids:
		var made = MB.create_from_catalog(mid)
		check(made != null, "미니게임 %s 이(가) 만들어진다" % mid)
		if made:
			made.free()
	for row in [["en_ghost", "purify", true], ["en_dokkaebi", "riddle", false], ["en_cultist", "debate", true]]:
		_new()
		gs.rank = 5
		var g := _g(row[0], row[1])
		SP.learn(row[0], g)
		await _fight([[row[0], row[0]]], {}, {"enemy_scale": 0.2})
		var foe = bt.engine.enemies[0]
		BS.use(bt, foe, g)
		await process_frame
		var mg := _open_minigame()
		check(mg != null and foe.is_alive() and bt.current.ap == 5, "%s: 단추를 누르면 미니게임이 열리고 아직 아무것도 들지 않는다" % row[1])
		if mg == null:
			continue
		var ev := InputEventMouseButton.new()  # 미니게임 밑의 적을 눌러도 명령 창이 다시 열리지 않는다
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = bt._slot_rect(bt.engine.enemies[1]).get_center()
		root.push_input(ev, true)
		await process_frame
		check(_texts() == "" and bt.selected_target != bt.engine.enemies[1], "%s: 하는 동안에는 뒤의 적이 눌리지 않는다" % row[1])
		mg._end(row[2])
		for i in 200:
			if _open_minigame() == null:
				break
			await process_frame
		await process_frame
		check(foe.is_alive() != row[2] and bt.engine.enemies[1].is_alive() and "특수 행동" in _texts(), "%s: %s 뒤 명령 창으로 돌아온다" % [row[1], "성공" if row[2] else "실패"])
		await _end()
	_finished += 1


func _flee() -> void:
	_new()
	for row in [["road", "", 60, 5.0], ["mountain", "", 120, 10.0], ["mountain", "pass_x", 0, 0.0]]:
		gs.fatigue = 0.0
		var t0: int = gs.minutes
		gs.flags["enc_grace_until"] = t0 + 240
		SP.apply_flee({"terrain": row[0], "pass": row[1]})
		check(gs.minutes - t0 == int(row[2]) and is_equal_approx(gs.fatigue, float(row[3])), "%s%s 도주: %d분 · 피로 %.0f" % [row[0], "(고갯길)" if row[1] != "" else "", gs.minutes - t0, gs.fatigue])
		if row[1] == "":
			check(int(gs.flags["enc_grace_until"]) - gs.minutes <= 120, "도망친 뒤에는 두 시간 안에 다시 마주칠 수 있다")
	# 연막통은 벌칙 없음, 도주·물러나기는 벌칙
	for how in [["smoke", 0], ["flee", 60], ["retreat", 60]]:
		var t1: int = gs.minutes
		main.battle.instance = {"id": "x", "terrain": "road"}
		main._on_battle_finished("fled", {"escape": how[0]})
		check(gs.minutes - t1 == int(how[1]), "%s → %d분" % [how[0], gs.minutes - t1])
	_finished += 1


## 싸운 횟수·소문·병영으로 약점을 알게 된다
func _lore() -> void:
	_new()
	for i in 2:
		SP.note_fights(["en_wolf", "en_wolf_black"])
	check(SP.fights("en_wolf") == 2 and SP.known("en_wolf").is_empty(), "한 싸움은 같은 무리를 한 번만 센다")
	SP.note_fights(["en_wolf_black"])
	check(SP.known("en_wolf").size() == 1, "세 번 싸우면 하나를 안다")
	for i in 3:
		SP.note_fights(["en_wolf"])
	check(SP.unknown("en_wolf").is_empty(), "여섯 번 싸우면 모두 안다")
	_new()
	var h: Dictionary = SP.hear_daily()
	check(not h.is_empty() and String(h["say"]) != "" and SP.hear_daily().is_empty(), "소문은 하루 한 번 (%s)" % h.get("tip", ""))
	var id: String = String(gs.enemy_lore.keys()[0])
	check(gs.bestiary.is_empty() and int(db.get_row(id)["tier"]) <= gs.rank + 1, "들은 것만으로는 물리친 것으로 치지 않는다 · 만날 만한 적만")
	var CE = load("res://scripts/ui/modals/CodexEntries.gd")
	var hit := {}
	for grp in CE.enemies(false):
		for e in (grp["items"] if grp is Dictionary and grp.has("items") else [grp]):
			if e is Dictionary and "【특수 행동】" in String(e.get("detail", "")):
				hit = e
	check(not hit.is_empty() and int(hit["dim"]) == 1 and "아직 물리치거나" in String(hit["detail"]), "도감에는 이름과 약점만 열린다")
	gs.money = 500
	var before: int = gs.enemy_lore.size()
	var price: int = SP.barracks_cost()
	var r: Dictionary = SP.ask_barracks()
	check(String(r["err"]) == "" and String(r["tip"]) != "" and gs.money == 500 - price and gs.enemy_lore.size() >= before, "병영에서 %d냥을 내고 듣는다" % price)
	gs.money = 0
	check("부족" in String(SP.ask_barracks()["err"]), "돈이 모자라면 듣지 못한다")
	_finished += 1


func _shop_and_save() -> void:
	_new()
	SP.learn("en_tiger", _g("en_tiger", "ward:sp_sangju_gotgam"))
	SP.refuse("en_tiger", "money")
	SP.note_fights(["en_tiger"])
	var snap: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	_new()
	check(SP.known("en_tiger").is_empty(), "새 여정에서는 약점을 다시 찾는다")
	gs.deserialize_state(snap)
	check(SP.known("en_tiger").size() == 1 and SP.refused("en_tiger", "money") and SP.fights("en_tiger") == 1, "저장했다 불러와도 아는 것이 남는다")
	_new()
	var TR = load("res://scripts/systems/TradeSystem.gd")
	var miss := []
	for n in db.nodes():
		if "market" in n.get("facilities", []):
			gs.current_node = String(n["id"])
			gs.current_region = String(db.region_of_node(gs.current_node))
			if not TR.shop_list().any(func(e): return e["id"] == "food_buckwheat"):
				miss.append(n["id"])
	check(miss.is_empty(), "도회 장터마다 메밀을 판다 %s" % str(miss))
	var towns := 0
	var has := 0
	for n in db.nodes():
		if "market5" in n.get("facilities", []):
			gs.current_node = String(n["id"])
			gs.current_region = String(db.region_of_node(gs.current_node))
			towns += 1
			has += 1 if TR.shop_list().any(func(e): return e["id"] == "food_buckwheat") else 0
	check(has > 0, "5일장은 고을마다 달라 일부에서만 메밀을 판다 (%d/%d)" % [has, towns])
	var raw := FileAccess.get_file_as_string("res://data/19_classes_knowledge.json") + FileAccess.get_file_as_string("res://data/13_companions.json")
	check(not ("설득 성공률" in raw) and "설득 피로" in raw, "설득 설명이 실제 규칙(피로·신분)과 같다")
	_finished += 1
