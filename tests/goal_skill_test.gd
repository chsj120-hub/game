extends SceneTree
## 할 일 줄 · 기술 갈아 끼우기 · 설명 글: 세 주인공 모두 시작하자마자 할 일이 보이고, 기술을 자리별로 바꿀 수 있고, 빠진 설명이 없는지
var fails := 0


func check(ok: bool, what: String) -> void:
	print("[%s] %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	# 자동 로드가 켜진 뒤에 읽어야 해서 이름 대신 경로로 부른다
	var Goal = load("res://scripts/ui/GoalStrip.gd")
	var Help = load("res://scripts/ui/HelpText.gd")
	var Skill = load("res://scripts/ui/modals/InventorySkill.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	root.get_node("/root/Settings").data["tutorial"] = false
	for a in [["cls_merchant", "sc_jeju_mandeok", "제주"], ["cls_eosa", "sc_main_eosa", "수원"], ["cls_dosa", "sc_main_dosa", "경주"]]:
		main._new_game(a[0], a[1])
		main.opening_seq.hide()
		var g: Dictionary = Goal.current()
		check(a[2] in String(g.get("text", "")), "%s: 할 일 줄에 갈 곳이 나온다 (%s)" % [a[0], g.get("text", "")])
		check(Help.innate(a[0]) != "", "%s: 타고난 솜씨 설명" % a[0])
		check(range(1, 6).all(func(r): return ResourceLoader.exists(main.dash.rank_badge(a[0], r))), "%s: 다섯 단계 신분 배지 그림" % a[0])
		main.journal_modal.open_journal(String(g.get("key", "")))
		check(String(main.journal_modal._entries()[0]["key"]) == String(g.get("key", "")), "%s: 퀘스트 창 맨 위가 본편" % a[0])
		main.journal_modal.close()
	check(Goal._josa("수원화성(으)로") == "수원화성으로" and Goal._josa("경주부(으)로") == "경주부로" and Goal._josa("서울(으)로") == "서울로", "조사")
	# 기술 바꾸기
	gs.learn_skill("sk_mer_coin")
	var before: Array = gs.equipped_active_skills.duplicate()
	check(before.size() == 3 and not "sk_mer_coin" in before, "배운 기술은 빈자리가 없으면 대기")
	Skill.put("a1", "sk_mer_coin")
	check(gs.equipped_active_skills == [before[0], "sk_mer_coin", before[2]], "2번 자리만 갈아 끼운다")
	Skill.put("a0", "sk_mer_coin")
	check(gs.equipped_active_skills == ["sk_mer_coin", before[0], before[2]], "이미 끼운 기술은 자리를 맞바꾼다")
	main.grid_modal.open_skills()
	for s in ["basic", "class", "a0", "a2", "p0", "p2", "f:pas_sa"]:
		main.grid_modal._select_skill_slot(s)
		check(main.grid_modal.detail.get_child_count() > 1, "기술 화면 %s 설명" % s)
	main.grid_modal._switch("equip")
	for k in Help.STAT_NAME:
		main.grid_modal._select_stat(k)
		check(Help.stat(k, gs.hero_combat_stats()).length() > 20, "능력치 설명 %s" % k)
	for k in gs.KNOWLEDGE_KEYS:
		check(Help.know_tip(k) != "", "지식 설명 %s" % k)
	for p in db.classes_doc.get("four_passives", []):
		check(Help.FOUR.has(String(p["id"])), "특기 설명 %s" % p["id"])
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
