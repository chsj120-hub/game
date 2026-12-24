class_name PassSystem
extends RefCounted
## 권역을 넘는 고갯길(지름길) 16곳. 관도로 돌아가는 길과 나란히 있고, 지도에서 고를 때만 지난다.
## 길목에는 한 무리가 지키고 있다. 무리는 주인공 신분이 아니라 고개 등급(tier)에 매이고, 장날(5일)마다 바뀐다.
## 이기면 다음 장날까지 고개가 트이고, 도망치면 떠난 곳으로 밀려난다.
## 자료: 00_overview.json movement.passes · 설명: docs/적_등장_규칙.md 7

const ELEM_KO := {"fire": "불", "water": "물", "wood": "나무", "metal": "쇠", "earth": "흙", "holy": "신성", "yin": "음기"}
const RISK := ["수월함", "알맞음", "벅참", "매우 위험"]

static var _pack_cache: Dictionary = {}  ## "id|장날" -> [적 id]


static func cfg() -> Dictionary:
	return DataDB.overview.get("movement", {}).get("passes", {})


static func row(id: String) -> Dictionary:
	for p in cfg().get("list", []):
		if String(p["id"]) == id:
			return p
	return {}


static func title(id: String) -> String:
	return String(row(id).get("name", "고갯길"))


static func tier(id: String) -> int:
	return int(row(id).get("tier", 1))


static func regions(id: String) -> Array:
	var p := row(id)
	return [DataDB.region_of_node(String(p.get("a", ""))), DataDB.region_of_node(String(p.get("b", "")))]


## 길(legs)에 든 고개 id 들
static func in_legs(legs: Array) -> Array:
	return legs.filter(func(l): return l.has("pass")).map(func(l): return String(l["pass"]))


## 이 권역에서 넘을 수 있는 고개들(소식 묻기용)
static func near(region: String) -> Array:
	return cfg().get("list", []).map(func(p): return String(p["id"])).filter(func(id): return region in regions(id))


## 관도로 돌아가는 길과 나란히 고개가 놓인 구간인가
static func has_pass_beside(leg: Dictionary) -> bool:
	if String(leg.get("kind", "")) != "border" or leg.has("pass"):
		return false
	return DataDB.neighbors(String(leg["from"])).any(func(l): return l.has("pass") and String(l["to"]) == String(leg["to"]))


# ------------------------------------------------------------ 길목의 무리
## 이번 장날에 길목을 지키는 적 id 들. 고개 이름과 장날로만 정해져 어느 쪽에서 와도, 누가 와도 같다
static func pack(id: String) -> Array:
	var key := "%s|%d" % [id, TradeSystem.market_cycle_id()]
	if _pack_cache.has(key):
		return _pack_cache[key]
	var t := tier(id)
	var regs := regions(id)
	var rule := TravelSystem.tier_rule(t, "mountain")
	var pool := DataDB.table("12_enemies.json", "enemies").filter(func(e):
		if int(e.get("boss_tier", 0)) > 0 or absi(int(e["tier"]) - t) > 1:
			return false
		var sc: Dictionary = e.get("spawn_conditions", {})
		var er: Array = sc.get("regions", ["*"])
		var et: Array = sc.get("terrains", [])
		return ("*" in er or er.any(func(x): return x in regs)) and (et.is_empty() or "mountain" in et) \
			and sc.get("nodes", []).is_empty() and sc.get("seasonal_trigger", []).is_empty() and String(sc.get("allowed_time", "ANY")) != "NIGHT_ONLY")
	pool = TravelSystem.early_filter(pool, rule, t)
	var elites := pool.filter(func(e): return String(e.get("enemy_tier", "NORMAL")) == "ELITE")
	var normals := pool.filter(func(e): return String(e.get("enemy_tier", "NORMAL")) != "ELITE")
	var low := normals.filter(func(e): return int(e["tier"]) <= t)
	var ups := normals.filter(func(e): return int(e["tier"]) > t)
	var rng := RandomNumberGenerator.new()  # 게임 난수와 따로: 미리 알려 준 무리와 실제 무리가 같아야 한다
	rng.seed = hash(key)
	var out := []
	if not elites.is_empty() and (normals.is_empty() or rng.randf() < float(cfg().get("elite_chance", 0.15))):
		out.append(elites[rng.randi_range(0, elites.size() - 1)]["id"])
	elif low.is_empty():
		if not ups.is_empty():
			out.append(ups[rng.randi_range(0, ups.size() - 1)]["id"])
	else:
		if not ups.is_empty() and rng.randf() < float(rule.get("over_chance", 0.0)):
			out.append(ups[rng.randi_range(0, ups.size() - 1)]["id"])
		var count := rng.rand_weighted(PackedFloat32Array(rule.get("count", [1, 1, 1]))) + 1
		while out.size() < count:
			out.append(low[rng.randi_range(0, low.size() - 1)]["id"])
	_pack_cache[key] = out
	return out


static func _this_cycle(flag: String) -> bool:
	return int(GameState.flags.get(flag, -1)) == TradeSystem.market_cycle_id()


## 이번 장날에 이미 길목을 튼 고개(싸움 없이 지난다)
static func is_open(id: String) -> bool:
	return _this_cycle("pass_open:" + id)


## 이번 장날의 소식을 들은 고개(적이 보인다)
static func is_known(id: String) -> bool:
	return _this_cycle("pass_known:" + id)


## 이번 길목 싸움의 규칙 {enemy_scale, loot_chance, …}: 고개 등급의 산길 규칙에 미리 해 둔 채비를 더한다
static func fight_rule(id: String) -> Dictionary:
	var rule := TravelSystem.tier_rule(tier(id), "mountain")
	rule["enemy_scale"] = float(rule.get("enemy_scale", 1.0)) * (1.0 - edge(id))
	return rule


## 이겼을 때: 다음 장날까지 고개가 트인다
static func on_cleared(id: String) -> void:
	GameState.flags["pass_open:" + id] = TradeSystem.market_cycle_id()
	GameState.note("%s 길목이 트였습니다 — 다음 장날까지 싸움 없이 지납니다." % title(id))


## 고개를 끝까지 넘었을 때. 처음이면 명성을 얻는다(고개마다 한 번)
static func on_crossed(id: String) -> void:
	if GameState.walked_edges.has("pass:" + id):
		return
	var rep := int(round(Balance.quest_reward(tier(id), "exploration", "rep") * float(cfg().get("first_rep_ratio", 0.5))))
	GameState.note("%s 처음 넘었습니다 — 명성 +%d" % [_eul(title(id)), GameState.add_reputation(rep, GameState.current_region)])


## 고개를 두고 관도로 돌아왔을 때: 장터를 거쳐 온 장삿길이라 그날과 이튿날 특산물을 더 비싸게 판다
static func on_road_taken() -> void:
	GameState.flags["road_trade_until"] = GameState.day() + 1
	GameState.note("관도로 넘어와 장터 소식에 밝다 — 내일까지 특산물 판매가 +%d%%" % roundi(road_trade_bonus() * 100.0))


static func road_trade_bonus() -> float:
	if GameState.day() > int(GameState.flags.get("road_trade_until", -1)):
		return 0.0
	var r: Dictionary = cfg().get("road_trade", {})
	return float(r.get(GameState.class_id, r.get("default", 0.0)))


## 받침에 맞춘 을/를
static func _eul(s: String) -> String:
	var c := s.unicode_at(s.length() - 1)
	return s + ("을" if c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 > 0 else "를")


# ------------------------------------------------------------ 채비
## 시설 메뉴에 붙일 [고개 소식 묻기] 카드(넘을 고개가 없는 고장이면 없음)
static func news_action() -> Array:
	var ids := near(GameState.current_region)
	if ids.is_empty():
		return []
	var left := ids.filter(func(id): return not is_known(id)).size()
	return [{"id": "pass_news", "text": "고개 소식 묻기", "disabled": left == 0,
		"hint": "다음 장날에 새 소식" if left == 0 else "%d분 · 고개 %d곳의 길목 적" % [int(cfg().get("news_minutes", 30)), left]}]


## 소식 창에 보일 줄들(고개마다 어디로 가는지, 무엇이 지키는지)
static func news_entries() -> Array:
	var out := []
	for id in near(GameState.current_region):
		var p := row(id)
		var here: bool = DataDB.region_of_node(String(p["a"])) == GameState.current_region
		var lines := card_lines(id)
		lines.remove_at(lines.size() - 1)  # 채비 줄은 지도에서 길을 고를 때 본다
		out.append({"text": "■ %s\n     %s에서 %s 쪽으로 넘는다\n     %s\n" % ["\n     ".join(lines.slice(0, 1)), DataDB.display_name(String(p["a" if here else "b"])), DataDB.display_name(String(p["b" if here else "a"])), "\n     ".join(lines.slice(1))]})
	return out


## 고개 소식 묻기(주막·거점): 이 권역에서 넘는 고개들의 무리를 안다. 못 하면 사유
static func ask_news() -> String:
	var gs := GameState
	var ids := near(gs.current_region).filter(func(id): return not is_known(id))
	if ids.is_empty():
		return "이 고장 고개 소식은 다 들었다. 다음 장날에 다시 물어보자." if not near(gs.current_region).is_empty() else "이 고장에는 넘어갈 고개가 없다."
	gs.advance_minutes(int(cfg().get("news_minutes", 30)))
	for id in ids:
		gs.flags["pass_known:" + String(id)] = TradeSystem.market_cycle_id()
	gs.note("고개 %d곳의 소식을 들었습니다 — 지도에서 목적지를 고르면 길목의 적이 보입니다." % ids.size())
	gs.stats_changed.emit()
	return ""


## 미리 해 둔 채비로 얻는 이점(적 체력·공격이 이만큼 준다): 고개 소식 + 양쪽 고을에서 답사한 유산
static func edge(id: String) -> float:
	var e := float(cfg().get("news_edge", 0.0)) if is_known(id) else 0.0
	return e + heritage_edge(id)


static func heritage_edge(id: String) -> float:
	return minf(float(cfg().get("heritage_edge_max", 0.0)), float(heritage_seen(id)) * float(cfg().get("heritage_edge_each", 0.0)))


## 고개 양쪽 권역에서 답사한 유산 수(길눈이 밝아진다)
static func heritage_seen(id: String) -> int:
	var regs := regions(id)
	return GameState.heritage_state.keys().filter(func(h): return String(DataDB.get_row(String(h)).get("region", "")) in regs).size()


## "산적 ×2 · 멧돼지(불에 약함)"
static func pack_text(id: String) -> String:
	var n := {}
	for eid in pack(id):
		n[eid] = int(n.get(eid, 0)) + 1
	var out := PackedStringArray()
	for eid in n:
		var e := DataDB.get_row(String(eid))
		var weak := PackedStringArray()
		for k in e.get("res", {}):
			if float(e["res"][k]) < 0.0:
				weak.append(String(ELEM_KO.get(k, k)))
		out.append("%s%s%s" % [DataDB.display_name(String(eid)), " ×%d" % n[eid] if n[eid] > 1 else "", "(%s에 약함)" % "·".join(weak) if not weak.is_empty() else ""])
	return " · ".join(out)


## 지금 가진 것 가운데 이 무리에게 더 잘 듣는 물건 이름(부적·소금 주머니 같은 소모품, 그 종족에 강한 유물)
static func fitting(id: String) -> Array:
	var gs := GameState
	var kinds := {}
	for eid in pack(id):
		kinds[String(DataDB.get_row(String(eid)).get("kind", ""))] = true
	var out := []
	for raw in gs.inventory.keys() + gs.equipped.values():
		var iid := String(raw)
		var r := DataDB.get_row(iid)
		if r.is_empty():
			continue
		var good: Dictionary = r.get("effect", {}).get("kind_mult", {}) if typeof(r.get("effect")) == TYPE_DICTIONARY else {}
		var by_kind: Dictionary = DataDB.skill(String(r.get("passive_skill", ""))).get("effects", {}).get("passive", {}).get("damage_vs", {})
		if kinds.keys().any(func(k): return float(good.get(k, 1.0)) > 1.0 or float(by_kind.get(k, 0.0)) > 0.0):
			var nm := gs.item_display_name(iid)
			if not (nm in out):
				out.append(nm)
	return out


## 싸움에서 쓸 회복 약·음식 수
static func potions() -> int:
	var n := 0
	for raw in GameState.inventory.keys():
		var r := DataDB.get_row(String(raw))
		if String(r.get("_sheet", "")) in ["09_herbal_recipes.json:recipes", "11_food_recipes.json:recipes"] and r.get("effect", {}).has("heal_pct"):
			n += int(GameState.inventory[raw])
	return n


static func risk(id: String) -> String:
	return RISK[clampi(tier(id) - GameState.rank + 1, 0, 3)]


## 지도 카드에 보일 줄들
static func card_lines(id: String) -> PackedStringArray:
	var out := PackedStringArray(["%s · 권장 신분 %d (지금 %d: %s)" % [title(id), tier(id), GameState.rank, risk(id)]])
	if is_open(id):
		out.append("길목이 트여 있어 싸움 없이 지난다")
		return out
	if not is_known(id):
		out.append("길목의 적: 모름 — 주막에서 [고개 소식 묻기]")
	else:
		out.append("길목의 적: " + pack_text(id))
		var fit := fitting(id)
		if not fit.is_empty():
			out.append("잘 듣는 물건: " + ", ".join(PackedStringArray(fit.slice(0, 2))))
	out.append("채비: 음식 %s · 야영 채비 %s · 회복약 %d · 적 약화 %d%%" % ["먹음" if not GameState.food_buff.is_empty() else "없음", "마침" if GameState.field_statuses.has("BUFF_CAMP_READY") else "없음", potions(), roundi(edge(id) * 100.0)])
	return out
