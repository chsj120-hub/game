class_name Inventory
extends RefCounted
## 소지품·재료·무게 (GameState 에서 분리).


static func has_item(id: String, qty: int = 1) -> bool:
	return id != "" and GameState.count(id) >= qty


static func add_item(id: String, qty: int = 1) -> void:
	if qty <= 0:
		return
	var had := GameState.count(id)
	GameState.inventory[id] = had + qty
	if GameState._perishable(id):  # 가중 평균 신선도
		GameState.freshness[id] = (float(GameState.freshness.get(id, 100.0)) * had + 100.0 * qty) / float(had + qty)
	if DataDB.get_row(id).has("real_name"):
		GameState.codex_add(id, "물산")
	GameState.stats_changed.emit()


static func remove_item(id: String, qty: int = 1) -> bool:
	if GameState.count(id) < qty:
		return false
	GameState.inventory[id] = GameState.count(id) - qty
	if GameState.inventory[id] <= 0:
		GameState.inventory.erase(id)
		GameState.freshness.erase(id)
		GameState.item_quality.erase(id)
		if GameState.item_mods.get(id, {}).has("food_buff"):
			GameState.item_mods.erase(id)  # 귀한 재료 음식·약제 효과는 그 재고와 함께 사라진다
		GameState.unequip_if_depleted(id)
	GameState.stats_changed.emit()
	return true


static func item_display_name(id: String) -> String:
	var base := DataDB.display_name(id)
	var prefix := String(GameState.item_mods.get(id, {}).get("prefix", ""))
	var out := (prefix + " " + base) if prefix != "" else base
	var upg := int(GameState.item_upgrades.get(id, 0))
	if upg > 0:
		out += " +%d" % upg
	var q := float(GameState.item_quality.get(id, 0.0))
	if q >= 0.45:
		out += " ★극상"
	elif q >= 0.30:
		out += " ★특급"
	elif q >= 0.15:
		out += " ★상급"
	return out


static func unequip_if_depleted(id: String) -> void:
	if GameState.count(id) > 0:
		return
	for slot in GameState.equipped.keys():
		if String(GameState.equipped[slot]) == id:
			GameState.equipped.erase(slot)
	for slot in GameState.life_gear.keys():
		if String(GameState.life_gear[slot]) == id:
			GameState.life_gear.erase(slot)
	GameState.hp = minf(GameState.hp, GameState.hp_max())


static func material_candidates(m: Dictionary) -> Dictionary:
	return CraftingPlanner.material_candidates(m)


static func material_plan(mats: Array, mult: float = 1.0) -> Dictionary:
	return CraftingPlanner.material_plan(mats, mult)


static func needs_substitute_confirm(plan: Dictionary) -> bool:
	return CraftingPlanner.needs_substitute_confirm(plan)


static func has_materials(mats: Array, mult: float = 1.0) -> bool:
	return GameState.material_plan(mats, mult)["ok"]


static func consume_materials(mats: Array, mult: float = 1.0) -> bool:
	var plan := GameState.material_plan(mats, mult)
	if not plan["ok"]:
		return false
	for id in plan["take"].keys():
		GameState.remove_item(String(id), int(plan["take"][id]))
	return true


static func carry_weight() -> float:
	var sig := hash([GameState.inventory, GameState.equipped, GameState.life_gear, GameState.trade_cargo])
	var hit = GameState._memo_get("cw", sig)
	if hit != null:
		return float(hit)
	var w := GameState._carry_weight_calc()
	GameState._memo_put("cw", sig, w)
	return w


static func _carry_weight_calc() -> float:
	var w := 0.0
	for q in DataDB.consign_quests:  # 보부상 위탁 짐
		if String(GameState.trade_cargo.get(q["id"], "")) == "accepted":
			w += GameState.item_weight(String(q["item"])) * int(q["qty"])
	var worn := GameState.equipped.values() + GameState.life_gear.values()
	for id in GameState.inventory.keys():
		var q := GameState.count(id) - (1 if id in worn else 0)
		w += GameState.item_weight(id) * maxi(0, q)
	return w


static func carry_capacity() -> float:
	var cap := float(DataDB.overview.get("movement", {}).get("carry_base", 30.0))
	cap += float(GameState.buff_totals().get("carry_capacity", 0.0))
	cap += GameState.companion_carry()
	cap += CompanionSystem.post_bonus("carry_bonus")
	cap += float(TradeSystem.caravan_info(GameState.caravan_level).get("carry", 0))
	var m := String(GameState.equipped.get("mount", ""))
	if m != "" and GameState.mount_stamina > 0:
		var mrow := DataDB.get_row(m)
		cap += float(mrow.get("carry_capacity", 0))
		cap += float(DataDB.skill(String(mrow.get("skill", ""))).get("effects", {}).get("field_carry", 0.0))
	return cap


static func weight_ratio() -> float:
	return GameState.carry_weight() / maxf(1.0, GameState.carry_capacity())


## 노드 이동 1회: 부패성 물품 신선도 −5%(농 지식 감쇠), 0% 폐기
static func decay_freshness() -> void:
	var loss := float(DataDB.overview.get("survival", {}).get("freshness_loss_per_node", 5.0))
	loss *= 1.0 + GameState.life_effect("nong", "freshness_decay") + float(GameState.buff_totals().get("food_decay", 0.0))
	for id in GameState.freshness.keys():
		GameState.freshness[id] = float(GameState.freshness[id]) - maxf(0.5, loss)
		if float(GameState.freshness[id]) <= 0.0:
			GameState.note("%s 이(가) 상해 버렸습니다(신선도 0%%)." % DataDB.display_name(id))
			GameState.inventory.erase(id)
			GameState.freshness.erase(id)


static func owned_books() -> Array:
	var out := []
	for id in GameState.inventory.keys():
		var sh := DataDB.sheet_of(id)
		if sh == "15_recipe_books.json:books" or sh == "03_specialties.json:specialty_recipes":
			out.append(id)
	return out
