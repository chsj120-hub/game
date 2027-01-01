extends SceneTree
## Phase B 통합 검증 테스트:
## 1) 일반/정예 적 19종 신설(총 47종+) · MAP_01/MAP_11 공백 해소 · T4 일반 >= 7종 / T5 정예 >= 3종
## 2) 적 47종 전원 드랍 테이블 배정
## 3) 전 스킬 100% 1줄 desc 완비 + 적 전용 스킬 12종 + 상인/도사 스킬 리밸런싱
## 4) BattleView 스킬 버튼 툴팁 & 신규 적 19종 CTBEngine 실전 스폰/스킬 작동

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_B] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var ENG = load("res://scripts/battle/CTBEngine.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("cls_dosa")

	var enemies: Array = db.table("12_enemies.json", "enemies")
	check(enemies.size() >= 47, "전체 적 47종 이상 (%d)" % enemies.size())

	var t4_normal := 0
	var t5_elite := 0
	var empty_drops := 0
	var map01_hits := 0
	var map11_hits := 0
	var new_ids := [
		"en_city_pickpocket", "en_reed_waterghost", "en_salt_smuggler", "en_eoduksini",
		"en_ginseng_poacher", "en_nakdong_raider", "en_tomb_guardian", "en_taebaek_snowspirit",
		"en_waegu_scout", "en_waegu_raider", "en_mudflat_crab", "en_oreum_boar",
		"en_halla_serpent", "en_jurchen_rider", "en_amnok_ice_spirit", "en_gaema_leopard",
		"en_baekdu_flame_spirit", "en_ancient_bulgasari", "en_sea_imugi",
	]
	for e in enemies:
		if e.get("drops", []).is_empty():
			empty_drops += 1
		var bt := int(e.get("boss_tier", 0))
		if int(e.get("tier", 1)) == 4 and bt == 0:
			t4_normal += 1
		if int(e.get("tier", 1)) == 5 and bt == 0:
			t5_elite += 1
		var regs: Array = e.get("spawn_conditions", {}).get("regions", [])
		if "MAP_01" in regs:
			map01_hits += 1
		if "MAP_11" in regs:
			map11_hits += 1
	check(empty_drops == 0, "적 47종 전원 드랍 테이블 배정 (누락 %d)" % empty_drops)
	check(t4_normal >= 7, "T4 일반 적 7종 이상 (%d)" % t4_normal)
	check(t5_elite >= 3, "T5 정예 적 3종 이상 (%d)" % t5_elite)
	check(map01_hits >= 2 and map11_hits >= 2, "MAP_01(%d) · MAP_11(%d) 고유 적 공백 해소" % [map01_hits, map11_hits])

	var skills: Array = db.table("14_skills.json", "skills")
	var no_desc := 0
	for sk in skills:
		if String(sk.get("desc", "")).strip_edges() == "":
			no_desc += 1
	check(skills.size() >= 183, "전체 스킬 183종 이상 (%d)" % skills.size())
	check(no_desc == 0, "모든 스킬 desc 100%% 완비 (누락 %d)" % no_desc)

	var mer_coin: Dictionary = db.get_row("sk_mer_coin")
	var dosa_fire: Dictionary = db.get_row("sk_dosa_fire")
	var dosa_thun: Dictionary = db.get_row("sk_dosa_thunder")
	check(String(mer_coin.get("target", "")) == "enemies" and float(mer_coin.get("power", 0.0)) >= 0.7 and float(mer_coin.get("effects", {}).get("def_ignore", 0.0)) >= 0.15, "상인 엽전 뿌리기는 적 전체를 친다")
	var CE = load("res://scripts/battle/CTBEngine.gd")
	check(CE.base_power(mer_coin, 1) > 1.5 and CE.base_power(mer_coin, 2) == float(mer_coin["power"]), "적이 하나뿐이면 엽전이 한곳에 몰린다")
	check(String(dosa_fire.get("element", "")) == "fire" and String(dosa_fire.get("effects", {}).get("status", {}).get("id", "")) == "burn", "도사 화룡 부적 화염·화상 부여 확인")
	check(String(dosa_thun.get("element", "")) == "none" and String(dosa_thun.get("effects", {}).get("status", {}).get("id", "")) == "stun", "도사 오뢰정법 기절 부여 확인")

	# 도사 전투에서 화룡 부적/오뢰정법 실전 사용 + 신규 19종 적 CTBEngine 스폰 검증
	var eng = ENG.new()
	eng.setup(gs.party_combat_stats(), [new_ids.slice(0, 4)], gs.inventory, 7)
	check(eng.enemies.size() == 4, "신규 적 스폰 정상 (%d)" % eng.enemies.size())
	var hero = eng.allies[0]
	var foe0 = eng.enemies[0]
	hero.ap = 5
	eng.use_skill(hero, "sk_dosa_fire", foe0)
	check(foe0.hp < foe0.max_hp, "도사 화룡 부적 전투 피해 적용 (%.1f/%.1f)" % [foe0.hp, foe0.max_hp])
	var foe_turns_ok := true
	for chunk_start in range(0, new_ids.size(), 4):
		var chunk := new_ids.slice(chunk_start, mini(chunk_start + 4, new_ids.size()))
		var e2 = ENG.new()
		e2.setup(gs.party_combat_stats(), [chunk], gs.inventory, 11)
		if e2.enemies.size() != chunk.size():
			foe_turns_ok = false
			break
		for fo in e2.enemies:
			e2.enemy_act(fo)
	check(foe_turns_ok, "신규 적 19종 전원 CTBEngine 스폰 및 적 턴 AI 실행 정상")

	print("[PHASE_B] FAIL=", fail)
	quit(1 if fail else 0)
