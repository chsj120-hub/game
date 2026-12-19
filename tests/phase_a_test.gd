extends SceneTree
## Phase A 통합 검증 테스트:
## 1) 식재료(+18)·약재(+12)·재료/소모품(+46)·장비(+48)·행장(+7)·요리(+12)·탕약(+8)·적 드랍 28종·가격·스킬
## 2) 재료 계통(멧돼지 고기 등 상위 육류 대체) + 요리/탕약 품질 가산(★상급/특급/극상)
## 3) 기본 상점템 제작 지원 + craft_trait 수식어/부가효과(『날카로운』 등) + 스탯 반영
## 4) 대장간 장비 개량(+1~+3) + 세이브/로드 보존
## 5) 전투 전술 소모품(쇠마름쇠·비격진천뢰·연막통) & 여정 소모품 & 권역 산지 상점

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_A] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var assets = root.get_node("/root/Assets")
	var CS = load("res://scripts/systems/CraftingSystem.gd")
	var SS = load("res://scripts/systems/SurvivalSystem.gd")
	var TS = load("res://scripts/systems/TradeSystem.gd")
	var ENG = load("res://scripts/battle/CTBEngine.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("cls_eosa")

	# 1. 확장 수량 · 누락 가격 · 적 드랍 · 당나귀 스킬 · 폴백 아이콘 검증
	check(db.table("04_food_staples.json", "foods").size() >= 38, "식재료 38종 이상 (%d)" % db.table("04_food_staples.json", "foods").size())
	check(db.table("10_herbs.json", "herbs").size() >= 31, "약재 31종 이상 (%d)" % db.table("10_herbs.json", "herbs").size())
	check(db.table("05_materials.json", "materials").size() >= 74, "제작재료·소모품 74종 이상 (%d)" % db.table("05_materials.json", "materials").size())
	check(db.table("02_equipment.json", "items").size() >= 218, "장비 218종 이상 (%d)" % db.table("02_equipment.json", "items").size())
	check(db.table("06_life_gear.json", "life_gear").size() >= 369, "행장(답사록 포함) 369종 이상 (%d)" % db.table("06_life_gear.json", "life_gear").size())
	check(db.table("11_food_recipes.json", "recipes").size() >= 40, "요리 레시피 40종 이상 (%d)" % db.table("11_food_recipes.json", "recipes").size())
	check(db.table("09_herbal_recipes.json", "recipes").size() >= 21, "탕약 레시피 21종 이상 (%d)" % db.table("09_herbal_recipes.json", "recipes").size())

	var no_price := 0
	for r in db.table("11_food_recipes.json", "recipes") + db.table("09_herbal_recipes.json", "recipes"):
		if int(r.get("price", 0)) <= 0:
			no_price += 1
	check(no_price == 0, "모든 요리·탕약 가격(price>0) 완비 (누락 %d)" % no_price)

	var empty_drops := 0
	for e in db.table("12_enemies.json", "enemies"):
		if e.get("drops", []).is_empty():
			empty_drops += 1
	check(empty_drops == 0, "몬스터 28종 전원 드랍 테이블 배정 (누락 %d)" % empty_drops)

	var cap_before: float = gs.carry_capacity()
	gs.add_item("mt_donkey", 1)
	gs.equip("mt_donkey", "mount")
	check(gs.carry_capacity() >= cap_before + 35.0, "당나귀 짐 나르기 스킬(field_carry +15) + 적재(20) 합산 (%.0f -> %.0f)" % [cap_before, gs.carry_capacity()])

	check(assets.item_icon("eq_w3_jochong") != null and assets.item_icon("item_caltrops") != null and assets.item_icon("food_potato") != null, "신규 아이템 icon_item 폴백 아이콘 정상 로드")

	# 2. 멧돼지 고기 하위 대체 + 요리 품질 가산
	main._new_game("cls_eosa")
	gs.substitute_mode = "auto"
	gs.add_item("bk_food_jumak", 1)
	gs.add_item("food_rice_mal", 1)
	gs.add_item("mat_jang", 1)
	gs.add_item("food_boar", 1)
	var guk_card := {}
	for c in CS.known_recipes():
		if String(c["id"]) == "fr_gukbap":
			guk_card = c
	check(not guk_card.is_empty() and CS.check(guk_card) == "", "멧돼지 고기(T3)로 장터 국밥 육류 대체 조리 가능")
	CS.craft(guk_card)
	var q_val := float(gs.item_quality.get("fr_gukbap", 0.0))
	check(q_val >= 0.30 and "★특급" in gs.item_display_name("fr_gukbap"), "상위 재료 투입으로 특급 품질(+30%%) 부여 (%s)" % gs.item_display_name("fr_gukbap"))
	gs.satiety = 10.0
	gs.hp = 50.0
	SS.eat("fr_gukbap")
	check(gs.satiety > 70.0 and gs.hp > 63.0, "품질 보너스(+30%%)가 포만(%.1f)과 체력 회복(%.1f)에 실제 가산" % [gs.satiety, gs.hp])

	# 3. 기본 상점템 제작 지원 + craft_trait 수식어(날카로운 무쇠 장창)
	main._new_game("cls_eosa")
	gs.rank = 3
	gs.add_item("bk_mar_hwando", 1)
	gs.add_item("bk_mar_spear", 1)
	var mok_found := false
	var spear_card := {}
	for c in CS.known_recipes():
		if String(c["id"]) == "eq_w1_mokgeom":
			mok_found = true
		elif String(c["id"]) == "eq_w2_iron_spear":
			spear_card = c
	check(mok_found, "기본 상점 장비(박달 목검)도 제작 레시피 지원")
	gs.add_item("mat_iron", 4)
	gs.add_item("mat_birch", 2)  # 박달나무 -> 날카로운(crit +0.03)
	CS.craft(spear_card, 1.0)
	var spear_id := ""
	for k in gs.inventory.keys():
		if String(k).begins_with("eq_w2_iron_spear#"):
			spear_id = String(k)
	check(spear_id != "" and String(gs.item_mods.get(spear_id, {}).get("prefix", "")) == "날카로운", "박달나무 투입 제작 시 개체 번호 장비('%s')에 '날카로운' 특성 부여" % spear_id)
	gs.equip(spear_id, "weapon")
	var st_spear: Dictionary = gs.hero_combat_stats()
	check(float(st_spear["crit"]) >= 0.08, "수식어 회심(+0.03)이 전투 스탯에 합산 (crit=%.3f)" % float(st_spear["crit"]))

	# 4. 대장간 장비 개량(+1~+3) + 세이브/로드 보존
	var atk_before := float(st_spear["atk"])
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"  # 본편 시작 도시가 직업별로 바뀌어, 한양 기준 검사는 한양으로 이동해 확인
	check(CS.max_upgrade_here() == 1, "초기 한양 대장간 개량 상한 +1강")
	gs.town_dev[gs.current_node] = 4
	check(CS.max_upgrade_here() >= 3, "도시 발전도 상승 후 상위 개량(+%d강) 해금" % CS.max_upgrade_here())
	gs.add_money(500)
	gs.add_item("mat_iron", 5)
	var uerr: String = CS.upgrade_equipment(spear_id)
	check(uerr == "" and int(gs.item_upgrades.get(spear_id, 0)) == 1, "장비 +1강 개량 성공")
	check(float(gs.hero_combat_stats()["atk"]) > atk_before, "장비 개량 후 공격력 실제 상승 (%.1f -> %.1f)" % [atk_before, float(gs.hero_combat_stats()["atk"])])
	var saved_json := JSON.stringify(gs.serialize_state())
	var parsed = JSON.parse_string(saved_json)
	main._new_game("cls_merchant")
	gs.deserialize_state(parsed)
	check(int(gs.item_upgrades.get(spear_id, 0)) == 1 and String(gs.item_mods.get(spear_id, {}).get("prefix", "")) == "날카로운" and gs.count(spear_id) == 1, "세이브/로드 후 개체 장비 item_upgrades · item_mods 보존")

	# 5. 전투 전술 소모품 & 여정 소모품
	main._new_game("cls_eosa")
	gs.add_item("item_caltrops", 1)
	gs.add_item("item_smoke_bomb", 1)
	gs.add_item("item_horse_feed", 1)
	gs.add_item("item_caravan_pack", 1)
	gs.add_item("item_scent_pouch", 1)
	gs.mount_stamina = 30.0
	CS.use_consumable("item_horse_feed")
	check(gs.mount_stamina >= 75.0, "콩 여물 사용 시 탈것 기력 +45 회복 (%.0f)" % gs.mount_stamina)
	gs.satiety = 10.0
	gs.fatigue = 50.0
	CS.use_consumable("item_caravan_pack")
	check(gs.satiety >= 90.0 and gs.fatigue <= 30.0, "행단 보급 꾸러미 사용 시 포만/피로 동시 회복")
	CS.use_consumable("item_scent_pouch")
	check(gs.field_statuses.has("BUFF_SCENT_WARD"), "구충 향낭 사용 시 BUFF_SCENT_WARD 활성화")

	var eng = ENG.new()
	eng.setup(gs.party_combat_stats(), [["en_bandit", "en_wolf"]], gs.inventory, 42)
	var foe0 = eng.enemies[0]
	var foe_hp0: float = foe0.hp
	foe0.gauge = 500.0
	eng.use_item(eng.allies[0], "item_caltrops", foe0, false)
	check(foe0.hp < foe_hp0 and foe0.gauge < 500.0, "쇠마름쇠 전투 사용 시 적 피해 및 행동 게이지 지연")
	eng.use_item(eng.allies[0], "item_smoke_bomb", eng.allies[0], false)
	check(eng.state == ENG.State.FLED, "연막통 사용 시 비보스 전투 즉시 안전 도주")

	# 6. 권역 산지 상점 & 기본 소모품 진열 확인
	gs.current_node = "ND_17_CITY_JEJUMOKJEJUEUPSEONG"
	gs.current_region = "MAP_17"
	var jeju_ids := []
	for s in TS.shop_list():
		jeju_ids.append(String(s["id"]))
	check("mat_basalt" in jeju_ids and "item_caltrops" in jeju_ids, "제주 상점에 산지 재료(현무암) 및 기본 전술 소모품 진열")

	print("[PHASE_A] FAIL=", fail)
	quit(1 if fail else 0)
