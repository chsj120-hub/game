extends SceneTree
## 새 조합(비전서 없는 제작) · 다량 제작 · 칸 종류 검사 검증.

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[CRAFT_COMBO] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var CS = load("res://scripts/systems/CraftingSystem.gd")
	var INV = load("res://scripts/systems/Inventory.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("cls_eosa")
	gs.rank = 5

	# 칸 종류 검사
	check(not INV.fits_slot("cap_bul_1", "weapon") and not INV.fits_slot("cap_bul_1", "acc1"), "포획 도구는 어느 칸에도 맞지 않음")
	check(INV.fits_slot("mt_donkey", "mount") and not INV.fits_slot("mt_donkey", "weapon"), "탈것은 탈것 칸만")

	# 어설픈 음식 조합 → 알 수 없는 음식
	for id in ["food_hare", "food_honey", "food_barley_mal", "food_jeotgal", "food_pheasant"]:
		gs.add_item(id, 3)
	var r1: Dictionary = CS.try_combo("jumak", ["food_hare", "food_honey", "food_barley_mal", "food_jeotgal", "food_pheasant"])
	check(bool(r1.get("ok", false)) and String(r1.get("result", "")) == "unknown", "맞지 않는 음식 조합은 알 수 없는 음식 (%s)" % String(r1.get("result", "")))
	check(gs.count(CS.UNKNOWN_FOOD) == 1, "알 수 없는 음식 1개 생김")
	check(gs.count("food_hare") == 2, "넣은 재료는 1개씩 사라짐")

	# 아는 조합: 계속 시도하면 언젠가 성공하고 제작법이 등록된다
	var got := false
	for t in 25:
		gs.add_item("food_barley_mal", 2)
		gs.add_item("food_chestnut", 2)
		var r2: Dictionary = CS.try_combo("jumak", ["food_barley_mal", "food_chestnut"])
		if String(r2.get("result", "")) == "success":
			got = true
			break
		if String(r2.get("result", "")) == "known":
			break
	var reg := false
	for k in gs.flags.keys():
		if String(k).begins_with("recipe:"):
			reg = true
	check(got and reg, "새 조합 성공 시 제작법이 등록됨")

	# 장비 쪽 어설픈 조합은 만들어지지 않는다
	gs.add_item("mat_iron", 3)
	gs.add_item("mat_wood", 3)
	var before: int = gs.count(CS.UNKNOWN_FOOD)
	var r3: Dictionary = CS.try_combo("forge", ["mat_iron", "mat_wood"])
	check(String(r3.get("result", "")) in ["lost", "success"], "장비 조합은 알 수 없는 음식이 되지 않음 (%s)" % String(r3.get("result", "")))
	check(gs.count(CS.UNKNOWN_FOOD) == before, "대장간 조합이 음식을 만들지 않음")

	# 다량 제작
	var card: Dictionary = CS._free_card(root.get_node("/root/DataDB").get_row("fr_t1_bam_juk"))
	gs.add_item("food_barley_mal", 5)
	gs.add_item("food_chestnut", 5)
	check(CS.max_batch(card) >= 3, "다량 제작 상한 계산 (%d)" % CS.max_batch(card))
	var out_id := String(card["output"])
	var had: int = gs.count(out_id)
	var made: int = CS.craft_many(card, 3)
	check(made == 3 and gs.count(out_id) >= had + 3, "음식 3개를 한 번에 제작")

	# 장비 개체 번호 · 강화 · 재제작
	var DB = root.get_node("/root/DataDB")
	var forge_node := ""
	for n in DB.nodes():
		if DB.node_has(String(n["id"]), "forge"):
			forge_node = String(n["id"])
			break
	gs.current_node = forge_node
	gs.town_dev[forge_node] = 5
	gs.add_money(5000)
	gs.inventory.erase("eq_w1_mokgeom")
	gs.equipped.erase("weapon")
	gs.add_item("eq_w1_mokgeom", 2)
	gs.equip("eq_w1_mokgeom", "weapon")
	var i1: String = CS.to_instance("eq_w1_mokgeom")
	var i2: String = CS.to_instance("eq_w1_mokgeom")
	check("#" in i1 and i1 != i2 and gs.count(i1) == 1 and gs.count("eq_w1_mokgeom") == 0, "같은 장비도 개체마다 다른 번호 (%s, %s)" % [i1, i2])
	check(DB.get_row(i1).get("name", "") == DB.display_name("eq_w1_mokgeom"), "개체 id 도 원본 이름·자료로 읽힘")
	check(String(gs.equipped.get("weapon", "")) in [i1, i2], "장착 중이던 칸이 개체로 이어짐 (%s)" % String(gs.equipped.get("weapon", "")))
	gs.add_item("mat_iron", 20)
	gs.add_item("mat_steel", 20)
	check(CS.upgrade_equipment(i1) == "" and int(gs.item_upgrades.get(i1, 0)) == 1 and int(gs.item_upgrades.get(i2, 0)) == 0, "강화는 그 개체에만 붙음")
	var pm: Array = []
	for k in DB.by_id.keys():
		if DB.by_id[k].get("craft_trait", {}).has("prefix"):
			pm.append(String(k))
			break
	check(not pm.is_empty(), "접두 재료 존재")
	gs.add_item(String(pm[0]), 1)
	var rerr: String = CS.reforge_equipment(i1, String(pm[0]))
	check(rerr == "" and String(gs.item_mods.get(i1, {}).get("prefix", "")) != "" and int(gs.item_upgrades.get(i1, 0)) == 1, "재제작은 접두를 바꾸고 강화는 유지 (%s)" % rerr)
	check(String(gs.item_mods.get(i2, {}).get("prefix", "")) == "", "다른 개체는 영향 없음")
	var snap = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.deserialize_state(snap)
	check(gs.count(i1) == 1 and int(gs.item_upgrades.get(i1, 0)) == 1 and gs.item_serial >= 2, "세이브/로드 후 개체 번호·강화 유지")

	print("[CRAFT_COMBO] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
