extends SceneTree
## 자동 전투 · 배속: 다음 싸움으로 이어짐, 우두머리·바닥난 체력에서 멈춤, 직접 하기, 빠르기 되돌림, 카드의 예상 피해

var main: Control
var gs
var bt
var fail := false
var _finished := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[AUTO] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _open(waves: Array, scale := 0.05) -> void:
	main._begin_battle({"id": "test_auto", "name": "자동 전투 시험", "waves": waves, "enemy_scale": scale}, "")


func _until(cond: Callable, sec := 12.0) -> bool:
	var till := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < till:
		if cond.call():
			return true
		await process_frame
	return false


func _my_turn() -> bool:
	return bt.current != null and bt.current.side == "ally" and not bt._busy and not bt._cutin_busy and bt.bar.get_child_count() > 0


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var st = root.get_node("/root/Settings")
	st.data["tutorial"] = false
	st.data["battle_speed"] = 4
	bt = main.battle
	load("res://scripts/systems/NewGameSetup.gd").new_game("cls_merchant")
	gs.rng.seed = 7

	_open([["en_wolf"]], 1.0)
	check(await _until(_my_turn) and not bt.auto_mode and Engine.time_scale == 1.0 and not bt.speed_btn.visible, "처음에는 직접 싸우고 빠르기도 그대로다")
	var h = bt.current
	var foe = bt.engine.enemies[0]
	var sid := String(load("res://scripts/battle/BattleCommands.gd").split_skills(bt)["basic"])
	h.crit = 0.0
	var rs: int = bt.engine.rng.state
	var est: int = bt.engine.estimate(h, sid, foe)
	check(bt.engine.rng.state == rs and h.crit == 0.0, "예상 피해를 재도 난수와 능력치는 그대로다")
	var hp: float = foe.hp
	bt.engine.use_skill(h, sid, foe)
	check(est > 0 and absf((hp - foe.hp) - est) <= 1.0, "카드의 예상 피해가 실제와 맞다 (예상 %d, 실제 %d)" % [est, int(hp - foe.hp)])
	foe.ward = {"type": "immune", "kinds": ["physical", "magic"]}
	foe.ward_turns = 3
	check(bt.engine.estimate(h, sid, foe) == 0 and bt.engine.estimate(h, "sk_jt_debate", foe) > 0, "보호막에 막히면 0, 보호막을 푸는 기술은 그대로 센다")
	main._on_battle_finished("fled", {})
	await process_frame

	_open([["en_wolf"], ["en_wolf"]])
	await _until(_my_turn)
	bt.auto_btn.pressed.emit()
	check(bt.auto_mode and bt.auto_btn.text == "직접 하기" and bt.speed_btn.visible and Engine.time_scale == 4.0, "켜면 단추가 [직접 하기]로 바뀌고 4배로 돈다")
	check(await _until(func(): return not main.in_battle), "웨이브와 결과를 스스로 넘기고 길로 돌아온다")
	check(Engine.time_scale == 1.0, "싸움이 끝나면 빠르기가 되돌아온다")

	st.data["battle_speed"] = 0
	_open([["en_wolf"]])
	check(bt.auto_mode and bt.quick(), "다음 싸움도 자동으로 이어진다([바로])")
	check(await _until(func(): return not main.in_battle), "[바로]로도 끝까지 간다")

	gs.hp = gs.hp_max()  # 앞 싸움에서 체력이 25% 아래로 떨어졌으면 첫 웨이브에서 '체력' 때문에 먼저 멈춘다
	_open([["en_wolf"], ["en_dokkaebi_king" if not root.get_node("/root/DataDB").get_row("en_dokkaebi_king").is_empty() else _boss()]], 0.05)
	bt.engine.allies[0].max_hp *= 20.0  # 우두머리가 먼저 움직여 한 번에 쓰러뜨리면 차례를 볼 수 없다
	bt.engine.allies[0].hp = bt.engine.allies[0].max_hp
	check(await _until(func(): return bt.engine.wave_index == 1 and _my_turn()), "우두머리 웨이브에서 차례를 돌려준다 (웨이브 %d · 체력 %d%% · %s)" % [bt.engine.wave_index, int(bt.engine.allies[0].hp_ratio() * 100), bt.info_label.text])
	check(not bt.auto_mode and bt.auto_on and Engine.time_scale == 1.0 and bt.auto_btn.text == "자동 전투", "우두머리 앞에서만 멈추고 켜 둔 것은 남는다")
	bt.auto_btn.pressed.emit()
	check(bt.auto_mode, "다시 누르면 우두머리도 자동으로 싸운다")
	# 약한 새 주인공이라 이기기도, 지기도, 체력이 바닥나 멈추기도 한다. 어느 쪽이든 멎어 있지만 않으면 된다
	check(await _until(func(): return not main.in_battle or bt.engine.is_over() or not bt.auto_mode), "우두머리 싸움이 멎지 않는다 (끝 %s · 체력 %d%%)" % [bt.engine.is_over(), int(bt.engine.allies[0].hp_ratio() * 100)])
	if main.in_battle:
		main._on_battle_finished("fled", {})
		await process_frame

	bt.auto_on = true
	st.data["battle_speed"] = 1
	_open([["en_wolf"]], 1.0)
	bt.engine.allies[0].hp = bt.engine.allies[0].max_hp * 0.2
	check(await _until(_my_turn) and not bt.auto_mode and "체력" in bt.info_label.text, "체력이 바닥나면 멈추고 까닭을 적는다")
	bt.auto_btn.pressed.emit()
	bt.auto_btn.pressed.emit()
	check(not bt.auto_mode and not bt.auto_on, "[직접 하기]를 누르면 꺼진다")
	main._on_battle_finished("fled", {})
	await process_frame
	_open([["en_wolf"]], 1.0)
	check(not bt.auto_mode, "끈 뒤에는 다음 싸움도 직접 한다")
	_finished = true
	check(_finished, "모든 항목이 끝까지 돌았다")
	print("[AUTO] ", "실패 있음" if fail else "모두 통과")
	quit(1 if fail else 0)


func _boss() -> String:
	for e in root.get_node("/root/DataDB").table("12_enemies.json", "enemies"):
		if int(e.get("boss_tier", 0)) > 0:
			return String(e["id"])
	return ""
