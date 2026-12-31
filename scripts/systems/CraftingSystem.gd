class_name CraftingSystem
extends RefCounted
## 제작 철칙: 전용 레시피북(비전서·조리서·의서·특산물 레시피북)이 인벤토리에 있어야 해금.
## 예외: [모작] — 해금된 단조법 + Rank + 원자재만으로 전국 어디서나 야외 단조.
## 공 지식: 재료 −3%/랭크(올림), 5랭크 '장인정신' 15% 2배 제작. 대장간 단조는 망치 미니게임(mg_forge) 품질 판정.


static func known_recipes() -> Array:
	var out := []
	var gs := GameState
	for f in DataDB.table("04_food_staples.json", "foods"):  # 섬 풀기(1섬 → 10말) — 비전서 불필요, 보유 시 표시
		if f.has("unpack") and gs.has_item(String(f["id"])):
			var to := String(f["unpack"]["to"])
			out.append({"id": "@unpack_" + String(f["id"]), "name": "섬 풀기: %s → %s ×%d" % [f["name"], DataDB.display_name(to), int(f["unpack"]["qty"])],
				"kind": "unpack", "output": to, "out_qty": int(f["unpack"]["qty"]), "materials": [{"id": f["id"], "qty": 1}],
				"book": "", "facility": "", "min_rank": 1})
	for bid in gs.owned_books():
		var book := DataDB.get_row(bid)
		if book.has("produces"):
			out.append({"id": bid, "name": String(book["name"]).replace("비전서", "제작"), "kind": "specialty",
				"output": book["produces"], "materials": book.get("materials", []), "book": bid,
				"facility": book.get("facility", "gongbang"), "min_rank": 1})
			continue
		for rid in book.get("unlocks", []):
			var rs := String(rid)
			if rs == "@capture_tools":
				for t in DataDB.table("08_capture_tools.json", "tools"):
					out.append({"id": t["id"], "name": t["name"], "kind": "capture", "output": t["id"],
						"materials": t["craft"]["materials"], "book": bid, "facility": String(t["craft"].get("facility", "")), "min_rank": int(t["tier"])})
				continue
			if rs == "@repair_life_gear":
				out.append({"id": "@repair", "name": "행장 수선", "kind": "repair", "output": "", "book": bid,
					"materials": DataDB.life_gear_repair.get("materials", []), "facility": "", "min_rank": 1})
				continue
			var r := DataDB.get_row(rs)
			if not r.is_empty():
				out.append(_card(r, bid))
	for mj in gs.mojak_unlocked:
		var m := DataDB.get_row(String(mj))
		if not m.is_empty():
			out.append({"id": m["id"], "name": m["name"], "kind": "mojak", "output": m["id"],
				"materials": m["materials"], "book": "", "facility": "forge", "min_rank": int(m["min_rank"])})
	for rcp in DataDB.docs.get("24_story.json", {}).get("daily_crafting_recipes", []):
		if typeof(rcp) != TYPE_DICTIONARY:
			continue
		var qid := String(rcp.get("quest_id", ""))
		var inputs: Array = rcp.get("inputs", [])
		var unlocked := (qid != "" and (gs.active_quests.has(qid) or qid in gs.completed_quests))
		if not unlocked:
			for inp in inputs:
				if gs.count(String(inp.get("id", ""))) > 0:
					unlocked = true
					break
		if unlocked:
			out.append({
				"id": String(rcp.get("recipe_id", "")),
				"name": String(rcp.get("craft_name", "세시 제작")),
				"kind": "daily_custom",
				"output": String(rcp.get("output_item_id", "")),
				"out_qty": maxi(1, int(rcp.get("output_qty", 1))),
				"materials": inputs,
				"book": "",
				"facility": "",
				"min_rank": 1,
			})
	var have := {}
	for c in out:
		have[String(c["id"])] = true
	for key in gs.flags.keys():  # 비전서 없이 성공해서 적어 둔 제작서
		var k := String(key)
		if k.begins_with("recipe:") and not have.has(k.substr(7)):
			var card := _free_card(DataDB.get_row(k.substr(7)))
			if not card.is_empty():
				out.append(card)
	return out


## 비전서 없이 만드는 카드(재료가 없는 물건은 빈 값)
static func _free_card(r: Dictionary) -> Dictionary:
	if r.is_empty():
		return {}
	if String(r.get("_sheet", "")) == "08_capture_tools.json:tools":
		return {"id": r["id"], "name": r["name"], "kind": "capture", "output": r["id"], "book": "",
			"materials": r.get("craft", {}).get("materials", []), "facility": String(r.get("craft", {}).get("facility", "")), "min_rank": int(r.get("tier", 1))}
	var c := _card(r, "")
	return {} if c.get("materials", []).is_empty() else c


const UNKNOWN_FOOD := "food_unknown"
const UNKNOWN_MED := "food_unknown_med"
const COMBO_SLOTS := 5
const RECIPE_SHEETS := [["11_food_recipes.json", "recipes"], ["09_herbal_recipes.json", "recipes"], ["02_equipment.json", "items"],
	["08_capture_tools.json", "tools"], ["05_materials.json", "materials"], ["06_life_gear.json", "life_gear"]]


## 등록된 제작법 id (비전서를 얻었거나, 새 조합이 성공해서 적어 둔 것)
static func registered_ids() -> Dictionary:
	var out := {}
	for c in known_recipes():
		out[String(c["id"])] = true
	return out


static func register_recipe(card: Dictionary) -> bool:
	var id := String(card.get("id", ""))
	if id == "" or id.begins_with("@"):
		return false
	var key := "recipe:" + id
	if GameState.flags.has(key):
		return false
	GameState.flags[key] = true
	return true


## 새 조합 시도에서 짐작해 볼 수 있는 제작 카드: 이곳(place)에서 만드는 것만. 화면에는 보여 주지 않는다.
static func _combo_cards(place: String) -> Array:
	var out := []
	for src in RECIPE_SHEETS:
		for row in DataDB.table(src[0], src[1]):
			var c := _free_card(DataDB.get_row(String(row.get("id", ""))))
			if not c.is_empty() and made_at(c, place):
				out.append(c)
	return out


## 고른 재료 종류(slot_ids)가 카드 재료와 얼마나 맞는지. {"matched": 맞은 칸 수, "exact": 종류가 정확히 같음}
static func _combo_match(card: Dictionary, slot_ids: Array) -> Dictionary:
	var gs := GameState
	var used := {}
	var matched := 0
	for m in card.get("materials", []):
		var cands: Array = gs.material_candidates(m)["items"]
		for sid in slot_ids:
			if not used.has(sid) and (sid in cands):
				used[sid] = true
				matched += 1
				break
	var n: int = (card.get("materials", []) as Array).size()
	return {"matched": matched, "exact": matched == n and slot_ids.size() == n}


## 새 조합 시도. 반환 {"ok": 시도가 이루어졌는가, "msg": 알림, "result": success|unknown|lost|known|short}
## ok=false 이면 아무것도 소모하지 않는다. 규칙: 레시피를 모르면 확률로 성공, 실패하면 재료가 없어진다.
## 소모품(음식·약)은 어설프게 맞추면 최하급 '알 수 없는 음식·탕약', 장비·도구는 확실하지 않으면 아예 만들어지지 않는다.
static func try_combo(place: String, slot_ids: Array) -> Dictionary:
	var gs := GameState
	var ids := []
	for s in slot_ids:
		if String(s) != "" and not (String(s) in ids) and gs.count(String(s)) > 0:
			ids.append(String(s))
	if ids.is_empty():
		return {"ok": false, "msg": "재료를 고르세요.", "result": ""}
	var known := registered_ids()
	var best := {}
	var best_score := -1.0
	for c in _combo_cards(place):
		var mt := _combo_match(c, ids)
		if int(mt["matched"]) <= 0:
			continue
		var score := float(mt["matched"]) / float(maxi(1, c["materials"].size())) + (10.0 if mt["exact"] else 0.0)
		if score > best_score:
			best_score = score
			best = c
			best["_exact"] = mt["exact"]
	if not best.is_empty() and best.get("_exact", false):
		var bid := String(best["id"])
		if known.has(bid) or gs.flags.has("recipe:" + bid):
			return {"ok": false, "msg": "이미 아는 제작법입니다. 제작법 목록에서 만드세요.", "result": "known"}
		if gs.rank < int(best.get("min_rank", 1)):
			return {"ok": false, "msg": "이 조합은 신분이 더 높아야 만들 수 있을 것 같습니다.", "result": "short"}
		if not gs.has_materials(best["materials"], material_mult()):
			return {"ok": false, "msg": "재료의 양이 모자란 듯합니다. 더 모아서 다시 시도하세요.", "result": "short"}
		var p := clampf(0.45 + 0.07 * float(gs.party_knowledge().get("gong", 0)), 0.45, 0.85)
		if gs.rng.randf() < p:
			best.erase("_exact")
			best.erase("minigame")
			best["from_combo"] = true
			var err := craft(best, 0.6)
			return {"ok": err == "", "msg": "", "result": "success" if err == "" else "lost"}
		gs.consume_materials(best["materials"], material_mult())
		gs.note("조합이 틀어졌습니다 — 재료를 모두 버렸습니다.")
		gs.advance_minutes(60)
		return {"ok": true, "msg": "", "result": "lost"}
	# 어설프게 맞았거나 전혀 안 맞는 조합: 넣은 재료를 1개씩 잃는다
	var kind := String(best.get("kind", "")) if not best.is_empty() else ""
	if kind == "":
		var food_n := 0
		var herb_n := 0
		for sid in ids:
			var sh := DataDB.sheet_of(String(sid))
			if sh == "04_food_staples.json:foods":
				food_n += 1
			elif sh == "10_herbs.json:herbs":
				herb_n += 1
		kind = "food" if food_n == ids.size() else ("medicine" if herb_n == ids.size() else "")
	var worn := gs.equipped.values() + gs.life_gear.values()
	for sid in ids:
		if not (sid in worn):
			gs.remove_item(String(sid), 1)
	gs.advance_minutes(30)
	if kind == "food" or kind == "medicine":
		var out_id := UNKNOWN_FOOD if kind == "food" else UNKNOWN_MED
		gs.add_item(out_id, 1)
		gs.note("조합이 맞지 않아 「%s」이(가) 만들어졌습니다." % DataDB.display_name(out_id))
		return {"ok": true, "msg": "", "result": "unknown"}
	gs.note("조합이 맞지 않아 넣은 재료가 못 쓰게 되었습니다.")
	return {"ok": true, "msg": "", "result": "lost"}


## 더 넣으면 성능이 오르는 재료. 필요한 몫을 빼고도 남는 것만.
## 고른 추가 재료가 이 제작에 얹어 줄 효과를 미리 한 줄씩 보여 준다(제작 때 쓰는 규칙과 같음)
static func extra_preview(card: Dictionary, extra: String) -> PackedStringArray:
	var out := PackedStringArray()
	if extra == "":
		return out
	var tr: Dictionary = DataDB.get_row(extra).get("craft_trait", {})
	var kind := String(card.get("kind", ""))
	var cat := String(DataDB.get_row(String(card.get("output", ""))).get("slot", "accessory")) if kind == "forge" else kind
	if kind == "forge" and String(tr.get("prefix", "")) != "":
		out.append("『%s』 접두어와 능력치가 붙습니다" % String(tr["prefix"]))
	var fx: Dictionary = tr.get("fx", {}).get(cat, {})
	if fx.has("element") and cat == "weapon":
		out.append("무기 속성이 「%s」으로 바뀝니다" % String(fx["element"]))
	if fx.has("active") and cat == "weapon":
		var a := DataDB.skill(String(fx["active"]))
		var ad := String(a.get("desc", ""))
		var an := String(a.get("name", fx["active"]))
		out.append("기술 「%s」 %s" % [an, ad.trim_prefix(an).strip_edges() if ad.begins_with(an) else ad])
	if fx.has("passive"):
		var p := DataDB.skill(String(fx["passive"]))
		out.append("패시브 「%s」: %s" % [String(p.get("name", fx["passive"])), String(p.get("desc", "")).trim_prefix("패시브: ")])
	if fx.has("buff"):
		out.append(String(fx.get("note", "먹을 때 전투 버프가 붙습니다")))
	return out


static func extra_candidates(card: Dictionary) -> Array:
	var kind := String(card.get("kind", ""))
	if not (kind in ["forge", "food", "medicine"]):
		return []
	var gs := GameState
	var take: Dictionary = gs.material_plan(card.get("materials", []), material_mult()).get("take", {})
	var worn := gs.equipped.values() + gs.life_gear.values()
	var out := []
	for id in gs.inventory.keys():
		var sid := String(id)
		if sid in worn or gs.count(sid) - int(take.get(sid, 0)) <= 0:
			continue
		var sheet := DataDB.sheet_of(sid)
		var r := DataDB.get_row(sid)
		if kind == "forge":
			if r.has("craft_trait") and sheet != "04_food_staples.json:foods" and sheet != "10_herbs.json:herbs":
				out.append(sid)
		elif sheet == "04_food_staples.json:foods" or sheet == "10_herbs.json:herbs":
			if not r.has("unpack"):
				out.append(sid)
	return out


static func _card(r: Dictionary, bid: String) -> Dictionary:
	var c := {"id": r["id"], "name": r["name"], "output": r["id"], "book": bid, "min_rank": 1, "facility": ""}
	match String(r.get("_sheet", "")):
		"11_food_recipes.json:recipes":
			c["kind"] = "food"
			c["materials"] = r["ingredients"]
			c["cook_at"] = r.get("cook_at", ["jumak_gamasot"])
		"09_herbal_recipes.json:recipes":
			c["kind"] = "medicine"
			c["materials"] = r["ingredients"]
		"02_equipment.json:items":
			var src_cr: Dictionary = r.get("craft", {}) if r.has("craft") else r.get("acquire", {})
			c["kind"] = "forge"
			c["materials"] = src_cr.get("materials", [])
			c["min_rank"] = int(src_cr.get("min_rank", r.get("tier", 1)))
			c["facility"] = String(src_cr.get("facility", "forge"))
			if c["facility"] == "forge":  # 망치 미니게임은 대장간 물건만
				c["minigame"] = "mg_forge"
		"05_materials.json:materials":
			var cr: Dictionary = r.get("craft", {})
			c["kind"] = "material"
			c["materials"] = cr.get("materials", [])
			c["min_rank"] = int(cr.get("min_rank", 1))
			c["facility"] = String(cr.get("facility", ""))
		"06_life_gear.json:life_gear":
			c["kind"] = "tool"
			c["materials"] = r.get("craft", {}).get("materials", [])
			c["min_rank"] = int(r.get("min_rank", 1))
			c["facility"] = String(r.get("craft", {}).get("facility", ""))
		_:
			c["kind"] = "etc"
			c["materials"] = []
	return c


static func material_mult() -> float:
	var base := 1.0 + GameState.life_effect("gong", "craft_material") - float(GameState.class_passive().get("craft_material_discount", 0.0))
	if DataDB.node_has_archetype(GameState.current_node, "master_gongbang"):
		base -= 0.15
		return maxf(0.4, base)
	return maxf(0.5, base)


static func _here_has(facility: String) -> bool:
	if facility == "":
		return true
	if facility == "forge":
		return DataDB.node_has(GameState.current_node, "forge") or DataDB.node_has(GameState.current_node, "forge_basic")
	return DataDB.node_has(GameState.current_node, facility)


static func _has_campfire() -> bool:
	var camp := String(GameState.life_gear.get("camp", ""))
	return camp != "" and String(DataDB.get_row(camp).get("unlock_cooking", "")) == "campfire"


const CRAFT_FACS := ["jumak", "forge", "forge_basic", "gongbang", "carpenter", "yakbang", "hyeminseo", "yakryeongsi", "restaurant", "temple"]
const PHARMACY := ["yakbang", "hyeminseo", "yakryeongsi"]  ## 탕약·환약은 약방 계통에서만
const WORKSHOP := ["gongbang", "carpenter"]  ## 지정 시설이 없는 도구·포획구·꾸러미를 만드는 곳


## 연 곳에서 다루는 제작인가. place: 시설 id · "camp"(야영) · "landmark"(명장 공방)
static func made_at(card: Dictionary, place: String) -> bool:
	var kind := String(card["kind"])
	if kind == "food":
		var spots: Array = card.get("cook_at", [])
		if place == "camp":
			return "campfire" in spots
		return "jumak_gamasot" in spots and place in ["jumak", "restaurant"]
	if kind == "medicine":
		return place in PHARMACY
	if kind == "unpack" or kind == "daily_custom":  # 섬 풀기 · 세시 손일
		return place in ["camp", "jumak"]
	if kind == "repair" and place == "camp":  # 행장 수선은 길에서도
		return true
	var fac := String(card.get("facility", ""))
	if place == "camp":
		return false
	if fac == "":
		return place in WORKSHOP or place == "landmark"
	if fac == place or (place == "landmark" and (fac == "forge" or fac in WORKSHOP)):
		return true
	if fac == "forge":
		return place == "forge_basic"
	if fac in PHARMACY:
		return place in PHARMACY
	return not (fac in CRAFT_FACS) and _here_has(fac)  # 장터 등 제작 버튼이 없는 곳 지정품


## 제작서 목록에 적는 '만드는 곳'
static func place_text(card: Dictionary) -> String:
	var kind := String(card["kind"])
	if kind == "food":
		var names := []
		if "jumak_gamasot" in card.get("cook_at", []):
			names.append("주막·식당")
		if "campfire" in card.get("cook_at", []):
			names.append("야영 모닥불")
		return " · ".join(names)
	if kind == "medicine":
		return "약방·혜민서·약령시"
	if kind == "unpack" or kind == "daily_custom":
		return "주막 · 야영"
	var fac := String(card.get("facility", ""))
	if fac != "":
		return FacilitySystem.name_of(fac)
	return "공방·목공소 · 야영" if kind == "repair" else "공방·목공소"

static func check(card: Dictionary) -> String:
	var gs := GameState
	if card["kind"] != "mojak" and String(card.get("book", "")) != "" and not gs.has_item(String(card["book"])) and not Inventory.book_learned(String(card["book"])):
		return "비전서 미보유"
	if gs.rank < int(card.get("min_rank", 1)):
		return "신분 Rank %d 이상 필요" % int(card["min_rank"])
	if card["kind"] == "food":
		var ok := false
		for place in card.get("cook_at", []):
			if place == "jumak_gamasot" and _here_has("jumak"):
				ok = true
			elif place == "campfire" and _has_campfire():
				ok = true
		if not ok:
			return "주막 가마솥 또는 야영 모닥불(무쇠 노구솥) 필요"
	elif card["kind"] == "medicine" and not PHARMACY.any(func(f): return _here_has(f)):
		return "약방·혜민서·약령시에서만 조제"
	elif not (String(card.get("facility", "")) in PHARMACY and PHARMACY.any(func(f): return _here_has(f))) and not _here_has(String(card.get("facility", ""))) \
			and not (made_at(card, "landmark") and DataDB.node_has_archetype(gs.current_node, "master_gongbang")):  # 명장 공방은 대장간·공방 일을 다 한다
		return "%s 이(가) 있는 곳에서만 제작" % FacilitySystem.name_of(String(card["facility"]))
	if not gs.has_materials(card.get("materials", []), material_mult()):
		return "재료 부족: " + materials_text(card.get("materials", []))
	var fee := labor_fee(card)
	if gs.money < fee:
		return "품삯 부족 (%d냥 필요)" % fee
	return ""


static func _craft_cfg() -> Dictionary:
	return DataDB.overview.get("crafting", {})


## 품삯: 2등급 이상 장비(단조·모작)를 만들 때 장인에게 주는 돈 = 그 장비 값 × rate. 공(工) 지식이 높으면 준다.
## 1등급·음식·약·도구·수선은 없고, 제작법을 모르고 해 보는 [새 조합]도 받지 않는다(품삯을 물으면 정답이 드러난다)
static func labor_fee(card: Dictionary) -> int:
	if not (String(card.get("kind", "")) in ["forge", "mojak"]) or bool(card.get("from_combo", false)):
		return 0
	var cfg: Dictionary = _craft_cfg().get("labor", {})
	var out := String(card.get("output", ""))
	if int(DataDB.get_row(out).get("tier", 1)) <= int(cfg.get("free_tier", 1)):
		return 0
	var cut := maxf(0.5, 1.0 + GameState.life_effect("gong", "repair_cost"))
	return int(round(float(TradeSystem.base_value(out)) * float(cfg.get("rate", 0.3)) * cut / 5.0)) * 5


## quality: 대장간 미니게임 결과(0~1). 1.0 이상이면 명품(스탯 +10% 는 표시만, 추후 품질 시스템)
static func craft(card: Dictionary, quality: float = 1.0) -> String:
	var gs := GameState
	var err := check(card)
	if err != "":
		gs.note("제작 불가 (%s): %s" % [card["name"], err])
		return err
	var mult := 1.0 if card["kind"] == "unpack" else material_mult()
	if card["kind"] == "repair":
		return _repair(card, mult)
	var plan := gs.material_plan(card.get("materials", []), mult)
	var extra := String(card.get("extra", ""))
	if extra != "" and not (extra in extra_candidates(card)):
		extra = ""
	gs.consume_materials(card.get("materials", []), mult)
	if extra != "":
		gs.remove_item(extra, 1)
	if card["kind"] == "unpack":
		gs.add_item(String(card["output"]), int(card["out_qty"]))
		gs.note("%s 완료" % card["name"])
		gs.advance_minutes(10)
		gs.bump("unpack")
		return ""
	if quality <= 0.0:
		gs.note("단조 실패 — 재료가 상했습니다.")
		return "실패"
	var fee := labor_fee(card)  # 못 만들면 품삯도 받지 않는다
	if fee > 0:
		gs.spend_money(fee)
	var double_p := (0.15 if gs.has_life_passive("pas_gong") else 0.0) + float(gs.class_passive().get("craft_double_bonus", 0.0))
	if DataDB.node_has_archetype(gs.current_node, "master_gongbang"):
		double_p += 0.10
	var qty := maxi(1, int(card.get("out_qty", 1))) * (2 if double_p > 0.0 and gs.rng.randf() < double_p else 1)
	var out_id := String(card["output"])
	var mod_note := ""
	if card["kind"] in ["food", "medicine"]:
		mod_note = _apply_quality_and_trait(card, plan, extra, out_id, qty)  # 배낭에 넣는 것까지 한다
	elif card["kind"] == "forge" and Inventory.is_gear(out_id):
		# 장비는 만들 때마다 번호가 붙은 개체가 된다(접두·강화가 개체마다 따로 붙는다)
		qty = 1
		out_id = Inventory.mint_instance(out_id)
		mod_note = _apply_forge_mods(plan, extra, out_id, quality if card.has("minigame") else 0.5)
	else:
		if card["kind"] == "mojak":  # 모작도 장비라 한 번에 하나만
			qty = 1
		gs.add_item(out_id, qty)
	_gain_craft_xp(card, out_id)
	CallingSystem.on_craft(String(card["kind"]), int(DataDB.get_row(String(card["output"])).get("tier", 1)))
	gs.note("제작 완료: %s%s%s%s" % [gs.item_display_name(out_id), " ×%d" % qty if qty > 1 else "", mod_note, " (품삯 −%d냥)" % fee if fee > 0 else ""])
	if register_recipe(card) and card.get("from_combo", false):
		gs.note("「%s」 제작법을 도감에 등록했습니다 — 이제 제작법 목록에서 실패 없이 만들 수 있습니다." % card["name"])
	gs.advance_minutes(int(card.get("minutes", 60)))
	gs.bump("craft")
	return ""


## 소모품(음식·약제)은 한 번에 여러 개: 첫 개는 1시간, 이어지는 개당 20분. 재료가 떨어지면 거기서 멈춘다.
static func craft_many(card: Dictionary, count: int) -> int:
	var made := 0
	var n := maxi(1, count) if String(card.get("kind", "")) in ["food", "medicine", "material", "capture"] else 1
	var extra := String(card.get("extra", ""))
	var fine := not _food_fx(card, extra).is_empty()
	for i in n:
		var c := card.duplicate()
		c["minutes"] = 60 if i == 0 else 20
		# 귀한 재료가 중간에 떨어지면 거기서 멈춘다: 평범한 것이 이어지면 앞서 만든 것의 효과까지 지워진다
		if i > 0 and ((extra != "" and not (extra in extra_candidates(card))) or (fine and _food_fx(card, extra).is_empty())):
			GameState.note("귀한 재료가 떨어져 %d개에서 멈췄습니다." % made)
			break
		if craft(c) != "":
			break
		made += 1
	return made


## 한 번에 만들 수 있는 최대 개수(소모품만, 최대 10)
static func max_batch(card: Dictionary) -> int:
	if not (String(card.get("kind", "")) in ["food", "medicine", "material", "capture"]):
		return 1
	var gs := GameState
	var mult := material_mult()
	var best := 10
	for m in card.get("materials", []):
		var need := maxi(1, int(ceil(int(m["qty"]) * mult)))
		var have := 0
		for x in gs.material_candidates(m)["items"]:
			have += gs.count(String(x))
		best = mini(best, floori(float(have) / float(need)))
	var extra := String(card.get("extra", ""))
	if extra != "":  # 추가 재료는 하나 만들 때마다 1개씩 더 든다(제작법 재료로 쓰는 몫은 빼고)
		var own := int(gs.material_plan(card.get("materials", []), mult).get("take", {}).get(extra, 0))
		best = mini(best, floori(float(gs.count(extra)) / float(own + 1)))
	return maxi(1, best)


## 행장 수선: [H4] 엽전이 모자라면 재료를 쓰기 전에 멈춤
static func _repair(card: Dictionary, mult: float) -> String:
	var gs := GameState
	var rcost := int(float(DataDB.life_gear_repair.get("money", 20)) * (1.0 + gs.life_effect("gong", "repair_cost")))
	if gs.money < rcost:
		gs.note("행장 수선 불가: 엽전 부족 (%d냥 필요)" % rcost)
		return "엽전 부족"
	gs.spend_money(rcost)
	gs.consume_materials(card.get("materials", []), mult)
	for id in gs.life_gear.values():
		gs.gear_durability[id] = int(DataDB.get_row(id).get("durability", 100))
	gs.note("행장 수선 완료 (−%d냥)" % rcost)
	return ""


## 이 재료로 만들면 음식·약제에 붙는 귀한 재료 효과({} = 없음). 더 넣은 재료가 우선
static func _food_fx(card: Dictionary, extra: String, plan: Dictionary = {}) -> Dictionary:
	var kind := String(card.get("kind", ""))
	if not (kind in ["food", "medicine"]):
		return {}
	if plan.is_empty():
		plan = GameState.material_plan(card.get("materials", []), material_mult())
	var best := {}
	var best_tier := -1
	for tid in plan.get("take", {}).keys():
		var r := DataDB.get_row(String(tid))
		var f: Dictionary = r.get("craft_trait", {}).get("fx", {}).get(kind, {})
		if not f.is_empty() and int(r.get("tier", 1)) >= best_tier:
			best = f
			best_tier = int(r.get("tier", 1))
	if extra != "":
		var f2: Dictionary = DataDB.get_row(extra).get("craft_trait", {}).get("fx", {}).get(kind, {})
		if not f2.is_empty():
			best = f2
	return best


## 음식·약제: 배낭에 넣고, 상위 재료의 품질 보너스와 귀한 재료의 먹는 효과를 붙인다
static func _apply_quality_and_trait(card: Dictionary, plan: Dictionary, extra: String, out_id: String, qty: int) -> String:
	var gs := GameState
	var mod_note := ""
	var gap_sum := 0
	for su in plan.get("subs", []):
		gap_sum += int(su["gap"]) * int(su["qty"])
	var sp_cnt := 0
	for tid in plan.get("take", {}).keys():
		if String(tid).begins_with("sp_"):
			sp_cnt += 1
	var q_add := (0.0 if gap_sum <= 0 else (0.15 if gap_sum == 1 else (0.30 if gap_sum == 2 else 0.45))) + float(sp_cnt) * 0.10 + float(gs.class_passive().get("craft_quality_bonus", 0.0))
	q_add = minf(0.55, q_add)
	if extra != "":
		q_add = minf(0.75, q_add + 0.15 + 0.05 * float(int(DataDB.get_row(extra).get("tier", 1)) - 1))
	gs.add_item(out_id, qty, q_add)
	if q_add > 0.0:
		mod_note = " (품질 +%d%%)" % int(round(q_add * 100.0))
	# 귀한 재료의 고정 특성(음식·약제): 먹을 때 전투 버프가 더 붙는다
	var fbest := _food_fx(card, extra, plan)
	if fbest.is_empty():
		if gs.item_mods.get(out_id, {}).has("food_buff"):
			gs.item_mods.erase(out_id)  # 이번엔 귀한 재료를 안 썼으면 지난 효과를 이어받지 않는다
	else:
		gs.item_mods[out_id] = {"prefix": String(fbest.get("prefix", "")), "stats": {}, "food_buff": fbest.get("buff", {}).duplicate()}
		mod_note += " — %s" % String(fbest.get("note", "귀한 재료의 기운"))
	return mod_note


## 단조: 재료 특성 접두어·능력치·속성·기술
static func _apply_forge_mods(plan: Dictionary, extra: String, out_id: String, quality: float) -> String:
	var gs := GameState
	var mod_note := ""
	var best_tier := -1
	var best_prefix := ""
	var mod_stats := {}
	for tid in plan.get("take", {}).keys():
		var mr := DataDB.get_row(String(tid))
		var tr: Dictionary = mr.get("craft_trait", {})
		var t_lv := int(mr.get("tier", 1))
		if tr.has("prefix") and t_lv >= best_tier:
			best_tier = t_lv
			best_prefix = String(tr["prefix"])
			mod_stats = tr.get("stats", {}).duplicate()
	if quality >= 1.0:
		var base_st: Dictionary = DataDB.get_row(out_id).get("stats", {})
		for k in ["atk", "def", "spd"]:
			if float(base_st.get(k, 0.0)) > 0.0:
				mod_stats[k] = float(mod_stats.get(k, 0.0)) + maxf(1.0, floor(float(base_st[k]) * 0.10))
				break
	if extra != "":  # 더 넣은 재료의 특성을 얹는다
		var xt: Dictionary = DataDB.get_row(extra).get("craft_trait", {})
		if xt.has("prefix"):
			best_prefix = String(xt["prefix"])
		for k in xt.get("stats", {}).keys():
			mod_stats[k] = float(mod_stats.get(k, 0.0)) + float(xt["stats"][k])
	# 귀한 재료의 고정 특성: 만드는 장비 종류(무기·방어구·신발·장신구)마다 붙는 것이 다르다. 속성·추가 기술·스킬 배수·패시브.
	var cat := String(DataDB.get_row(out_id).get("slot", "accessory"))
	var fx := {}
	var fx_tier := -1
	for tid3 in plan.get("take", {}).keys():
		var fr3: Dictionary = DataDB.get_row(String(tid3))
		var f3: Dictionary = fr3.get("craft_trait", {}).get("fx", {}).get(cat, {})
		if not f3.is_empty() and int(fr3.get("tier", 1)) >= fx_tier:
			fx = f3
			fx_tier = int(fr3.get("tier", 1))
	if extra != "":  # 따로 더 넣은 귀한 재료가 우선
		var f4: Dictionary = DataDB.get_row(extra).get("craft_trait", {}).get("fx", {}).get(cat, {})
		if not f4.is_empty():
			fx = f4
	var fx_notes := []
	var mod := {"prefix": best_prefix, "stats": mod_stats}
	if fx.has("element") and cat == "weapon":
		mod["element"] = String(fx["element"])
		fx_notes.append("속성 " + String(fx["element"]))
	if fx.has("active") and cat == "weapon":
		mod["active"] = String(fx["active"])
		fx_notes.append("기술 「%s」" % String(DataDB.skill(String(fx["active"])).get("name", fx["active"])))
	if fx.has("passive"):
		mod["passive"] = [String(fx["passive"])]
		fx_notes.append("「%s」" % String(DataDB.skill(String(fx["passive"])).get("name", fx["passive"])))
	if best_prefix != "" or not mod_stats.is_empty() or not fx_notes.is_empty():
		gs.item_mods[out_id] = mod
		if best_prefix != "":
			mod_note = " — 『%s』 특성 부여!" % best_prefix
		if not fx_notes.is_empty():
			mod_note += " — 귀한 재료의 힘: " + ", ".join(PackedStringArray(fx_notes))
	return mod_note


static func _gain_craft_xp(card: Dictionary, out_id: String) -> void:
	var gs := GameState
	var xps: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {})
	if card["kind"] == "food":
		gs.add_knowledge_xp("nong", int(xps.get("cook_nong", 18)))
	elif card["kind"] == "medicine":
		gs.add_knowledge_xp("nong", int(xps.get("herbal_nong", 18)))
	elif card["kind"] == "daily_custom":
		var out_sheet := DataDB.sheet_of(out_id)
		if out_sheet.begins_with("04_") or out_sheet.begins_with("10_") or out_sheet.begins_with("11_") or out_sheet.begins_with("09_"):
			gs.add_knowledge_xp("nong", int(xps.get("cook_nong", 18)))
		else:
			gs.add_knowledge_xp("gong", int(xps.get("craft_gong", 18)))
	else:
		gs.add_knowledge_xp("gong", int(xps.get("craft_gong", 18)))


## 거점 건물 안에서는 건물 단계(기와집 2·큰 건물 3)만큼의 화로를 쓸 수 있다(고을 대장간이 더 높으면 그쪽)
static func max_upgrade_here() -> int:
	var home_lv := 0
	if OutpostSystem.at_home() and OutpostSystem.building_stage() >= 2:
		home_lv = mini(int(DataDB.overview.get("crafting", {}).get("upgrade_max_level", 5)), OutpostSystem.building_stage())
	return maxi(home_lv, _max_upgrade_node())


static func _max_upgrade_node() -> int:
	var gs := GameState
	var mx := int(DataDB.overview.get("crafting", {}).get("upgrade_max_level", 5))
	if DataDB.node_has_archetype(gs.current_node, "master_gongbang"):
		return mx
	if DataDB.node_has(gs.current_node, "forge"):
		var dev := int(gs.town_dev.get(gs.current_node, 0))
		return mini(mx, 1 + dev)
	if DataDB.node_has(gs.current_node, "forge_basic"):
		return 1
	return 0


static func upgrade_cost(item_id: String) -> Dictionary:
	var gs := GameState
	var r := DataDB.get_row(item_id)
	var sl := String(r.get("slot", ""))
	if not (sl in ["weapon", "armor", "shoes", "accessory"]):
		return {"err": "개량 불가 품목"}
	var mx := int(DataDB.overview.get("crafting", {}).get("upgrade_max_level", 5))
	var cur := int(gs.item_upgrades.get(item_id, 0))
	if cur >= mx:
		return {"err": "최대(+%d) 개량 완료" % mx}
	var next_lv := cur + 1
	var max_here := max_upgrade_here()
	if max_here <= 0:
		return {"err": "대장간·공방이 필요합니다"}
	if next_lv > max_here:
		return {"err": "이 고을 시설은 +%d강까지 가능(도시 발전도 필요)" % max_here}
	if gs.rank < next_lv:
		return {"err": "신분 Rank %d 이상 필요" % next_lv}
	var tier := maxi(1, int(r.get("tier", 1)))
	var grp := "metal" if sl == "weapon" else ("stone" if sl == "accessory" else "leather")
	var lv_mult := float(_craft_cfg().get("upgrade_level_mult", {}).get(str(next_lv), 1.0))  # +4·+5 는 더 비싸다(신분 4·5 의 엽전 쓸 곳)
	return {"next_lv": next_lv, "money": int(round(50.0 * tier * next_lv * next_lv * lv_mult)), "materials": [{"group": grp, "qty": next_lv}], "err": ""}


## 번호 없는 장비(상점·획득품)를 번호 붙은 개체로 바꾼다. 이미 개체면 그대로. 장착 중이던 칸도 옮긴다.
static func to_instance(item_id: String) -> String:
	var gs := GameState
	if "#" in item_id:
		return item_id
	if gs.count(item_id) < 1:
		return ""
	var iid := Inventory.mint_instance(item_id)
	var base_mods: Dictionary = gs.item_mods.get(item_id, {})
	if not base_mods.is_empty() and not base_mods.has("food_buff"):
		gs.item_mods[iid] = base_mods.duplicate(true)  # 옛 기록(번호 없는 접두)을 물려받는다
	if gs.count(item_id) == 1:
		for slot in gs.equipped.keys():
			if String(gs.equipped[slot]) == item_id:
				gs.equipped[slot] = iid
		for slot in gs.life_gear.keys():
			if String(gs.life_gear[slot]) == item_id:
				gs.life_gear[slot] = iid
	gs.remove_item(item_id, 1)
	return iid


## 재제작은 접두·능력치를 가진 재료로 하고, 대장간(또는 명장 공방)에서만 한다.
static func reforge_here() -> bool:
	var gs := GameState
	return DataDB.node_has(gs.current_node, "forge") or DataDB.node_has_archetype(gs.current_node, "master_gongbang")


static func reforge_materials() -> Array:
	var out := []
	for id in GameState.inventory.keys():
		var tr: Dictionary = DataDB.get_row(String(id)).get("craft_trait", {})
		if tr.has("prefix") and GameState.count(String(id)) > 0:
			out.append(String(id))
	return out


static func reforge_cost(item_id: String, mat_id: String) -> Dictionary:
	if not Inventory.is_gear(item_id):
		return {"err": "재제작 불가 품목"}
	if not reforge_here():
		return {"err": "대장간(명장 공방)에서만 가능합니다"}
	var tr: Dictionary = DataDB.get_row(mat_id).get("craft_trait", {})
	if not tr.has("prefix"):
		return {"err": "접두 특성이 있는 재료가 필요합니다"}
	var tier := maxi(1, int(DataDB.get_row(item_id).get("tier", 1)))
	return {"money": int(round(Balance.curve(_craft_cfg().get("reforge_money", {"base": 40, "growth": 2.2}), tier) / 5.0)) * 5, "err": ""}


## 재료 1개로 접두·능력치를 갈아 끼운다. 강화 단계는 그대로 둔다.
static func reforge_equipment(item_id: String, mat_id: String) -> String:
	var gs := GameState
	var c := reforge_cost(item_id, mat_id)
	if String(c.get("err", "")) != "":
		gs.note("재제작 불가: " + String(c["err"]))
		return String(c["err"])
	if gs.count(item_id) < 1:  # 값을 치르기 전에 본다
		return "보유하지 않음"
	if gs.count(mat_id) < 1:
		return "재료 부족"
	if not gs.spend_money(int(c["money"])):
		return "엽전 부족"
	var iid := to_instance(item_id)
	if iid == "":
		return "보유하지 않음"
	gs.remove_item(mat_id, 1)
	var tr: Dictionary = DataDB.get_row(mat_id).get("craft_trait", {})
	var mod := {"prefix": String(tr["prefix"]), "stats": tr.get("stats", {}).duplicate()}
	var old: Dictionary = gs.item_mods.get(iid, {})
	for k in ["element", "active", "passive"]:  # 귀한 재료로 얻은 속성·기술은 유지
		if old.has(k):
			mod[k] = old[k]
	gs.item_mods[iid] = mod
	gs.hp = minf(gs.hp, gs.hp_max())
	gs.note("재제작 완료: %s (−%d냥, %s 1개)" % [gs.item_display_name(iid), int(c["money"]), DataDB.display_name(mat_id)])
	AudioManager.play_sfx("craft")
	gs.stats_changed.emit()
	return ""


static func upgrade_equipment(item_id: String) -> String:
	var gs := GameState
	var c := upgrade_cost(item_id)
	if String(c.get("err", "")) != "":
		gs.note("개량 불가: " + String(c["err"]))
		return String(c["err"])
	if gs.count(item_id) < 1:  # 재료와 값을 치르기 전에 본다
		return "보유하지 않음"
	var mats: Array = c["materials"]
	if not gs.has_materials(mats, material_mult()):
		var msg := "재료 부족: " + materials_text(mats)
		gs.note(msg)
		return msg
	if not gs.spend_money(int(c["money"])):
		return "엽전 부족"
	gs.consume_materials(mats, material_mult())
	item_id = to_instance(item_id)
	gs.item_upgrades[item_id] = int(c["next_lv"])
	gs.hp = minf(gs.hp, gs.hp_max())
	gs.note("장비 개량 성공: %s (−%d냥)" % [gs.item_display_name(item_id), int(c["money"])])
	AudioManager.play_sfx("craft")
	gs.stats_changed.emit()
	return ""


## "무쇠 10/10, 곡물(한 말) 1/1 · 대체: 정련 사철괴 ×4→무쇠" — 공용 재료군은 군 이름, 보유량은 대체 가능 품목 합계
static func materials_text(materials: Array) -> String:
	var gs := GameState
	var parts := PackedStringArray()
	var mm := material_mult()
	for m in materials:
		var have := 0
		for x in gs.material_candidates(m)["items"]:
			have += gs.count(String(x))
		parts.append("%s %d/%d" % [gs.material_label(m), have, maxi(1, int(ceil(int(m["qty"]) * mm)))])
	var txt := ", ".join(parts)
	var plan := gs.material_plan(materials, mm)
	if plan["ok"] and not plan["subs"].is_empty():
		var sp := PackedStringArray()
		for su in plan["subs"]:
			sp.append("%s ×%d→%s" % [DataDB.display_name(String(su["used"])), int(su["qty"]), su["need"]])
		txt += " · 대체: " + ", ".join(sp)
	return txt


static func use_consumable(id: String) -> String:
	var gs := GameState
	var r := DataDB.get_row(id)
	var eff: Dictionary = r.get("effect", {})
	if eff.is_empty() and not r.has("satiety"):
		return "사용할 수 없는 아이템"
	if r.has("satiety") or (eff.has("satiety") and not eff.has("fatigue")):
		return "" if SurvivalSystem.eat(id) else "먹을 수 없음"
	var cls_mult := float(gs.class_passive().get("consumable_effect_mult", 1.0))
	var q_mult := (1.0 + float(gs.item_quality.get(id, 0.0))) * cls_mult
	var mfx2: Dictionary = gs.item_mods.get(id, {}).get("food_buff", {}).duplicate()  # 마지막 1개면 remove_item 이 기록을 지우므로 먼저 복사
	if not gs.remove_item(id):
		return "보유하지 않음"
	if eff.has("satiety"):
		gs.satiety = minf(100.0, gs.satiety + float(eff["satiety"]) * q_mult)
	if eff.has("fatigue"):
		var f_delta := float(eff["fatigue"])
		if f_delta < 0.0:
			f_delta *= cls_mult
		gs.fatigue = clampf(gs.fatigue + f_delta, 0.0, 100.0)
	if eff.has("mount_stamina"):
		gs.mount_stamina = minf(100.0, gs.mount_stamina + float(eff["mount_stamina"]))
	if eff.has("repair_durability"):
		for lid in gs.life_gear.values():
			var mx := int(DataDB.get_row(String(lid)).get("durability", 100))
			gs.gear_durability[lid] = mini(mx, int(gs.gear_durability.get(lid, 0)) + int(eff["repair_durability"]))
	if eff.has("field_status"):
		gs.add_field_status(String(eff["field_status"]), float(eff.get("days", 1)))
	if eff.has("heal_pct"):
		gs.hp = minf(gs.hp_max(), gs.hp + gs.hp_max() * float(eff["heal_pct"]) * q_mult)
	var cured := []  # 18 시트 field.cure_by 에 이 처방 id 가 있으면 필드 질병 치료
	for sid in gs.diseases():
		if id in DataDB.status_field.get(sid, {}).get("cure_by", []):
			cured.append(sid)
	gs.cure_field(cured)
	if not mfx2.is_empty():
		eff = eff.duplicate(true)
		var base_b: Dictionary = eff.get("buff", {}).duplicate()
		for mk in mfx2.keys():
			base_b[mk] = float(base_b.get(mk, 0.0)) + float(mfx2[mk])
		eff["buff"] = base_b
	if eff.has("buff"):
		var b: Dictionary = eff["buff"].duplicate()
		for bk in b.keys():
			if typeof(b[bk]) in [TYPE_INT, TYPE_FLOAT] and bk != "duration_battles":
				b[bk] = float(b[bk]) * q_mult
		b["duration_battles"] = 1 + (1 if q_mult >= 1.15 else 0)
		gs.apply_food_buff(b)
	gs.note("%s 사용" % r["name"])
	gs.stats_changed.emit()
	return ""
