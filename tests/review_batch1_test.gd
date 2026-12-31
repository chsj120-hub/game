extends SceneTree
## 코드 리뷰 1차 묶음(2026-12-31) 회귀 시험: 영상 뒤 대화 · 기증 명성 · 웨이브 넘김 · 닫기 단추 · 발견 창 단축키 · 안내 화살표
## · 불러오기 뒤 화면 상태 · 장비 번호(#N) · 정비 중 물품 · 자동 전투 치유/방어막 · 시험 표시 · 시작 화면 정리
## 실행(임시 APPDATA 권장): godot --headless --path . -s tests/review_batch1_test.gd

const EQ := "eq_w1_birch_fan"
var main: Control
var gs
var db
var inv
var NG
var DEPOT
var QS
var ENG
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[REVIEW1] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func frames(n := 3) -> void:
	for i in n:
		await process_frame


func key(code: int) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		root.push_input(ev)
	await frames()


func town(fac: String) -> String:
	for n in db.nodes():
		if db.node_has(String(n["id"]), fac) and not bool(n.get("hidden", false)):
			return String(n["id"])
	return ""


func fresh() -> void:
	main._new_game("cls_merchant", "sc_jeju_mandeok")
	main.opening_seq.hide()
	await frames()
	quiet()
	await frames()
	gs.current_node = town("jumak")
	gs.inside_node = true
	await frames()
	quiet()


func quiet() -> void:
	gs.dialogue_queue.clear()
	gs.reveal_queue.clear()
	if main.dlg != null:
		main.dlg.queue_free()
		main.dlg = null


func _run() -> void:
	await frames(5)
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	inv = load("res://scripts/systems/Inventory.gd")
	NG = load("res://scripts/systems/NewGamePlusSystem.gd")
	DEPOT = load("res://scripts/systems/HomesteadDepot.gd")
	QS = load("res://scripts/systems/QuickStart.gd")
	ENG = load("res://scripts/battle/CTBEngine.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	await _quick_flag()
	await fresh()
	await _dialogue_after_clip()
	await _reveal_keys()
	await _close_button()
	await _pointer()
	await _load_in_inn()
	await _title_cleanup()
	await fresh()
	_donation()
	_serials()
	_depot()
	_waves()
	_auto()
	await _battle_view()
	quit(1 if fail else 0)


# ---------------------------------------------------------------- 화면
func _quick_flag() -> void:  # P1-8 (회차 기록이 없는 상태에서)
	main._title_screen()
	main._quick_start("", "ng")
	check(not QS.on(), "시험 회차 기록이 없으면 시험 표시가 남지 않는다")
	QS.set_on(true)
	main._close_menu()
	check(not QS.on(), "시작 화면에서 고르기를 닫으면 시험 표시가 풀린다")
	# 시험 회차 기록이 있을 때: 특전 고르기 → 주인공 고르기 → 출발까지 시험 저장을 벗어나지 않는다
	var SS = load("res://scripts/systems/SaveSystem.gd")
	QS.set_on(true)
	NG.save_meta({"cycles_cleared": 1, "legacy_points": 99})
	main._quick_start("", "ng")
	var kept: bool = QS.on() and main.menu.visible
	var perk := _button_with(main.menu, "[□]")
	kept = kept and perk != null
	if perk != null:
		perk.pressed.emit()
		await frames()
	kept = kept and QS.on() and _button_with(main.menu, "[✔ 선택]") != null
	for t in ["주인공 선택 후", "★ "]:
		var b := _button_with(main.menu, t)
		kept = kept and b != null and QS.on()
		if b != null:
			b.pressed.emit()
			await frames()
	check(kept and QS.on() and not main.title_active and gs.ng_cycle >= 2 and SS.save_path() == SS.QUICK_PATH, "시험 다음 회차는 고르는 내내 시험 저장을 쓴다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(NG.QUICK_META_PATH))
	main._title_screen()


func _dialogue_after_clip() -> void:  # P0-1
	main.intro_view.show()
	gs.request_dialogue({"title": "시험", "lines": [{"who": "hero", "text": "영상 뒤에 이어지는 말"}]})
	await frames()
	var held: bool = main.dlg == null
	main.intro_view.close()
	await frames(4)
	check(held and main.dlg != null, "영상이 도는 동안 미룬 대화가 영상이 끝나면 저절로 열린다")
	quiet()
	main.opening_seq.show()
	gs.request_dialogue({"title": "시험", "lines": [{"who": "hero", "text": "여는 장면 뒤"}]})
	await frames()
	held = main.dlg == null
	main.opening_seq.hide()
	await frames(4)
	check(held and main.dlg != null, "여는 장면이 끝나면 미룬 대화가 열린다")
	quiet()
	await frames()


func _reveal_keys() -> void:  # P1-2
	var DR = load("res://scripts/ui/modals/DiscoveryReveal.gd")
	main._close_menu()
	DR.show_reveal(main, "시험", "발견", null, ["줄"])
	await frames()
	await key(KEY_M)
	check(DR.open_in(main) and not main.map_modal.visible, "발견 창이 떠 있는 동안 M 은 뒤에서 지도를 열지 않는다")
	gs.credits_due = "ending"
	await frames()
	check(gs.credits_due == "ending", "발견 창이 떠 있는 동안 크레딧이 시작되지 않는다")
	gs.credits_due = ""
	main.open_menu("시험", [{"text": "줄"}])
	await key(KEY_ESCAPE)
	check(not DR.open_in(main) and main.menu.visible, "ESC 는 맨 앞의 발견 창만 닫는다")
	main._close_menu()
	quiet()
	await key(KEY_M)
	check(main.map_modal.visible, "창이 닫힌 뒤에는 M 이 지도를 연다")
	main.map_modal.close()


func _find_button(n: Node, text: String) -> Button:
	if n is Button and n.text == text:
		return n
	for c in n.get_children():
		var r := _find_button(c, text)
		if r != null:
			return r
	return null


func _button_with(n: Node, text: String) -> Button:
	if n is Button and text in n.text and not n.disabled:
		return n
	for c in n.get_children():
		var r := _button_with(c, text)
		if r != null:
			return r
	return null


func _close_button() -> void:  # P1-1
	var bad := []
	for nm in ["grid_modal", "ledger_modal", "expedition_modal", "barracks_modal", "codex_quest_modal", "journal_modal", "board_modal"]:
		var m = main.get(nm)
		m.show()
		main.fac_state = main.FacState.ACTION
		var b := _find_button(m, "닫기 ✕")
		if b == null:
			bad.append(nm + " 단추 없음")
			continue
		b.pressed.emit()
		await frames(1)
		if m.visible or main.fac_state != main.FacState.CLOSED:
			bad.append(nm)
	check(bad.is_empty(), "넓은 창 7개의 [닫기 ✕]가 시설 선택까지 푼다 %s" % [bad])


func _pointer() -> void:  # P1-3
	var p = load("res://scripts/ui/TutorialPointer.gd").new()
	p.host = main
	main._close_menu()
	var under := Button.new()
	main.overlay.add_child(under)
	under.size = Vector2(80, 40)
	main.journal_modal.show()
	await frames()
	under.position = Vector2(1000, 300)  # 판 아래
	var a: bool = p._covered(under)
	under.position = Vector2(100, 300)  # 판 밖(왼쪽 시설 목록 자리)
	var b: bool = p._covered(under)
	main.journal_modal.hide()
	check(a and not b, "안내 화살표: 넓은 창의 판이 덮은 단추만 가려진 것으로 본다")
	main.open_menu("시험", [{"text": "안쪽 단추", "cb": func(): pass}])
	await frames()
	under.position = main.menu.get_global_rect().get_center() - under.size / 2
	var inner := _find_button(main.menu, "안쪽 단추")
	check(p._covered(under) and (inner == null or not p._covered(inner)), "안내 화살표: 범용 메뉴 밑의 단추는 가려졌고 메뉴 안 단추는 아니다")
	main._close_menu()
	under.queue_free()
	p.free()


func _load_in_inn() -> void:  # P1-4
	check(gs.save_game(), "저장")
	var money: int = gs.money
	gs.money = money + 777
	main.tut_folded = "옛 안내"
	main.map_modal.open()
	main.fac_state = main.FacState.ACTION
	gs.reveal_queue.append({"kind": "plain", "kicker": "옛", "title": "옛"})
	main._facility_action("jumak", "load")
	check(gs.money == money and main.fac_state == main.FacState.CLOSED and main.tut_folded == "" and gs.reveal_queue.is_empty() and not main.map_modal.visible,
		"주막에서 불러오면 앞 여정의 화면 상태가 남지 않는다")
	await frames()
	quiet()


func _title_cleanup() -> void:  # P1-4
	var DR = load("res://scripts/ui/modals/DiscoveryReveal.gd")
	gs.request_dialogue({"title": "옛", "lines": [{"who": "hero", "text": "옛 대화"}]})
	await frames(4)
	DR.show_reveal(main, "옛", "옛", null, [])
	main._title_screen()
	await frames(4)
	check(main.title_active and main.dlg == null and gs.dialogue_queue.is_empty() and not DR.open_in(main), "시작 화면으로 가면 옛 대화와 발견 창이 사라진다")
	main.title_active = false
	main.in_battle = true
	main._open_settings(false)
	var b := _find_button(main.menu, "시작 화면으로")
	check(b != null and b.disabled, "싸우는 중에는 설정에서 시작 화면으로 나갈 수 없다")
	main.in_battle = false
	main._close_menu()


# ---------------------------------------------------------------- 수치·물건
func _donation() -> void:  # P0-2
	gs.current_node = town("gwana")
	var her: Dictionary = {}
	for h in db.table("01_heritage.json", "heritage"):
		if int(h.get("tier", 1)) == 3 and String(h.get("reward", "")) != "":
			her = h
			break
	var got := {}
	var notes := []
	gs.log_message.connect(func(t): notes.append(t))
	var HS = load("res://scripts/systems/HeritageSystem.gd")
	var bal = root.get_node("/root/Balance")
	for cls in ["cls_merchant", "cls_eosa"]:
		for yu in [1, 5]:
			gs.class_id = cls
			gs.party = []
			for k in gs.knowledge.keys():
				gs.knowledge[k] = 1
			gs.knowledge["yu"] = yu
			gs.rank = 3
			gs.reputation = 0
			gs.heritage_state[her["id"]] = "pending"
			gs.inventory[String(her["reward"])] = 1
			gs.rng.seed = 5
			var cp := float(gs.class_passive().get("gwana_rep_mult", 1.0))
			var bt := float(gs.buff_totals().get("gwana_rep_mult", 1.0))
			got[cls + str(yu)] = [cp, bt]
			# 실제 기증을 같은 난수로 미리 셈한 값과 맞춘다(안내 문구의 명성, 소명 보상은 따로 붙으므로 뺀다)
			var v := int(bal.heritage_reward(her, "donate", "gwana", 3, gs.party_knowledge(), gs.rng) * cp * bt)
			if db.node_has_archetype(gs.current_node, "palace"):
				v = int(round(v * 1.5))
			v += int(gs.flags.get("her_disc:" + String(her["id"]), 0))
			var want := int(round(v * (1.0 + float(gs.buff_totals().get("reputation_gain", 0.0)))))
			gs.rng.seed = 5
			notes.clear()
			var err: String = HS.resolve(String(her["id"]), "donate")
			check(err == "" and notes.any(func(t): return "(+%d)" % want in t), "관아 기증 명성 %s 유%d: +%d (×%.3f) %s" % [cls, yu, want, cp * bt, err])
	check(got["cls_merchant1"] == [1.0, 1.0], "아무 특기도 없으면 관아 기증 명성은 그대로 %s" % [got["cls_merchant1"]])
	check(is_equal_approx(got["cls_eosa1"][0], 1.15) and is_equal_approx(got["cls_merchant5"][1], 1.1), "마패 1.15배 · 경세제민 1.1배 %s" % [got])


	# 신고된 경우: '관아통' 동료(직능 base 0.1)와 함께일 때. 배율은 자료의 숫자로 따로 셈한다
	var CS = load("res://scripts/systems/CompanionSystem.gd")
	for yu in [1, 5]:
		gs.new_game("cls_merchant")
		gs.party = []
		CS.add_companion("cp_c06", false)
		var jv := float(CS.job_effects().get("gwana_rep_mult", 0.0))
		for k in gs.knowledge.keys():
			gs.knowledge[k] = yu
		var strong: bool = int(gs.party_knowledge().get("yu", 0)) >= 5
		var want_bt := (1.0 + jv) * (1.1 if strong else 1.0)
		var bt2 := float(gs.buff_totals().get("gwana_rep_mult", 1.0))
		check("cp_c06" in gs.party and jv >= 0.1 and jv < 0.6 and is_equal_approx(bt2, want_bt), "관아통 동료 유%d: ×%.3f (직능 %.2f, 경세제민 %s)" % [yu, bt2, jv, strong])
		gs.current_node = town("gwana")
		gs.rank = 3
		gs.heritage_state[her["id"]] = "pending"
		gs.inventory[String(her["reward"])] = 1
		gs.rng.seed = 5
		var v2 := int(bal.heritage_reward(her, "donate", "gwana", 3, gs.party_knowledge(), gs.rng) * want_bt)
		if db.node_has_archetype(gs.current_node, "palace"):
			v2 = int(round(v2 * 1.5))
		var want2 := int(round(v2 * (1.0 + float(gs.buff_totals().get("reputation_gain", 0.0)))))
		gs.rng.seed = 5
		notes.clear()
		HS.resolve(String(her["id"]), "donate")
		check(notes.any(func(t): return "(+%d)" % want2 in t), "관아통과 함께 기증해도 두 배로 뛰지 않는다 (+%d)" % want2)
	# 강화해 번호가 붙은 유산을 기증하면 그 물건이 빠진다
	var eqh: Dictionary = {}
	for h in db.table("01_heritage.json", "heritage"):
		if inv.is_gear(String(h.get("reward", ""))) and int(h.get("tier", 1)) <= 3:
			eqh = h
			break
	var iid := String(eqh["reward"]) + "#5"
	gs.heritage_state[eqh["id"]] = "pending"
	gs.inventory.erase(String(eqh["reward"]))
	gs.inventory[iid] = 1
	check(HS.resolve(String(eqh["id"]), "donate") == "" and gs.count(iid) == 0, "강화한 유산을 기증하면 물건이 손에 남지 않는다")


func _serials() -> void:  # P1-5
	gs.new_game("cls_eosa")
	gs.inventory.erase(EQ)
	gs.inventory[EQ + "#7"] = 1
	gs.item_upgrades[EQ + "#7"] = 3
	var h: Dictionary = NG.create_heirloom(EQ + "#7")
	check(String(h.get("id", "")) == "legacy_" + EQ and String(h["legacy_origin"]) == EQ, "강화한 장비로 만든 가보의 id 에는 번호가 없다 (%s)" % h.get("id", ""))
	check(float(h["stats"].values()[0]) >= float(db.get_row(EQ)["stats"].values()[0]), "가보 능력치에 강화가 담긴다")
	gs.legacy_items[String(h["id"])] = h
	check(db.has(String(h["id"]) + "#9") and db.get_row(String(h["id"]) + "#9") == h, "가보를 강화해 번호가 붙어도 능력치를 찾는다")
	var h2: Dictionary = NG.create_heirloom(String(h["id"]) + "#9")
	check(String(h2.get("id", "")) == String(h["id"]), "번호 붙은 가보를 다시 물려도 id 는 하나")
	# 종류로 세기 · 덜어 내기
	gs.inventory[EQ] = 1
	gs.inventory[EQ + "#8"] = 1
	gs.equipped["weapon"] = EQ + "#8"
	check(inv.count_matching(EQ) == 3 and gs.count(EQ) == 1, "종류로 세면 번호 붙은 장비도 든다")
	check(inv.remove_matching(EQ, 2) and gs.count(EQ) == 0 and gs.count(EQ + "#7") == 0 and gs.count(EQ + "#8") == 1, "건넬 때 차고 있지 않은 것, 강화하지 않은 것부터")
	check(not inv.remove_matching(EQ, 2) and gs.count(EQ + "#8") == 1, "모자라면 하나도 덜지 않는다")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	check(DS.check_req({"items": {EQ: 1}}) == "" and DS.check_req({"items": {EQ: 2}}) != "", "이야기 조건도 번호 붙은 장비를 알아본다")


func _depot() -> void:
	gs.new_game("cls_eosa")
	gs.inventory.clear()
	gs.stash.clear()
	gs.legacy_items = {}
	var row: Dictionary = NG.create_heirloom("eq_yu_weapon_5")
	gs.legacy_items[row["id"]] = row
	gs.inventory[String(row["id"]) + "#4"] = 1
	gs.inventory[EQ + "#2"] = 1
	gs.inventory[EQ + "#3"] = 1
	var meta := {}
	DEPOT.store_from_run(meta, EQ + "#3")
	check(meta["depot"].keys().size() == 2 and int(meta["depot"][EQ]["qty"]) == 1 and meta["depot"].has(row["id"]), "창고에는 원본 id 로 들어가고 가보로 고른 하나는 빠진다 %s" % [meta["depot"].keys()])
	NG.save_meta(meta)
	gs.legacy_items = {}
	check(DEPOT.fee_of(String(row["id"])) == 100 + 150 * int(row["tier"]) and int(row["tier"]) == 5, "가보 택배비는 창고 기록의 등급으로 (%d냥)" % DEPOT.fee_of(String(row["id"])))
	check(DEPOT.name_of(String(row["id"])) == String(row["name"]), "창고 목록에 가보 이름이 나온다")
	gs.home_node = gs.current_node
	gs.outpost_lv = 1
	gs.inside_node = true
	gs.money = 5000
	var err: String = DEPOT.order(String(row["id"]))
	check(err == "" and gs.money == 5000 - 850 and int(gs.flags["parcels"][0]["due"]) == gs.day() + 7, "마지막 하나를 부쳐도 비용·날짜가 5등급 그대로 (%s)" % err)
	gs.flags["parcels"][0]["due"] = gs.day()
	check(DEPOT.collect() == 1 and gs.count(String(row["id"])) == 1 and int(db.get_row(String(row["id"]))["tier"]) == 5, "받은 가보의 능력치가 살아 있다")


# ---------------------------------------------------------------- 전투
func _open(waves: Array, items := {}):
	var e = ENG.new()
	e.setup(gs.party_combat_stats(), waves, items, 3)
	return e


func _waves() -> void:  # P0-3
	gs.new_game("cls_eosa")
	var e = _open([["en_bandit"], ["en_bandit"]])
	var h = e.allies[0]
	check(h.first_turn, "첫 웨이브는 첫 차례 행동력을 더 주지 않는다")
	h.first_turn = false
	h.ap = 1
	h.guarding = true
	h.pending_gauge = 300.0
	e.state = ENG.State.INTERMISSION
	e.next_wave()
	check(not h.first_turn and not h.guarding and h.pending_gauge == 0.0 and h.ap == 1, "둘째 웨이브: 행동력은 이월하고 방어 자세·남은 게이지는 지운다")
	var c = e.begin_next_turn()
	var guard := 0
	while c != null and c.side != "ally" and guard < 20:
		e._finish(c)
		c = e.begin_next_turn()
		guard += 1
	check(c == h and h.ap == mini(h.ap_max, 1 + h.ap_regen), "둘째 웨이브 첫 차례에 행동력이 찬다 (%d)" % h.ap)


func _auto() -> void:  # P1-7
	gs.new_game("cls_eosa")
	var sid := ""
	for s in db.table("14_skills.json", "skills"):
		var fx: Dictionary = s.get("effects", {})
		if fx.has("party_heal_pct") and not fx.has("heal_pct") and String(s.get("target", "")) in ["self", "allies", "ally"] and int(s.get("ap_cost", 1)) <= 4:
			sid = String(s["id"])
			break
	check(sid != "", "일행 치유 기술을 찾았다 (%s)" % sid)
	var e = _open([["en_bandit", "en_wolf"]])
	var h = e.allies[0]
	h.ap = 8
	h.skills = ["basic", sid]
	h.hp = h.max_hp * 0.4
	if e.can_use(h, sid):
		check(String(e.choose(h).get("id", "")) == sid, "자동 전투가 다쳤을 때 일행 치유를 쓴다")
	else:
		check(false, "일행 치유 기술을 쓸 수 없는 상태")
	h.hp = h.max_hp
	h.skills = ["basic"]
	h.joint_skills = {}
	e.enemies[0].hp = 1.0
	e.enemies[0].ward = {"type": "immune", "kinds": ["physical"]}
	e.enemies[0].ward_turns = 3
	var pick: Dictionary = e.choose(h)
	check(pick.get("target") == e.enemies[1], "통하지 않는 적 대신 때릴 수 있는 적을 친다")
	e.enemies[1].ward = {"type": "immune", "kinds": ["physical"]}
	e.enemies[1].ward_turns = 3
	check(e.choose(h).is_empty(), "모두 막혀 있으면 헛손질하지 않고 방어한다")


func _battle_view() -> void:  # P0-3 · P1-6
	var BC = load("res://scripts/battle/BattleCommands.gd")
	var usable := func(id): return BC.rest_usable(db.get_row(id))
	check(not usable.call("item_smoke_bomb") and not usable.call("item_bigyeok") and not usable.call("item_salt_pouch") and usable.call("hr_sipjeon"), "정비 중에는 약·음식만, 연막·폭약은 싸움에서만")
	gs.add_item("hr_sipjeon", 2)
	gs.add_item("item_smoke_bomb", 1)
	gs.add_item("item_bigyeok", 1)
	main._begin_battle({"id": "encounter", "name": "시험", "waves": [["en_bandit"], ["en_bandit"]]}, "")
	await frames()
	var v = main.battle_view if main.get("battle_view") != null else main.get("battle")
	if v == null or v.engine == null:
		check(false, "전투 화면을 찾지 못했다")
		return
	var all: Array = BC.battle_items(v)
	var rest: Array = BC.battle_items(v, true)
	check("item_smoke_bomb" in all and "item_bigyeok" in all and not ("item_smoke_bomb" in rest) and not ("item_bigyeok" in rest) and "hr_sipjeon" in rest, "정비 물품 목록에서 공격·연막이 빠진다")
	var h = v.engine.allies[0]
	v.current = h
	v._busy = true  # 화면의 자동 진행을 잠시 막고 한 수만 본다
	h.cooldowns = {"시험": 3}
	for f in v.engine.enemies:
		f.hp = 0.0
	v.engine._check_end()
	var left: int = v.engine.hero_turns
	v._continue_turn()
	check(v.engine.state == ENG.State.INTERMISSION and v.engine.hero_turns == left + 1 and int(h.cooldowns.get("시험", 0)) == 2, "웨이브를 끝낸 차례도 재사용 대기가 줄어든다 %s" % [h.cooldowns])
	var smoke: int = int(v.engine.items["item_smoke_bomb"])
	v._use_item("item_smoke_bomb", true)
	check(int(v.engine.items["item_smoke_bomb"]) == smoke and v.engine.state == ENG.State.INTERMISSION, "정비 중 연막은 소모되지도 달아나지도 않는다")
	await frames()
