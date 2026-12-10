class_name CraftModalBuilder
extends RefCounted
## 제작 · 상위 재료 대체 · 대장간 개량 UI 빌더 (Main.gd 에서 분리).

const SUB_MODE_KO := {"off": "끔(정확한 재료만)", "confirm": "확인(2등급 이상 높은 재료는 묻기)", "auto": "자동"}
const KIND_KO := {"food": "요리", "medicine": "탕약", "forge": "단조", "mojak": "모작", "material": "재료", "tool": "행장", "capture": "포획구", "specialty": "특산", "daily_custom": "세시", "unpack": "풀기", "repair": "수선", "etc": "기타"}


static func open_craft(main) -> void:
	var e := [
		{"text": "비전서 %d권 등록 — 비전서 없이는 제작 불가. [모작]은 대장간에서 단조 · [세시] 채집품은 즉시 제작. 공 지식 재료 −%d%%" % [GameState.owned_books().size(), int(-GameState.life_effect("gong", "craft_material") * 100)]},
		{"text": "상위 재료 대체: " + String(SUB_MODE_KO.get(GameState.substitute_mode, GameState.substitute_mode)), "hint": "눌러서 전환", "cb": func(): cycle_sub_mode(main), "keep": true},
	]
	for card in CraftingSystem.known_recipes():
		var err := CraftingSystem.check(card)
		var c: Dictionary = card
		e.append({"text": "[%s] %s" % [String(KIND_KO.get(String(c["kind"]), c["kind"])), c["name"]],
			"hint": err if err != "" else CraftingSystem.materials_text(c.get("materials", [])),
			"disabled": err != "", "cb": func(): craft_item(main, c)})
	main.open_menu("제작", e)


static func cycle_sub_mode(main) -> void:
	var order := ["confirm", "auto", "off"]
	GameState.substitute_mode = order[(order.find(GameState.substitute_mode) + 1) % order.size()]
	open_craft(main)


static func craft_item(main, card: Dictionary) -> void:
	var plan := GameState.material_plan(card.get("materials", []), 1.0 if card["kind"] == "unpack" else CraftingSystem.material_mult())
	if CraftingSystem.check(card) == "" and GameState.needs_substitute_confirm(plan):
		var e := [{"text": "%s — 상위 등급 재료가 대신 쓰입니다." % card["name"]}]
		for su in plan["subs"]:
			e.append({"text": "   %s ×%d → %s 대신 (+%d등급)" % [DataDB.display_name(String(su["used"])), int(su["qty"]), su["need"], int(su["gap"])]})
		e.append({"text": "그대로 제작", "cb": func(): main._craft_go(card)})
		e.append({"text": "취소", "cb": func(): open_craft(main), "keep": true})
		main.open_menu("상위 재료 대체 확인", e)
		main.menu.show()
		return
	main._craft_go(card)


static func open_upgrade(main) -> void:
	var gs := GameState
	var e := [{"text": "보유·장착 장비 개량 (현재 고을 상한 +%d강 · 내 신분 Rank %d)" % [CraftingSystem.max_upgrade_here(), gs.rank]}]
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
	main.open_menu("대장간 · 장비 개량", e)


static func _append_upgrade_entry(main, e: Array, item_id: String) -> void:
	var c := CraftingSystem.upgrade_cost(item_id)
	var err := String(c.get("err", ""))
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
