class_name CraftModalBuilder
extends RefCounted
## 제작 · 상위 재료 대체 · 대장간 개량 UI 빌더 (Main.gd 에서 분리).



## place 를 주면 그곳 제작으로 열고, 비우면 마지막으로 연 곳에서 다시 연다
static func open_craft(main, place: String = "") -> void:
	var first_tip := ""
	if place != "":
		main.craft_place = place
		if place != "camp" and not GameState.flags.has("tip_craft"):
			GameState.flags["tip_craft"] = true
			first_tip = "※ 제작은 주막·대장간·공방·약방 같은 시설이나 야영에서 하며, 그곳에서 만들 수 있는 것만 보입니다. 처음 만드는 것은 [새 조합]에서 재료를 직접 골라 시도하고, 성공하면 제작법이 도감에 등록됩니다. 배운 제작법은 [≡ 메뉴 → 제작법]에서 볼 수 있습니다."
			GameState.note(first_tip)
	main._close_all_modals()
	main.grid_modal.craft_place = main.craft_place
	main.grid_modal.craft_tip = first_tip
	main.grid_modal.open_craft(func(c: Dictionary):
		main.grid_modal.close()
		craft_item(main, c)
		if not c.has("minigame") and not main.menu.visible:
			open_craft(main))


static func craft_item(main, card: Dictionary) -> void:
	var plan := GameState.material_plan(card.get("materials", []), 1.0 if card["kind"] == "unpack" else CraftingSystem.material_mult())
	if CraftingSystem.check(card) == "" and GameState.needs_substitute_confirm(plan):
		var e := [{"text": "%s — 상위 등급 재료가 대신 쓰입니다." % card["name"]}]
		for su in plan["subs"]:
			e.append({"text": "   %s ×%d → %s 대신 (+%d등급)" % [DataDB.display_name(String(su["used"])), int(su["qty"]), su["need"], int(su["gap"])]})
		e.append({"text": "그대로 제작", "cb": func(): main._craft_go(card)})
		e.append({"text": "취소", "cb": func(): open_craft(main)})
		main.open_menu("상위 재료 대체 확인", e)
		main.menu.show()
		return
	main._craft_go(card)


## [≡ 메뉴 → 제작법]: 등록된 제작법 보기(여기서는 만들지 않음)
static func open_recipes(main) -> void:
	var e := [{"text": "등록된 제작법입니다. 만들기는 제작 시설이나 야영에서 합니다."}]
	for c in CraftingSystem.known_recipes():
		if c["kind"] == "unpack":
			continue
		e.append({"text": String(c["name"]), "hint": "%s · %s" % [CraftingSystem.place_text(c), CraftingSystem.materials_text(c.get("materials", []))], "disabled": true})
	if e.size() == 1:
		e.append({"text": "아직 등록된 제작법이 없습니다."})
	main.open_menu("제작법", e)
	main.menu.show()


static func open_upgrade(main) -> void:
	var gs := GameState
	var e := [{"text": "보유·장착 장비 강화 (현재 고을 상한 +%d강 · 내 신분 Rank %d)" % [CraftingSystem.max_upgrade_here(), gs.rank]}]
	var shown := {}
	for slot in ["weapon", "armor", "shoes", "acc1", "acc2", "acc3"]:
		var eid := String(gs.equipped.get(slot, ""))
		if eid != "" and not shown.has(eid):
			shown[eid] = true
			_append_upgrade_entry(main, e, eid)
	for id in gs.inventory.keys():
		var sid := String(id)
		if shown.has(sid):
			continue
		if DataDB.sheet_of(sid) == "02_equipment.json:items" and String(DataDB.get_row(sid).get("slot", "")) in ["weapon", "armor", "shoes", "accessory"]:
			shown[sid] = true
			_append_upgrade_entry(main, e, sid)
	main.open_menu("대장간 · 장비 강화·재제작", e)


static func open_reforge(main, item_id: String) -> void:
	var gs := GameState
	var e := [{"text": "「%s」 재제작 — 넣는 재료의 접두·능력치로 바뀝니다. 강화 단계는 그대로입니다." % gs.item_display_name(item_id)}]
	var mats := CraftingSystem.reforge_materials()
	if mats.is_empty():
		e.append({"text": "접두 특성이 있는 재료가 없습니다.", "disabled": true})
	for mid in mats:
		var c := CraftingSystem.reforge_cost(item_id, String(mid))
		var tr: Dictionary = DataDB.get_row(String(mid)).get("craft_trait", {})
		var st := PackedStringArray()
		for k in tr.get("stats", {}).keys():
			st.append("%s +%s" % [GridInventoryModal.STAT_KO.get(String(k), String(k)), str(tr["stats"][k])])
		e.append({
			"text": "『%s』 ← %s ×%d" % [String(tr["prefix"]), DataDB.display_name(String(mid)), gs.count(String(mid))],
			"hint": "%d냥 · %s" % [int(c.get("money", 0)), ", ".join(st)],
			"disabled": String(c.get("err", "")) != "" or gs.money < int(c.get("money", 0)),
			"cb": func():
				CraftingSystem.reforge_equipment(item_id, String(mid))
				open_upgrade(main),
			"keep": true,
		})
	main.open_menu("대장간 · 재제작", e)


static func _append_upgrade_entry(main, e: Array, item_id: String) -> void:
	var c := CraftingSystem.upgrade_cost(item_id)
	var err := String(c.get("err", ""))
	if CraftingSystem.reforge_here():
		e.append({
			"text": "재제작 · %s" % GameState.item_display_name(item_id),
			"hint": "접두·능력치를 재료 1개로 바꿈 (강화 단계 유지)",
			"cb": func(): open_reforge(main, item_id),
			"keep": true,
		})
	if err != "":
		e.append({"text": GameState.item_display_name(item_id), "hint": err, "disabled": true})
		return
	var mats_t := CraftingSystem.materials_text(c["materials"])
	var can_pay := GameState.money >= int(c["money"]) and GameState.has_materials(c["materials"], CraftingSystem.material_mult())
	e.append({
		"text": "%s → +%d강" % [GameState.item_display_name(item_id), int(c["next_lv"])],
		"hint": "%d냥 · %s" % [int(c["money"]), mats_t],
		"disabled": not can_pay,
		"cb": func():
			CraftingSystem.upgrade_equipment(item_id)
			open_upgrade(main),
		"keep": true,
	})
