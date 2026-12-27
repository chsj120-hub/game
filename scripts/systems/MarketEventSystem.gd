class_name MarketEventSystem
extends RefCounted
## 26_world_economy.json 기반 세계 교역 시스템:
##  · 무역 장부(GameState.price_ledger): 방문한 장터의 특산물 시세·포화 기록 & 최고 매각 권역 추천
##  · 5일장 시세 변동(GameState.market_booms): 주기별 유행·품귀·풍년 배율
##  · 24절기 대형 장시/축제(seasonal_fairs): 특정 절기·거점 한정 매입 할인 & 매도 보너스
##  · 3대 라이벌 상단(rivals): 주기별 경쟁 납품 계약(송상·만상·내상)


static func doc() -> Dictionary:
	return DataDB.docs.get("26_world_economy.json", {})


static func daily(_d: int) -> void:
	ensure_cycle()


## 현재 5일장 주기(market_cycle_id)에 맞춰 시세 변동 & 라이벌 상단 계약을 결정적으로 갱신
static func ensure_cycle() -> void:
	var d := doc()
	if d.is_empty():
		return
	var gs := GameState
	var cyc := TradeSystem.market_cycle_id()
	if int(gs.rival_state.get("cycle", -1)) == cyc and not gs.market_booms.is_empty():
		return
	var season := gs.season()
	var tpls: Array = d.get("boom_templates", [])
	var pool := []
	for t in tpls:
		var ss: Array = t.get("seasons", [])
		var ok_s := ss.is_empty()
		for s in ss:
			if int(s) == season:
				ok_s = true
				break
		if ok_s:
			pool.append(t)
	if pool.is_empty():
		pool = tpls.duplicate()
	var picked := []
	var used := {}
	var cnt := mini(3, pool.size())
	for i in cnt:
		var idx: int = absi(hash("boom:%d:%d:%d" % [cyc, season, i])) % pool.size()
		for _step in pool.size():
			var cand: Dictionary = pool[idx]
			if not used.has(cand["id"]):
				used[cand["id"]] = true
				var regs: Array = cand.get("target_regions", ["*"])
				var reg := String(regs[absi(hash("reg:%d:%s" % [cyc, cand["id"]])) % regs.size()])
				picked.append({
					"id": cand["id"],
					"name": cand["name"],
					"desc": cand.get("desc", ""),
					"region": reg,
					"match_keywords": cand.get("match_keywords", []),
					"sell_mult": float(cand.get("sell_mult", 1.0)),
					"buy_mult": float(cand.get("buy_mult", 1.0)),
					"cycle": cyc,
				})
				break
			idx = (idx + 1) % pool.size()
	gs.market_booms = picked

	var specs := DataDB.table("03_specialties.json", "specialties")
	var contracts := {}
	for rv in d.get("rivals", []):
		var rid := String(rv["id"])
		var rregs: Array = rv.get("regions", [])
		var tgt_reg := String(rregs[absi(hash("rvr:%d:%s" % [cyc, rid])) % rregs.size()]) if not rregs.is_empty() else "MAP_02"
		var tgt_node := String(rv.get("home_node", ""))
		for n in DataDB.nodes_in(tgt_reg):
			if "market" in n.get("facilities", []) or "market5" in n.get("facilities", []):
				tgt_node = String(n["id"])
				break
		var cand_specs := []
		for sp in specs:
			if String(sp.get("region", "")) != tgt_reg and String(sp.get("kind", "")) != "crafted" and not sp.get("only_here", false):
				cand_specs.append(sp)
		if not cand_specs.is_empty():
			var sp: Dictionary = cand_specs[absi(hash("rvs:%d:%s" % [cyc, rid])) % cand_specs.size()]
			var qty: int = 3 + (absi(hash("rvq:%d:%s" % [cyc, rid])) % 4)
			contracts[rid] = {
				"id": rid,
				"name": rv["name"],
				"region": tgt_reg,
				"node": tgt_node,
				"item_id": sp["id"],
				"qty": qty,
				"reward_mult": float(rv.get("reward_mult", 1.6)),
				"rep_bonus": int(rv.get("rep_bonus", 120)),
				"done": false,
			}
	if DemoMode.on():
		contracts = DemoMode.ORDER.duplicate(true)
		contracts["demo"]["done"] = int(gs.counters.get("rival_done", 0)) > 0
	gs.rival_state = {"cycle": cyc, "contracts": contracts}


static func _matches_boom(item_id: String, boom: Dictionary) -> bool:
	var kws: Array = boom.get("match_keywords", [])
	if kws.is_empty() or "*" in kws:
		return true
	var nm := DataDB.display_name(item_id)
	for kw in kws:
		var ks := String(kw)
		if ks in nm or ks in item_id:
			return true
	return false


## 현재 절기에 열린 대형 장시 목록(node_id 지정 시 해당 거점만)
static func active_fairs(node_id: String = "") -> Array:
	var term := GameState.solar_term()
	var out := []
	for f in doc().get("seasonal_fairs", []):
		if not (term in f.get("solar_terms", [])):
			continue
		if node_id != "" and String(f.get("node", "")) != node_id:
			continue
		out.append(f)
	return out


## 특산물 시세 배율 (활성 시세 변동 + 현재 거점 절기 장시)
static func price_mult(item_id: String, region: String, is_buy: bool = false) -> float:
	if doc().is_empty():
		return 1.0
	ensure_cycle()
	var m := 1.0
	for b in GameState.market_booms:
		var br := String(b.get("region", "*"))
		if (br == "*" or br == region) and _matches_boom(item_id, b):
			m *= float(b.get("buy_mult", 1.0) if is_buy else b.get("sell_mult", 1.0))
	for f in active_fairs(GameState.current_node):
		if is_buy:
			m *= maxf(0.5, 1.0 - float(f.get("buy_discount", 0.0)))
		else:
			m *= (1.0 + float(f.get("sell_bonus", 0.0)))
	return clampf(m, 0.5, 2.2)


## 방문 거점 장터 시세를 무역 장부에 기록
static func record_ledger(node_id: String = "") -> void:
	var gs := GameState
	var nid := node_id if node_id != "" else gs.current_node
	if nid == "":
		return
	var fac: Array = DataDB.get_row(nid).get("facilities", [])
	if not ("market" in fac or "market5" in fac):
		return
	var reg := DataDB.region_of_node(nid)
	if reg == "":
		return
	var entries: Dictionary = gs.price_ledger.get(reg, {"day": gs.day(), "node": nid, "items": {}}).get("items", {})
	var track := {}
	for id in gs.inventory.keys():
		if DataDB.sheet_of(String(id)) == "03_specialties.json:specialties":
			track[String(id)] = true
	for sp in DataDB.table("03_specialties.json", "specialties"):
		if String(sp.get("region", "")) == reg:
			track[String(sp["id"])] = true
	for id in track.keys():
		var item_id := String(id)
		entries[item_id] = {
			"buy": TradeSystem.buy_price(item_id),
			"sell": TradeSystem.sell_price(item_id),
			"sat": TradeSystem.saturation_mult(item_id),
		}
	gs.price_ledger[reg] = {"day": gs.day(), "node": nid, "items": entries}


## 장부 기준 최고 매각 권역 힌트 반환 {region, price, day, node} (보부상 통문 해금 시 팔도 전역 실시간 계산)
static func best_sell_hint(item_id: String) -> Dictionary:
	var best := {}
	var best_p := -1
	if GameState.has_life_passive("pas_sang") and DataDB.sheet_of(item_id) == "03_specialties.json:specialties":
		for rrow in DataDB.regions():
			var reg := String(rrow["id"])
			var p := TradeSystem.sell_price_at(item_id, reg)
			if p > best_p:
				best_p = p
				best = {"region": reg, "price": p, "day": GameState.day(), "node": "", "nationwide": true}
		return best
	for reg in GameState.price_ledger.keys():
		var rec: Dictionary = GameState.price_ledger[reg]
		var it: Dictionary = rec.get("items", {}).get(item_id, {})
		if it.is_empty():
			continue
		var p := int(it.get("sell", 0))
		if p > best_p:
			best_p = p
			best = {"region": String(reg), "price": p, "day": int(rec.get("day", 1)), "node": String(rec.get("node", ""))}
	return best


static func fulfill_rival(rival_id: String) -> String:
	ensure_cycle()
	var gs := GameState
	var contracts: Dictionary = gs.rival_state.get("contracts", {})
	if not contracts.has(rival_id):
		return "계약이 없습니다."
	var c: Dictionary = contracts[rival_id]
	if c.get("done", false):
		return "이번 장(5일)에 이미 납품을 마쳤습니다."
	if gs.current_node != String(c.get("node", "")):
		return "%s 에서만 납품할 수 있습니다." % DataDB.display_name(String(c.get("node", "")))
	var item_id := String(c.get("item_id", ""))
	var qty := int(c.get("qty", 1))
	if not gs.remove_item(item_id, qty):
		return "%s ×%d 부족" % [DataDB.display_name(item_id), qty]
	var base := float(DataDB.get_row(item_id).get("base_price", 20))
	var pay := maxi(20, int(round(base * qty * float(c.get("reward_mult", 1.6)))))
	gs.add_money(pay)
	var rep := gs.add_reputation(int(c.get("rep_bonus", 120)), String(c.get("region", gs.current_region)), true)
	gs.add_knowledge_xp("sang", 40)
	c["done"] = true
	contracts[rival_id] = c
	gs.rival_state["contracts"] = contracts
	AudioManager.play_sfx("coin")
	gs.bump("rival_done")
	gs.note("【%s 납품 경쟁】 %s ×%d 납품 → +%d냥 · 명성 +%d" % [c["name"], DataDB.display_name(item_id), qty, pay, rep])
	gs.stats_changed.emit()
	return ""


## 주민·주막 귀띔용 시세/장시/상단 소식 1줄
static func rumor_line() -> String:
	ensure_cycle()
	var gs := GameState
	var fairs := active_fairs("")
	if not fairs.is_empty():
		var f: Dictionary = fairs[absi(hash("fair:%d:%s" % [gs.day(), gs.current_node])) % fairs.size()]
		return "지금 %s 절기라 %s에서 「%s」 큰 장시가 열렸다오!" % [gs.solar_term(), DataDB.display_name(String(f["node"])), f["name"]]
	if not gs.market_booms.is_empty():
		var b: Dictionary = gs.market_booms[absi(hash("boom:%d:%s" % [gs.day(), gs.current_node])) % gs.market_booms.size()]
		return "%s 쪽 장터 소식에 따르면 「%s」 때문에 %s" % [DataDB.display_name(String(b["region"])), b["name"], b.get("desc", "시세가 요동친다오.")]
	return ""
