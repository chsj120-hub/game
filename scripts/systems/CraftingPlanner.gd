class_name CraftingPlanner
extends RefCounted
## 공용 재료군 · 상위 재료 대체 계획 계산기 (GameState 에서 분리).


static func _craft_cfg() -> Dictionary:
	return DataDB.overview.get("crafting", {})


static func _tier(id: String) -> int:
	return int(DataDB.get_row(id).get("tier", 1))


static func material_label(m: Dictionary) -> String:
	if m.has("group"):
		return String(_craft_cfg().get("lines", {}).get(String(m["group"]), {}).get("name", m["group"]))
	return DataDB.display_name(String(m["id"]))


static func _candidate_before(a: String, b: String) -> bool:
	if _tier(a) != _tier(b):
		return _tier(a) < _tier(b)
	return float(GameState.freshness.get(a, 100.0)) < float(GameState.freshness.get(b, 100.0))


## 재료 1줄의 소모 후보 [id…] (우선순위 순) 과 기준 등급
static func material_candidates(m: Dictionary) -> Dictionary:
	var cfg := _craft_cfg()
	var lines: Dictionary = cfg.get("lines", {})
	var nosub: Array = cfg.get("no_substitute", [])
	var exact := ""
	var pool := []
	var base_tier := 99
	if m.has("group"):
		for x in lines.get(String(m["group"]), {}).get("items", []):
			if not (x in nosub):
				pool.append(String(x))
				base_tier = mini(base_tier, _tier(String(x)))
	else:
		exact = String(m["id"])
		base_tier = _tier(exact)
		if GameState.substitute_mode != "off":
			for ln in lines.values():
				if exact in ln.get("items", []):
					for x in ln["items"]:
						var sx := String(x)
						if sx != exact and not (sx in nosub) and not (sx in pool) and _tier(sx) >= base_tier:
							pool.append(sx)
	pool.sort_custom(_candidate_before)
	if exact != "":
		pool.push_front(exact)
	return {"items": pool, "exact": exact, "base_tier": base_tier if base_tier < 99 else 1}


## mats [{id|group, qty}] → {ok, take{id:qty}, subs[{need, used, qty, gap}], missing[{label, have, need}]}
static func material_plan(mats: Array, mult: float = 1.0) -> Dictionary:
	var gs := GameState
	var take := {}
	var subs := []
	var missing := []
	for m in mats:
		var need := maxi(1, int(ceil(int(m["qty"]) * mult)))
		var c := material_candidates(m)
		var left := need
		for xv in c["items"]:
			var x := String(xv)
			if left <= 0:
				break
			var use := mini(gs.count(x) - int(take.get(x, 0)), left)
			if use <= 0:
				continue
			take[x] = int(take.get(x, 0)) + use
			left -= use
			var gap := _tier(x) - int(c["base_tier"])
			if (c["exact"] != "" and x != c["exact"]) or (c["exact"] == "" and gap > 0):
				subs.append({"need": material_label(m), "used": x, "qty": use, "gap": gap})
		if left > 0:
			missing.append({"label": material_label(m), "have": need - left, "need": need})
	return {"ok": missing.is_empty(), "take": take, "subs": subs, "missing": missing}


static func needs_substitute_confirm(plan: Dictionary) -> bool:
	if GameState.substitute_mode != "confirm":
		return false
	var gap_min := int(_craft_cfg().get("confirm_tier_gap", 2))
	for s in plan.get("subs", []):
		if int(s["gap"]) >= gap_min:
			return true
	return false
