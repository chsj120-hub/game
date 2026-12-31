class_name Inventory
extends RefCounted
## 소지품·재료·무게 (GameState 에서 분리).


static func has_item(id: String, qty: int = 1) -> bool:
	return id != "" and GameState.count(id) >= qty


## quality: 새로 들어오는 것의 품질(보통 0). 이미 가진 것과 수량으로 평균 낸다 — 품질을 섞는 일은 여기서만 한다
static func add_item(id: String, qty: int = 1, quality: float = 0.0) -> void:
	if qty <= 0:
		return
	var had := GameState.count(id)
	GameState.inventory[id] = had + qty
	var q := (float(GameState.item_quality.get(id, 0.0)) * had + quality * qty) / float(had + qty)
	if q > 0.0:
		GameState.item_quality[id] = q
	else:
		GameState.item_quality.erase(id)
	if GameState._perishable(id):  # 가중 평균 신선도
		GameState.freshness[id] = (float(GameState.freshness.get(id, 100.0)) * had + 100.0 * qty) / float(had + qty)
	if had == 0 and SeaSystem.is_boat(id):
		SeaSystem.on_gain(id)
	if DataDB.get_row(id).has("real_name"):
		GameState.codex_add(DataDB.base_id(id), "물산")
	GameState.stats_changed.emit()


## 장비 개체 만들기: 원본 id 에 번호를 붙여("eq_x#3") 배낭에 1개 넣고 그 id 를 돌려준다.
static func mint_instance(base: String) -> String:
	GameState.item_serial += 1
	var iid := "%s#%d" % [DataDB.base_id(base), GameState.item_serial]
	add_item(iid, 1)
	return iid


static func is_gear(id: String) -> bool:
	return String(DataDB.get_row(id).get("slot", "")) in ["weapon", "armor", "shoes", "accessory"] and DataDB.sheet_of(id) == "02_equipment.json:items"


static func remove_item(id: String, qty: int = 1) -> bool:
	if qty < 0 or GameState.count(id) < qty:
		return false
	if qty == 0:
		return true
	GameState.inventory[id] = GameState.count(id) - qty
	if GameState.inventory[id] <= 0:
		GameState.inventory.erase(id)
		if "#" in id:  # 개체 장비가 없어지면 그 강화·접두 기록도 지운다
			GameState.item_mods.erase(id)
			GameState.item_upgrades.erase(id)
		GameState.freshness.erase(id)
		GameState.item_quality.erase(id)
		if GameState.item_mods.get(id, {}).has("food_buff"):
			GameState.item_mods.erase(id)  # 귀한 재료 음식·약제 효과는 그 재고와 함께 사라진다
		GameState.unequip_if_depleted(id)
	GameState.stats_changed.emit()
	return true


## 같은 종류로 치는 수: 장비는 번호 붙은 개체("eq_x#3")까지 센다. 이야기·의뢰가 물건 종류를 물을 때 쓴다
## (개체 하나를 콕 집을 때는 count/has_item)
static func count_matching(id: String) -> int:
	if id == "" or not is_gear(id):
		return GameState.count(id)
	var base := DataDB.base_id(id)
	var n := 0
	for k in GameState.inventory.keys():
		if DataDB.base_id(String(k)) == base:
			n += GameState.count(String(k))
	return n


## 종류로 셈해 덜어 낸다: 차고 있지 않은 것, 강화하지 않은 것부터
static func remove_matching(id: String, qty: int = 1) -> bool:
	if not is_gear(id):
		return remove_item(id, qty)
	if count_matching(id) < qty:
		return false
	var base := DataDB.base_id(id)
	var worn := GameState.equipped.values()
	var units := []  # [찬 것인가, 강화, 번호 있는가, id] 한 개씩
	for k in GameState.inventory.keys():
		var sid := String(k)
		if DataDB.base_id(sid) != base:
			continue
		var n := GameState.count(sid)
		for i in n:
			units.append([1 if sid in worn and i == n - 1 else 0, int(GameState.item_upgrades.get(sid, 0)), 1 if "#" in sid else 0, sid])
	units.sort_custom(func(a, b): return a.slice(0, 3) < b.slice(0, 3))
	for i in qty:
		remove_item(String(units[i][3]), 1)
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
	var sig := hash([GameState.inventory, GameState.equipped, GameState.life_gear, GameState.trade_cargo, SideSystems.haul_weight()])
	var hit = GameState._memo_get("cw", sig)
	if hit != null:
		return float(hit)
	var w := GameState._carry_weight_calc()
	GameState._memo_put("cw", sig, w)
	return w


static func _carry_weight_calc() -> float:
	var w := SideSystems.haul_weight()  # 장터 게시판에서 맡은 위탁 운송 짐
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
			GameState.freshness.erase(id)
			remove_item(String(id), GameState.count(id))  # 품질·귀한 재료 효과 기록도 함께 비운다


static func owned_books() -> Array:
	var out := []
	for id in GameState.inventory.keys():
		var sh := DataDB.sheet_of(id)
		if sh == "15_recipe_books.json:books" or sh == "03_specialties.json:specialty_recipes":
			out.append(id)
	for k in GameState.flags.keys():  # 사서 읽어 익힌(서책을 소모해 등록한) 제작법
		var ks := String(k)
		if ks.begins_with("learned_book:") and not (ks.substr(13) in out):
			out.append(ks.substr(13))
	return out


static func book_learned(id: String) -> bool:
	return GameState.flags.has("learned_book:" + id)


## 서책을 읽어 제작법을 익힌다: 서책은 소모되고 제작법이 등록된다
static func learn_book(id: String) -> void:
	var gs := GameState
	if gs.count(id) > 0:
		gs.remove_item(id, 1)
	gs.flags["learned_book:" + id] = true
	var n := int(DataDB.get_row(id).get("unlocks", []).size())
	gs.note("【제작법 습득】 「%s」을(를) 읽고 익혔습니다.%s" % [DataDB.display_name(id), (" (제작법 %d종)" % n) if n > 0 else ""])


static func can_equip(id: String, slot: String = "") -> String:
	var gs := GameState
	var row := DataDB.get_row(id)
	if row.is_empty():
		return "알 수 없는 아이템"
	if not gs.has_item(id):
		return "보유하지 않음"
	if slot != "" and not fits_slot(id, slot):
		return "이 칸에는 낄 수 없는 종류"
	if SeaSystem.is_boat(id):
		return "배는 나루에 매어 둡니다 — 나루터의 [뱃길 선택]에서 몰고 나갑니다"
	var is_heirloom := id.begins_with("legacy_") or bool(row.get("is_heirloom", false))
	var need := int(row.get("min_rank", row.get("acquire", {}).get("min_rank", 1)))
	if not is_heirloom and DataDB.sheet_of(id) == "02_equipment.json:items" and int(row.get("tier", 1)) >= 4:
		need = maxi(need, int(row.get("tier", 1)) - 1)
	if gs.rank < need:
		return "신분 Rank %d 이상 필요" % need
	var cr: Array = row.get("class_restriction", [])
	if not cr.is_empty() and not (gs.class_id in cr) and not ("ng_cross_relics" in gs.ng_perks) and not id.begins_with("legacy_"):
		return "%s 전용" % "/".join(PackedStringArray(cr.map(func(c): return DataDB.display_name(String(c)))))
	var rk: Dictionary = row.get("req_knowledge", {})
	for k in rk.keys():
		if int(gs.party_knowledge().get(k, 0)) < int(rk[k]):
			return "지식 %s %d 필요" % [k, int(rk[k])]
	return ""


## 아이템 종류가 그 칸에 맞는지(장신구·서책은 장신구 3칸 공용). 소모품·포획 도구는 어느 칸에도 맞지 않는다.
static func fits_slot(id: String, slot: String) -> bool:
	if DataDB.sheet_of(id) == "07_mounts.json:mounts":
		return slot == "mount"
	var s := String(DataDB.get_row(id).get("slot", ""))
	if s in ["accessory", "book"]:
		return slot in GameState.ACC_SLOTS
	return s != "" and s == slot


static func slot_for(id: String) -> String:
	var row := DataDB.get_row(id)
	if DataDB.sheet_of(id) == "07_mounts.json:mounts":
		return "mount"
	var s := String(row.get("slot", ""))
	if s in ["accessory", "book"]:
		for a in GameState.ACC_SLOTS:
			if String(GameState.equipped.get(a, "")) == "":
				return a
		return "acc1"
	return s


static func equip(id: String, slot: String = "") -> bool:
	var gs := GameState
	if slot == "":
		slot = slot_for(id)
	var err := can_equip(id, slot)
	if err == "" and not (slot in gs.EQUIP_SLOTS or slot in gs.LIFE_SLOTS):
		err = "장착 불가 아이템"
	if err != "":
		gs.note("장착 실패: " + err)
		return false
	for s in gs.equipped.keys():
		if gs.equipped[s] == id:
			gs.equipped.erase(s)
	if slot in gs.EQUIP_SLOTS:
		gs.equipped[slot] = id
	else:
		gs.life_gear[slot] = id
		if not gs.gear_durability.has(id):
			gs.gear_durability[id] = int(DataDB.get_row(id).get("durability", 999))
	gs.note("%s 장착" % DataDB.display_name(id))
	gs._auto_slot_gear_actives()
	gs.hp = minf(gs.hp, gs.hp_max())
	gs.stats_changed.emit()
	return true


static func companion_carry() -> float:
	var gs := GameState
	var t := 0.0
	for cid in gs.party:
		var row := DataDB.get_row(String(cid))
		if gs.companions.get(cid, {}).get("captured", false):
			t += float(row.get("capture_profile", {}).get("companion_bonuses", {}).get("carry", 0))
		else:
			t += float(row.get("carry_bonus", 0))
		if gs.awakened_companions.has(String(cid)):
			t += float(row.get("signature_bonus", {}).get("carry_bonus", 0.0))
	return t
