class_name TradeSystem
extends RefCounted
## 상점·교역: 5일장/상설시장(원산지 매수 0.72× → 거리별 매도 0.60/0.95/1.15/1.35×), 권역 쌀 시세 35~80냥,
## 5일 주기 물량 갱신, 상 지식(매수 −2%/매도 +3% per rank), 1.8배 무역 퀘스트, 도시 발전도 명품 해금.


static func _t() -> Dictionary:
	return DataDB.overview.get("trade", {})


static func _fac() -> Array:
	return DataDB.get_row(GameState.current_node).get("facilities", [])


static func region_hops(a: String, b: String) -> int:
	if a == b:
		return 0
	var dist := {a: 0}
	var q := [a]
	while q.size() > 0:
		var cur: String = q.pop_front()
		for nb in DataDB.adjacent(cur):
			if not dist.has(nb):
				dist[nb] = int(dist[cur]) + 1
				if nb == b:
					return int(dist[nb])
				q.append(nb)
	return 3  # 섬(제주) 등 해로 연결


static func _sang_buy() -> float:
	var perk := -0.05 if ("ng_trade_license" in GameState.ng_perks) else 0.0
	return maxf(0.45, 1.0 + GameState.life_effect("sang", "buy_price") - Balance.dev_benefit("buy_discount", GameState.current_node) - float(GameState.buff_totals().get("buy_discount", 0.0)) + perk)


static func _sang_sell() -> float:
	var perk := 0.05 if ("ng_trade_license" in GameState.ng_perks) else 0.0
	var comp_sang := 0
	for cid in GameState.party:
		if int(CompanionSystem.knowledge_of(String(cid)).get("sang", 0)) > 0:
			comp_sang += 1
	var comp_bonus := minf(0.12, 0.04 * float(comp_sang))
	var bt := GameState.buff_totals()
	var boat_b := 0.03 if SeaSystem.owned().any(func(b): return String(SeaSystem.boat(String(b))["port"]) == GameState.current_node) else 0.0  # 내 배가 매인 항구: 뱃짐을 바로 내려 판다
	var m := 1.0 + GameState.life_effect("sang", "sell_price") + float(bt.get("trade_price", 0.0)) + float(bt.get("sell_bonus", 0.0)) + Balance.dev_benefit("sell_bonus", GameState.current_node) + perk + comp_bonus + boat_b
	if GameState.has_life_passive("pas_sang"):
		m += 0.10
	return m * float(GameState.class_passive().get("sell_mult", 1.0))


static func buy_price(id: String) -> int:
	var r := DataDB.get_row(id)
	var reg := GameState.current_region
	if id == "food_rice":
		return int(round(Balance.regional_rice_price(reg) * _sang_buy()))
	if r.has("unit_of"):  # 조리용 '한 말' = 섬 시세 × 0.1 × 1.1(소매)
		return maxi(1, int(round(buy_price(String(r["unit_of"])) * float(r.get("unit_ratio", 0.1)) * 1.1)))
	if DataDB.sheet_of(id) == "03_specialties.json:specialties":
		var m := float(_t().get("buy_at_origin", 0.72)) if String(r.get("region", "")) == reg else float(_t().get("buy_elsewhere", 1.1))
		m *= MarketEventSystem.price_mult(id, reg, true)
		return maxi(1, int(round(float(r["base_price"]) * m * _sang_buy())))
	return maxi(1, int(round(base_value(id) * _fine_mult(id, r) * _sang_buy())))


## 기본값(할인·되팔기 비율을 빼기 전): price > acquire.price > 등급 공식
static func base_value(id: String) -> int:
	var r := DataDB.get_row(id)
	if r.has("price") and typeof(r["price"]) != TYPE_STRING:
		return int(r["price"])
	if r.get("acquire", {}).has("price"):
		return int(r["acquire"]["price"])
	return Balance.price_formula(_price_cat(r), int(r.get("tier", 1)))


## 3등급 이상 약재·재료는 살 때만 웃돈이 붙는다(economy.fine_buy_mult). 되파는 값은 그대로
static func _fine_mult(id: String, r: Dictionary) -> float:
	if not (DataDB.sheet_of(id) in ["10_herbs.json:herbs", "05_materials.json:materials"]):
		return 1.0
	return float(DataDB.overview.get("economy", {}).get("fine_buy_mult", {}).get(str(int(r.get("tier", 1))), 1.0))


## 만들 수 있는 장비(단조·모작)의 재료값. 살 수 있는 가장 싼 재료 기준. 제작법이 없는 물건은 -1
static func craft_cost(id: String) -> int:
	var r := DataDB.get_row(id)
	var mats: Array = []
	match DataDB.sheet_of(id):
		"16_mojak_gear.json:mojak":
			mats = r.get("materials", [])
		"02_equipment.json:items":
			mats = r["craft"].get("materials", []) if r.has("craft") else (r.get("acquire", {}).get("materials", []) if String(r.get("acquire", {}).get("type", "")) == "forge" else [])
	if mats.is_empty():
		return -1
	var mult := CraftingSystem.material_mult()
	var total := 0
	for m in mats:
		var best := -1
		for x in GameState.material_candidates(m)["items"]:
			var c := buy_price(String(x))
			if best < 0 or c < best:
				best = c
		if best < 0:
			return -1
		total += best * maxi(1, int(ceil(float(m.get("qty", 1)) * mult)))
	return total


## 만들 수 있는 장비를 되팔 때의 상한(재료값 × resale_craft_cap). 상한이 없으면 -1
static func resale_cap(id: String) -> int:
	var cost := craft_cost(id)
	return -1 if cost < 0 else maxi(1, int(floor(float(cost) * float(DataDB.overview.get("economy", {}).get("resale_craft_cap", 0.8)))))


static func _price_cat(r: Dictionary) -> String:
	var s := String(r.get("slot", ""))
	if s in ["weapon", "armor", "shoes", "accessory", "book"]:
		return s
	return "accessory"


static func sell_price_at(id: String, reg: String, extra: int = 0) -> int:
	var r := DataDB.get_row(id)
	if DataDB.sheet_of(id) != "03_specialties.json:specialties":
		return sell_price(id)
	var hops := region_hops(String(r.get("region", reg)), reg)
	var fresh := float(GameState.freshness.get(id, 100.0)) / 100.0 if r.get("perishable", false) else 1.0
	var sat := saturation_mult(id, extra) if reg == GameState.current_region else 1.0  # 포화는 지금 있는 장터 몫
	return maxi(1, int(round(float(r["base_price"]) * Balance.trade_sell_mult(hops) * fresh * _sang_sell() * seasonal_mult(id, reg) * sat * MarketEventSystem.price_mult(id, reg, false) * (1.0 + PassSystem.road_trade_bonus()))))


## extra = 이미 같은 물건을 몇 개 더 판 것으로 칠지(포화 미리 계산용)
static func sell_price(id: String, extra: int = 0) -> int:
	var r := DataDB.get_row(id)
	var reg := GameState.current_region
	if id == "food_rice":
		return int(round(Balance.regional_rice_price(reg) * float(_t().get("rice_sell_spread", 0.9)) * _sang_sell()))
	if r.has("unit_of"):
		return maxi(1, int(round(sell_price(String(r["unit_of"])) * float(r.get("unit_ratio", 0.1)))))
	if DataDB.sheet_of(id) == "03_specialties.json:specialties":
		return sell_price_at(id, reg, extra)
	var p := maxi(1, int(round(base_value(id) * float(_t().get("sell_spread_general", 0.5)) * _sang_sell())))
	var cap := resale_cap(id)  # 만들어 되팔아 남기는 일이 없게, 할인·웃돈을 다 매긴 뒤 마지막에 막는다
	return p if cap < 0 else mini(p, cap)


## 5일장 주기(물량 갱신) 표시용
static func market_cycle_id() -> int:
	return int((GameState.day() - 1) / int(_t().get("restock_days", 5)))


## 특산물 물량은 trade.stock_scope="region" 이면 원산지 권역 전체가 공유(장터 순회로 물량이 불어나지 않음)
static func _stock_key(id: String) -> String:
	var where := GameState.current_node
	if DataDB.sheet_of(id) == "03_specialties.json:specialties" and String(_t().get("stock_scope", "node")) == "region":
		where = GameState.current_region
	return "%s:%d:%s" % [where, market_cycle_id(), id]


static func stock_left(id: String) -> int:
	var r := DataDB.get_row(id)
	var base := 20 if DataDB.sheet_of(id) == "03_specialties.json:specialties" else 99
	if id in ShopSupply.rare_pool():
		base = 1  # 귀한 물건은 장마다 하나
	if r.has("stock"):  # 품목별 물량(예: 의주 자초피 5)
		base = int(r["stock"])
	elif r.has("grade") and DataDB.sheet_of(id) == "03_specialties.json:specialties":  # 기본 20 / 상품 8 / 진상품 3
		var sb: Array = _t().get("stock_by_grade", [20, 8, 3])
		base = int(sb[clampi(int(r["grade"]), 0, sb.size() - 1)])
	elif String(r.get("kind", "")) == "premium":
		base = 6
	return base - int(GameState.market_cycle.get(_stock_key(id), 0))


static var _pruned_cycle := -1


## [P4] 장 주기가 바뀌면 지난 주기(현재−1 보다 오래된) 물량·포화 키를 지움
static func prune_market_cycles() -> void:
	var cur := market_cycle_id()
	if cur == _pruned_cycle:
		return
	_pruned_cycle = cur
	var mc: Dictionary = GameState.market_cycle
	for k in mc.keys():
		var parts := String(k).split(":")
		var ci := 2 if parts.size() >= 4 and parts[0] == "sold" else 1
		if parts.size() > ci and parts[ci].is_valid_int() and int(parts[ci]) < cur - 1:
			mc.erase(k)


static func _take_stock(id: String, qty: int) -> void:
	prune_market_cycles()
	var key := _stock_key(id)
	GameState.market_cycle[key] = int(GameState.market_cycle.get(key, 0)) + qty


## 판매 포화: 같은 장터에서 같은 특산물을 이번 장(5일)에 판 개수만큼 개당 −per_unit, 하한 floor
static func _sold_key(id: String) -> String:
	return "sold:%s:%d:%s" % [GameState.current_node, market_cycle_id(), id]


static func saturation_mult(id: String, extra := 0) -> float:
	if DataDB.sheet_of(id) != "03_specialties.json:specialties":
		return 1.0
	var sat: Dictionary = _t().get("sell_saturation", {})
	if sat.is_empty():
		return 1.0
	var n := int(GameState.market_cycle.get(_sold_key(id), 0)) + extra
	return maxf(float(sat.get("floor", 0.6)), 1.0 - float(sat.get("per_unit", 0.02)) * n)


## 계절 교역(예: 겨울 동지사 사행 때 의주 매도가 +20%)
static func seasonal_mult(id: String, reg: String) -> float:
	if DataDB.sheet_of(id) != "03_specialties.json:specialties":
		return 1.0
	var m := 1.0
	for b in _t().get("seasonal_sell_bonus", []):
		if String(b["region"]) == reg and int(b["season"]) == GameState.season():
			m *= float(b["mult"])
	return m


## 현재 노드 상점 [{id, name, price, facility, lock, stock}]
static func shop_list() -> Array:
	MarketEventSystem.record_ledger()
	var gs := GameState
	var fac := _fac()
	var reg := gs.current_region
	var out := []
	_pushed = {}
	var market := "market" in fac or "market5" in fac
	if market:
		var dev_lv := int(gs.town_dev.get(gs.current_node, 0))
		for f in DataDB.table("04_food_staples.json", "foods"):
			var fregs: Array = f.get("regions", [])
			if f.has("sold_regions"):  # 들에서 캐는 산지(regions)와 따로, 장터에 나오는 고장이 정해진 식재(메밀)
				if ("*" in f["sold_regions"] or reg in f["sold_regions"]) and ("market" in fac or ShopSupply.town_carries(gs.current_node, reg, String(f["id"]))):
					_push(out, f["id"], "market", "")
				continue
			if not fregs.is_empty() and not (reg in fregs):
				continue
			if not fregs.is_empty() and not ("market" in fac) and not ShopSupply.town_carries(gs.current_node, reg, String(f["id"])):
				continue  # 5일장은 같은 지역 마을끼리 지역 산물을 나눠 판다
			if fregs.is_empty() and not ShopSupply.sells(String(f["id"])):
				continue
			var fk := String(f["kind"])
			if fk in ["staple", "ration", "grain", "ingredient"] or (fk == "meat" and "market" in fac):  # 육류·쇠고기/닭/돼지는 도회 장터
				_push(out, f["id"], "market", "")
		for m in DataDB.table("05_materials.json", "materials"):
			var mregs: Array = m.get("regions", [])
			if not mregs.is_empty() and not (reg in mregs):
				continue
			if not mregs.is_empty() and not ("market" in fac) and not ShopSupply.town_carries(gs.current_node, reg, String(m["id"])):
				continue
			var mtier := int(m["tier"])
			if mregs.is_empty():  # 산지 없는 재료는 고을마다 나눠 판다(ShopSupply)
				if ShopSupply.sells(String(m["id"])):
					_push(out, m["id"], "market", "" if mtier <= 2 or gs.rank >= 2 else "Rank 2 필요")
				continue
			if mtier <= 2:
				_push(out, m["id"], "market", "")
			elif mtier == 3 and not mregs.is_empty():
				var lock_m := "" if (dev_lv >= 2 or gs.rank >= 3) else "도시 발전 2 또는 Rank 3 필요"
				_push(out, m["id"], "market", lock_m)
		for s in DataDB.table("03_specialties.json", "specialties"):
			if String(s["region"]) != reg or String(s["kind"]) == "crafted":
				continue
			if s.get("only_here", false) and String(s["node"]) != gs.current_node:  # 섬 물건은 그 섬에서만 판다
				continue
			if String(s.get("node", "")) != gs.current_node and not ("market" in fac) and not ShopSupply.town_carries(gs.current_node, reg, String(s["id"])):
				continue
			var lv := int(gs.town_dev.get(String(s.get("node", "")), 0)) + RegionStamps.dev_bonus(reg)
			var lock := "" if lv >= int(s["dev_level"]) else "도시 발전도 %d 필요" % int(s["dev_level"])
			if lock == "" and int(s.get("grade", 0)) > 0 and _t().get("grade_rank_gate", true) and gs.rank < int(s["tier"]):
				lock = "Rank %d 필요" % int(s["tier"])
			_push(out, s["id"], "market", lock)
		var big := "market" in fac
		var half := absi(hash(gs.current_node)) % 2
		var hub := gs.current_node == ShopSupply.HANYANG  # 한양 시전만 전부 판다
		for t in DataDB.table("08_capture_tools.json", "tools"):
			# 4·5등급은 제작으로. 마을은 1·2등급만, 도시도 네 갈래 중 두 갈래씩만
			if int(t["tier"]) > 3 or (not big and int(t["tier"]) > 2) or (not hub and ["yu", "bul", "seon", "mu"].find(String(t.get("family", ""))) % 2 != half):
				continue
			_push(out, t["id"], "market", "" if gs.rank >= int(t["tier"]) else "Rank %d 필요" % int(t["tier"]))
		for g in DataDB.table("06_life_gear.json", "life_gear"):
			if g.has("price") and not g.get("craft_only", false) and (big or int(g.get("tier", 1)) <= 1) and (hub or int(g.get("tier", 1)) <= 1 or absi(hash(gs.current_node + String(g["id"]))) % 2 == 0):
				var need := int(g.get("min_rank", 1))
				_push(out, g["id"], "market", "" if gs.rank >= need else "Rank %d 필요" % need)
	if "yakbang" in fac or "yakryeongsi" in fac or "hyeminseo" in fac:
		var has_yrc := "yakryeongsi" in fac
		for h in DataDB.table("10_herbs.json", "herbs"):
			if String(h["source"]) == "yakbang" and int(h.get("tier", 1)) <= 3:  # 4·5등급은 고급상점·사냥·퀘스트
				var hregs: Array = h.get("regions", [])
				if has_yrc or (reg in hregs) or (hregs.is_empty() and ShopSupply.sells(String(h["id"]))):
					_push(out, h["id"], "yakbang", "")
	for e in DataDB.table("02_equipment.json", "items"):
		var a: Dictionary = e.get("acquire", {})
		var f := String(a.get("facility", ""))
		var town_half := gs.current_node == ShopSupply.HANYANG or not (f == "market" or f == "market5") or absi(hash(gs.current_node + String(e["id"]))) % 2 == 0  # 5일장은 기본 장비를 절반만
		if a.get("type", "") == "shop" and town_half and (f in fac or (f == "market5" and "market" in fac) or (f == "forge" and "forge_basic" in fac and int(e["tier"]) <= 1)):
			var need2 := int(a.get("min_rank", e["tier"]))
			_push(out, e["id"], f, "" if gs.rank >= need2 else "Rank %d 필요" % need2)
	for m2 in DataDB.table("07_mounts.json", "mounts"):
		if m2.get("acquire", {}).get("type", "") != "shop":
			continue
		var seller := String(m2["acquire"].get("facility", "yeokcham"))
		if seller in fac and (seller != "ferry" or SeaSystem.is_port(gs.current_node)):  # 말은 역참, 배는 항구의 나루터(강 나루는 제외)
			var need3 := int(m2.get("min_rank", 1))
			_push(out, m2["id"], seller, "" if gs.rank >= need3 else "Rank %d 필요" % need3)
	for b in DataDB.table("15_recipe_books.json", "books"):
		var sa: Dictionary = b.get("sold_at", {})
		var bf := String(sa.get("facility", ""))
		if sa.is_empty() or not (bf in fac or (bf == "market5" and "market" in fac)):
			continue
		var regs: Array = sa.get("regions", [])
		if not ("*" in regs or reg in regs):
			continue
		var need4 := int(b.get("min_rank", 1))
		var lock4 := "이미 배운 제작법" if Inventory.book_learned(String(b["id"])) else ("" if gs.rank >= need4 else "Rank %d 필요" % need4)
		_push(out, b["id"], bf, lock4)
	if "checkpoint" in fac or "gwana" in fac:
		_push(out, "item_tonghaengjeung", "gwana", "")
	if "temple" in fac:  # 사찰 앞 좌판: 약초 두 가지와 염주
		var near := ShopSupply.stock_of(gs.current_node).keys().filter(func(i): return String(i).begins_with("herb_"))
		near.sort()
		for i in near.slice(0, 2):
			_push(out, i, "temple", "")
		_push(out, "cap_bul_1", "temple", "")
	if "yeokcham" in fac and not market:
		_push(out, "food_geonryang", "yeokcham", "")
	if "luxury" in fac:
		_luxury(out)
	return out


## 고급상점: 한양은 팔도의 상품·진상품, 다른 도시는 그 도의 것 + 도시를 키우면 들어오는 4·5등급
static func _luxury(out: Array) -> void:
	var gs := GameState
	var hanyang := gs.current_node == ShopSupply.HANYANG
	var pid := String(Balance.province_of_node(gs.current_node).get("id", ""))
	for s in DataDB.table("03_specialties.json", "specialties"):
		if String(s["kind"]) == "crafted" or not is_fine(String(s["id"])):
			continue
		if not hanyang and String(Balance.province_of_node(String(s.get("node", ""))).get("id", "")) != pid:
			continue
		var need := int(s.get("tier", 1))
		_push(out, s["id"], "luxury", "" if gs.rank >= need else "Rank %d 필요" % need)
	var dev := int(gs.town_dev.get(gs.current_node, 0))
	for pair in ShopSupply.rare_stock(gs.current_node):
		_push(out, pair[0], "luxury", "" if dev >= int(pair[1]) else "도시 발전 %d단계 필요" % int(pair[1]))


## 포구(해녀·왜관) 진귀 물산: 그 고을의 귀물(rare_stock) + 이 도의 상품·진상품. 기본 물건은 없다
static func waegwan_list() -> Array:
	var out := []
	_pushed = {}
	_luxury(out)
	return out


## 상품·진상품처럼 고급상점에 놓을 만한 특산품인가
static func is_fine(id: String) -> bool:
	var r := DataDB.get_row(id)
	return String(r.get("kind", "")) == "premium" or int(r.get("grade", 0)) > 0


static var _pushed: Dictionary = {}  ## shop_list 중복 방지(목록 선형 검색 대신)


## 하나면 되는 물건: 제작서(읽으면 끝)와 배(한 척만 매어 둔다)
static func one_only(id: String) -> bool:
	return DataDB.sheet_of(id) == "15_recipe_books.json:books" or SeaSystem.is_boat(id)


static func _push(out: Array, id: String, facility: String, lock: String) -> void:
	if _pushed.has(id):
		return
	_pushed[id] = true
	var st := stock_left(id)
	if st > 0 and one_only(id):
		st = 1
		if lock == "" and GameState.count(id) > 0:
			lock = "이미 지니고 있음"
	out.append({"id": id, "name": DataDB.display_name(id), "price": buy_price(id), "facility": facility,
		"lock": lock if st > 0 else "이번 장(5일) 물량 소진", "stock": st})


static func buy(entry: Dictionary, qty: int = 1) -> bool:
	var gs := GameState
	if qty <= 0:
		return false
	if String(entry.get("lock", "")) != "":
		gs.note("구매 불가: " + String(entry["lock"]))
		return false
	var id := String(entry["id"])
	var left := stock_left(id)  # [H1] 목록을 연 때의 스냅샷이 아니라 지금 남은 물량
	if left <= 0:
		gs.note("구매 불가: 이번 장(5일) 물량 소진")
		return false
	qty = mini(qty, left)
	if one_only(id):
		if gs.count(id) > 0:
			gs.note("구매 불가: 이미 지니고 있습니다")
			return false
		qty = 1
	var total := int(entry["price"]) * qty
	if not gs.spend_money(total):
		return false
	gs.add_item(id, qty)
	_take_stock(id, qty)
	if DataDB.sheet_of(id) == "07_mounts.json:mounts" and not SeaSystem.is_boat(id):
		gs.equip(id, "mount")
		gs.mount_stamina = 100.0
	gs.note("구매: %s ×%d (−%d냥)" % [entry["name"], qty, total])
	if DataDB.sheet_of(id) == "15_recipe_books.json:books":
		Inventory.learn_book(id)  # 사서 바로 읽어 익힌다(서책 소모 → 제작법 등록)
	AudioManager.play_sfx("coin")
	gs.bump("buy")
	return true


## 같은 물건 qty 개를 한꺼번에 팔 때 받을 엽전(포화로 개당 값이 내려가는 것까지 포함, 실제 sell()과 같은 계산)
static func sell_quote(id: String, qty: int) -> int:
	var t := 0
	for k in qty:
		t += sell_price(id, k)
	return t


static func can_sell_here() -> bool:
	var fac := _fac()
	return "market" in fac or "market5" in fac or "antique" in fac or "black_market" in fac


static func sell(id: String, qty: int = 1) -> bool:
	var gs := GameState
	if not can_sell_here():
		gs.note("이 고을에는 장터/골동상이 없습니다.")
		return false
	if qty <= 0 or gs.count(id) < qty:
		return false
	var total := 0
	for k in qty:  # 포화: 한 개 팔 때마다 다음 값이 내려감
		total += sell_price(id)
		if DataDB.sheet_of(id) == "03_specialties.json:specialties":
			prune_market_cycles()
			var sk := _sold_key(id)
			gs.market_cycle[sk] = int(gs.market_cycle.get(sk, 0)) + 1
	gs.remove_item(id, qty)
	gs.add_money(total)
	gs.note("매각: %s ×%d (+%d냥)" % [DataDB.display_name(id), qty, total])
	CallingSystem.on_sell(id, total)
	AudioManager.play_sfx("coin")
	gs.bump("sell")
	var mj := String(DataDB.get_row(id).get("mojak_recipe", ""))
	if mj != "" and not (mj in gs.mojak_unlocked):
		gs.mojak_unlocked.append(mj)
		gs.note("%s 단조법 해금 (대장간 모작 단조)" % DataDB.display_name(mj))
	return true


# ------------------------------------------------------------ 무역 퀘스트 (1.8배 + 명성)
## 상태: "" 수락 가능 / accepted 진행 중 / done 완료. 반복 의뢰(repeat)는 다음 장(5일)에 다시 "".
static func quest_state(q: Dictionary) -> String:
	var st := String(GameState.trade_cargo.get(q["id"], ""))
	if st.begins_with("done@"):
		return "" if q.get("repeat", false) and int(st.substr(5)) != market_cycle_id() else "done"
	return st


static func mark_trade_hub_visited(node_id: String) -> void:
	if node_id == "":
		return
	var fac: Array = DataDB.get_row(node_id).get("facilities", [])
	if "market" in fac or "market5" in fac or "gaekju" in fac:
		GameState.visited_trade_hubs[node_id] = true


static func prereq_ok(q: Dictionary) -> bool:
	var pre := String(q.get("prereq_trade", ""))
	if pre == "":
		return true
	return bool(GameState.flags.get("tq_done:" + pre, false)) or String(GameState.trade_cargo.get(pre, "")).begins_with("done")


static func trade_quests_here() -> Array:
	mark_trade_hub_visited(GameState.current_node)
	return DataDB.table("03_specialties.json", "trade_quests").filter(
		func(q): return prereq_ok(q) and ((q["from"] == GameState.current_node and int(q.get("tier", 1)) <= GameState.rank + 1) or q["to"] == GameState.current_node or quest_state(q) == "accepted"))


## 장부 노출용: 직접 방문해 확인한 거점 출발 무역 의뢰 또는 현재 진행 중인 무역 의뢰
static func known_trade_quests() -> Array:
	var gs := GameState
	return DataDB.table("03_specialties.json", "trade_quests").filter(
		func(q): return prereq_ok(q) and (quest_state(q) == "accepted" or (gs.visited_trade_hubs.has(String(q.get("from", ""))) and int(q.get("tier", 1)) <= gs.rank + 1)))


## 의뢰에 대사가 있으면 재생 (accept · deliver_dialogue — 대사 작성 지침의 줄 형식)
static func _quest_talk(q: Dictionary, key: String) -> void:
	var lines: Array = q.get(key, [])
	if not lines.is_empty():
		GameState.request_dialogue({"title": String(q.get("name", "무역 의뢰")), "bg": GameState.current_node, "lines": lines})


static func accept_trade(q: Dictionary) -> bool:
	var gs := GameState
	if not prereq_ok(q):
		gs.note("선행 교역(%s)을 먼저 마쳐야 수락할 수 있습니다." % String(q.get("prereq_trade", "")))
		return false
	if gs.current_node != q["from"]:
		gs.note("출발지(%s)에서만 수락할 수 있습니다." % DataDB.display_name(String(q["from"])))
		return false
	if quest_state(q) != "":
		return false
	gs.trade_cargo[q["id"]] = "accepted"
	gs.bump("trade_accept")
	_quest_talk(q, "accept")
	if q.get("consign", false):  # 보부상 위탁: 화주가 짐을 맡김(배낭 무게에 포함, 되팔 수 없음)
		gs.note("위탁 짐 인수: %s ×%d (무게 %.1f)" % [DataDB.display_name(String(q["item"])), int(q["qty"]), gs.item_weight(String(q["item"])) * int(q["qty"])])
	gs.note("무역 수락: %s — %s ×%d → %s" % [q["name"], DataDB.display_name(String(q["item"])), int(q["qty"]), DataDB.display_name(String(q["to"]))])
	gs.stats_changed.emit()
	return true


static func deliver_trade(q: Dictionary) -> bool:
	var gs := GameState
	if gs.trade_cargo.get(q["id"], "") != "accepted":
		return false
	if gs.current_node != q["to"]:
		gs.note("도착지(%s)에서 납품하세요." % DataDB.display_name(String(q["to"])))
		return false
	if not q.get("consign", false) and not gs.remove_item(String(q["item"]), int(q["qty"])):
		gs.note("납품 물량 부족 (%d 필요)" % int(q["qty"]))
		return false
	var base := float(DataDB.get_row(String(q["item"])).get("base_price", 0))
	var pay := Balance.trade_quest_payout(base, int(q["qty"]), float(q.get("margin", 1.8)))
	pay = int(pay * (1.0 + GameState.life_effect("sang", "trade_money")))
	if gs.class_id == "cls_merchant":
		pay = int(round(float(pay) * 1.15))
		gs.note("★ 보부상 무역 보너스 (+15%)")
	gs.add_money(pay)
	var is_rep := bool(q.get("consign", false)) or bool(q.get("repeat", false))
	var rep := gs.add_reputation(Balance.quest_reward(int(q.get("tier", 1)), "trade", "rep"), DataDB.region_of_node(String(q["to"])), is_rep)
	gs.add_knowledge_xp("sang", int(DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {}).get("trade_complete_sang", 30)))
	gs.trade_cargo[q["id"]] = "done@%d" % market_cycle_id()
	gs.flags["tq_done:" + String(q["id"])] = true
	gs.bump("trade_done")
	_quest_talk(q, "deliver_dialogue")
	gs.note("무역 완료: +%d냥, 명성 +%d" % [pay, rep])
	var rw := String(q.get("reward_item", ""))
	if rw != "" and not gs.has_item(rw):
		gs.add_item(rw)
		gs.note("보상: %s" % DataDB.display_name(rw))
	return true


# ------------------------------------------------------------ 도시 발전도 (최대 5단계)
## 다음 단계 요건: 엽전 + 해당 도(道) 명성. 도 명성은 그 도에서 얻은 1회성 명성만 쌓인다.
static func invest_block(node_id: String) -> String:
	var gs := GameState
	if not DataDB.overview.get("town_dev", {}).get("standing_required", false):
		return ""
	var pv := Balance.province_of_node(node_id)
	if pv.is_empty():
		return ""
	var nxt := int(gs.town_dev.get(node_id, 0)) + 1
	var need := int(ceil(float(Balance.standing_required(pv, nxt)) * (1.0 - dev_aid_of(node_id))))
	var have := int(gs.province_rep.get(pv["id"], 0))
	if have < need:
		return "%s 명성 부족 — %d단계에는 도 명성 %d 필요(현재 %d). 이 도의 유산·퀘스트를 더 찾아보세요." % [pv["name"], nxt, need, have]
	return ""


## 파견 발전 지원: 다음 단계의 엽전 비용과 도 명성 요건을 같은 비율로 덜어 준다 (상한 OutpostSystem.AID_CAP)
static func dev_aid_of(node_id: String) -> float:
	return clampf(float(GameState.dev_aid.get(node_id, 0.0)), 0.0, OutpostSystem.AID_CAP)


static func add_dev_aid(node_id: String, pct: float, cap: float) -> float:
	var v := minf(cap, float(GameState.dev_aid.get(node_id, 0.0)) + pct)
	GameState.dev_aid[node_id] = v
	return v


static func dev_cost(node_id: String, lv: int) -> int:
	return int(round(float(Balance.town_dev_cost(lv)) * (1.0 - dev_aid_of(node_id))))


static func invest_hint(node_id: String) -> String:
	var pv := Balance.province_of_node(node_id)
	var lv := int(GameState.town_dev.get(node_id, 0))
	if lv >= int(DataDB.overview.get("town_dev", {}).get("max", 5)):
		return "최대"
	var aid := dev_aid_of(node_id)
	return "%d/5단계 · 다음 %d냥 · %s 명성 %d/%d%s" % [lv, dev_cost(node_id, lv), pv.get("name", ""), int(GameState.province_rep.get(pv.get("id", ""), 0)),
		int(ceil(float(Balance.standing_required(pv, lv + 1)) * (1.0 - aid))), (" · 파견 지원 −%d%%" % int(round(aid * 100.0))) if aid > 0.0 else ""]
static func invest_town() -> bool:
	var gs := GameState
	var t := gs.current_node
	if String(DataDB.get_row(t).get("type", "")) != "city" and t != gs.home_node:
		gs.note("발전기금 투자는 대도시(감영·유수부)나 거점에서만 가능합니다.")
		return false
	var td: Dictionary = DataDB.overview.get("town_dev", {})
	var lv := int(gs.town_dev.get(t, 0))
	if lv >= int(td.get("max", 5)):
		gs.note("이미 최대 발전도입니다.")
		return false
	var err := invest_block(t)
	if err != "":
		gs.note(err)
		return false
	var cost := dev_cost(t, lv)
	if not gs.spend_money(cost):
		return false
	gs.dev_aid.erase(t)
	gs.town_dev[t] = lv + 1
	var pv := Balance.province_of_node(t)
	if String(pv.get("capital", "")) == t:
		gs.note("【%s 감영】 도 전역 혜택: 매입 −%d%% · 숙박 −%d%% · 역마 −%d%%%s" % [pv["name"], int(Balance.dev_benefit("buy_discount", t) * 100),
			int(Balance.dev_benefit("inn_discount", t) * 100), int(Balance.dev_benefit("fast_travel_discount", t) * 100), " · 감영 중흥(도 명성 +10%)" if lv + 1 >= 5 else ""])
	var rep := gs.add_reputation(int(Balance.town_dev_cost(lv) * float(td.get("rep_ratio", 0.08))), "", true)
	gs.note("%s 발전도 %d → %d (명성 +%d)" % [DataDB.display_name(t), lv, lv + 1, rep])
	return true


# ------------------------------------------------------------ 행단 확장 · 객주 지점 · 일일 경제
static func caravan_tiers() -> Array:
	var ts: Array = DataDB.overview.get("caravan", {}).get("tiers", [])
	if not ts.is_empty():
		return ts
	return [
		{"lv": 0, "name": "도보 행단", "cost": 0, "carry": 0, "speed": 0.0, "upkeep": 0},
		{"lv": 1, "name": "짐꾼 행렬", "cost": 600, "carry": 20, "speed": 0.03, "upkeep": 8},
		{"lv": 2, "name": "우마차 상단", "cost": 1800, "carry": 45, "speed": 0.06, "upkeep": 18},
		{"lv": 3, "name": "쌍마 역마 행렬", "cost": 4500, "carry": 80, "speed": 0.10, "upkeep": 32},
		{"lv": 4, "name": "어명 대행단", "cost": 9500, "carry": 130, "speed": 0.15, "upkeep": 55},
	]


static func caravan_info(lv: int = -1) -> Dictionary:
	var target := GameState.caravan_level if lv < 0 else lv
	var tiers := caravan_tiers()
	return tiers[clampi(target, 0, tiers.size() - 1)] if not tiers.is_empty() else {"lv": 0, "name": "도보 행단", "cost": 0, "carry": 0, "speed": 0.0, "upkeep": 0}


static func upgrade_caravan() -> String:
	var gs := GameState
	var fac := _fac()
	if not ("gaekju" in fac or "yeokcham" in fac):
		return "객주 또는 역참에서만 행단을 확장할 수 있습니다."
	var tiers := caravan_tiers()
	var nxt := gs.caravan_level + 1
	if nxt >= tiers.size():
		return "이미 최고 단계 행단(Lv.%d)입니다." % gs.caravan_level
	var info: Dictionary = tiers[nxt]
	var cost := int(info.get("cost", 0))
	if not gs.spend_money(cost):
		return "엽전 부족 (%d냥 필요)" % cost
	gs.caravan_level = nxt
	gs.note("【행단 확장】 %s (Lv.%d) — 적재 +%d · 속도 +%d%% · 일 유지비 %d냥" % [
		String(info.get("name", "")), nxt, int(info.get("carry", 0)),
		int(round(float(info.get("speed", 0.0)) * 100.0)), int(info.get("upkeep", 0))
	])
	gs.stats_changed.emit()
	return ""


static func can_setup_branch(node_id: String = "") -> String:
	var gs := GameState
	var nid := gs.current_node if node_id == "" else node_id
	var row := DataDB.get_row(nid)
	if String(row.get("type", "")) != "city" or not ("gaekju" in row.get("facilities", [])):
		return "객주가 있는 대도시(감영·유수부)에서만 지점을 설립할 수 있습니다."
	if gs.branches.has(nid):
		return "이미 이 대도시에 지점이 운영 중입니다."
	var cfg: Dictionary = DataDB.overview.get("branches", {})
	var mx := int(cfg.get("max_branches", 8))
	if gs.branches.size() >= mx:
		return "최대 지점 수(%d곳)에 도달했습니다." % mx
	return ""


static func branch_dividend(node_id: String) -> int:
	var cfg: Dictionary = DataDB.overview.get("branches", {})
	var base := int(cfg.get("daily_dividend_base", 65))
	var per_dev := int(cfg.get("dev_bonus_per_lv", 25))
	return base + int(GameState.town_dev.get(node_id, 0)) * per_dev


static func setup_branch(node_id: String = "") -> String:
	var gs := GameState
	var nid := gs.current_node if node_id == "" else node_id
	var err := can_setup_branch(nid)
	if err != "":
		return err
	var cost := int(DataDB.overview.get("branches", {}).get("setup_cost", 3500))
	if not gs.spend_money(cost):
		return "지점 설립 자금 부족 (%d냥 필요)" % cost
	gs.branches[nid] = {"day": gs.day(), "region": DataDB.region_of_node(nid)}
	gs.note("【객주 지점 설립】 %s 지점 개설 (−%d냥 · 일 배당 +%d냥)" % [DataDB.display_name(nid), cost, branch_dividend(nid)])
	gs.stats_changed.emit()
	return ""


static func daily_economy(_d: int) -> void:
	var gs := GameState
	var upkeep := int(caravan_info().get("upkeep", 0))
	if upkeep > 0:
		if gs.money >= upkeep:
			gs.money -= upkeep
		else:
			gs.money = 0
			gs.note("행단 유지비(%d냥)가 부족합니다." % upkeep)
	var div := 0
	for nid in gs.branches.keys():
		div += branch_dividend(String(nid))
	if div > 0:
		gs.money += div
		gs.note("【객주 지점 배당】 %d곳 수익 +%d냥" % [gs.branches.size(), div])
