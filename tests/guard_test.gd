extends SceneTree
## [방어]: 다음 자기 차례까지 받는 피해가 줄고, 그 뒤에는 풀린다. 이미 움직인 턴에는 쓸 수 없고 적은 쓰지 않는다

var fail := 0


func check(ok: bool, what: String) -> void:
	print("[GUARD] ", "✓ " if ok else "✗ ", what)
	if not ok:
		fail += 1


func _initialize() -> void:
	_run.call_deferred()


func _open(sd: int):
	var e = load("res://scripts/battle/CTBEngine.gd").new()
	e.setup(root.get_node("/root/GameState").party_combat_stats(), [["en_bandit"]], {}, sd)
	e.enemies[0].atk_mult = 5.0  # 반올림에 묻히지 않게 세게 때린다
	e.allies[0].max_hp = 9999.0
	e.allies[0].hp = 9999.0
	return e


func _run() -> void:
	await process_frame
	var bal = root.get_node("/root/Balance")
	root.get_node("/root/GameState").new_game("cls_eosa")
	var ok_half := true
	for sd in 40:
		var a = _open(sd)
		var b = _open(sd)
		b.defend(b.allies[0])
		for e in [a, b]:
			e.use_skill(e.enemies[0], "basic", e.allies[0])
		var plain: float = 9999.0 - a.allies[0].hp
		ok_half = ok_half and 9999.0 - b.allies[0].hp == maxf(1.0, floorf(plain * bal.guard_mult())) and plain > 5.0
	check(ok_half and bal.guard_mult() < 1.0, "방어 중에는 같은 공격의 피해가 정한 만큼 준다(40번)")

	var g = _open(1)
	var h = g.allies[0]
	var ap0: int = h.ap
	g.defend(h)
	check(h.guarding and h.ap == ap0 and h.ward_label() == "방어 중", "방어: 행동력은 그대로, 이름표가 보인다")
	g.use_skill(g.enemies[0], "basic", h)
	check(h.guarding, "한 대 맞아도 다음 차례까지 이어진다")
	h.gauge = 1000.0
	g.enemies[0].gauge = 0.0
	check(g.begin_next_turn() == h and not h.guarding, "다음 내 차례가 오면 풀린다")

	g = _open(2)
	h = g.allies[0]
	g.use_skill(h, "basic", g.enemies[0])
	check(not g.can_defend(h), "움직인 턴에는 방어를 고를 수 없다")
	g.defend(h)
	check(not h.guarding, "움직인 턴에 부르면 턴만 끝난다")

	var foe = g.enemies[0]
	foe.ap = 0
	foe.pattern = []
	foe.skills = []
	g.enemy_act(foe)
	check(not foe.guarding, "행동력이 없는 적은 쉬기만 한다")

	print("[GUARD] ", "PASS" if fail == 0 else "FAIL %d" % fail)
	quit(1 if fail else 0)
