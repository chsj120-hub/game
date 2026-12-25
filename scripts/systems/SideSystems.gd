class_name SideSystems
extends RefCounted
## 22 시트 보조 시스템 + 생활 스킬(탐색·채집·사냥).
##  · 김홍도·신윤복 풍속도 화첩 스냅샷  · 관아 현상수배지  · 24절기 세시풍속  · 대동여지도 22첩 목판 탁본


static func _sd() -> Dictionary:
	return DataDB.side_doc


static func _fac() -> Dictionary:
	return DataDB.overview.get("facilities", {})


# ================================================================ 생활 스킬
## [탐색] 반경(15리 + 사 지식×3리 + 행장) 내 은닉 노드 판정. 사 지식 5 '선비의 안목'은 자동 힌트.
## 탐색 반경(리)·발견 확률 — [탐색]과 채집·야영·사냥 발견이 같은 규칙을 쓴다
static func _search_params() -> Dictionary:
	var gs := GameState
	var cfg: Dictionary = _fac().get("search", {})
	var sa := int(gs.party_knowledge().get("sa", 0))
	var radius_li := float(cfg.get("radius_li", 15)) + float(cfg.get("radius_li_per_sa", 3)) * sa
	var h_bonus := float(gs.class_passive().get("heritage_search_bonus", 0.0))
	if h_bonus > 0.0:
		radius_li += 3.0
	for id in gs.life_gear.values():
		radius_li += float(DataDB.skill(String(DataDB.get_row(id).get("skill", ""))).get("effects", {}).get("field_search_radius_li", 0))
	return {"radius_li": radius_li, "ppl": float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0)),
		"chance": float(cfg.get("detect_chance", 0.55)) + float(cfg.get("detect_per_sa", 0.05)) * sa + h_bonus, "hours": float(cfg.get("hours", 1))}


## 현재 노드 주변 은닉지 중 skill 로 찾을 수 있는 것을 확률 판정해 발견
static func _reveal(skill: String, sp: Dictionary) -> Array:
	var gs := GameState
	var here := gs.here_pos()  # 들판(자유 이동)에서도 서 있는 자리 기준
	var reach := float(sp["radius_li"]) * float(sp["ppl"])
	var found := []
	for n in DataDB.nodes_in(gs.current_region):
		if not n.get("hidden", false) or gs.discovered.has(n["id"]):
			continue
		var nid := String(n["id"])
		if here.distance_to(DataDB.node_pos(nid)) > reach or gs.rng.randf() >= float(sp["chance"]):
			continue
		# 반경 안이면 방향 단서 + 소문, 조건·방법이 맞으면 발견 (HiddenSystem). 지도의 '?' 는 직접 걸어가야 찍힌다
		if not HiddenSystem.try_discover(nid, skill, true):
			if skill == "search" or String(HiddenSystem.reqs(nid)["skill"]) == skill:
				HiddenSystem.add_rumor(nid, "살펴보다 알게 된 곳:", here)
			continue
		found.append(nid)
	return found


## 길 위 행동(탐색·채집·사냥) 결과 — 화면 쪽이 아이콘 팝업으로 보여 준다
static var last_report: Dictionary = {}
const FIELD_TIRE := {"search": 3.0, "gather": 6.0, "hunt": 8.0}


static func _report(kind: String, items: Array, minutes: int, lines: Array) -> void:
	var gs := GameState
	var tire: float = float(FIELD_TIRE.get(kind, 3.0))
	gs.fatigue = minf(100.0, gs.fatigue + tire)
	last_report = {"kind": kind, "items": items, "minutes": minutes, "fatigue": tire, "lines": lines}


static func search() -> Array:
	var gs := GameState
	var sp := _search_params()
	var radius_li := float(sp["radius_li"])
	var ppl := float(sp["ppl"])
	var here := gs.here_pos()  # 들판(자유 이동)에서도 서 있는 자리 기준
	var found := _reveal("search", sp)
	gs.add_knowledge_xp("sa", int(DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {}).get("search_sa", 6)))
	RouteQueue.try_rumor_quest("field")
	gs.advance_minutes(int(float(sp["hours"]) * 60))
	_report("search", [], int(float(sp["hours"]) * 60), ["주변 %.0f리를 샅샅이 살폈다." % radius_li] + (found.map(func(i): return "발견: " + DataDB.display_name(String(i))) if not found.is_empty() else ["특별한 것은 눈에 띄지 않았다."]))
	if found.is_empty():
		gs.note("주변 %.0f리를 살폈으나 특별한 것은 없었다." % radius_li)
		var best := ""
		var bd := radius_li * ppl * 1.5
		for n in DataDB.nodes_in(gs.current_region):  # 지식·방법이 맞지 않아 못 찾은 은닉지의 풍문
			if n.get("hidden", false) and not gs.discovered.has(n["id"]) and n.has("discover"):
				var d := here.distance_to(DataDB.node_pos(n["id"]))
				if d < bd:
					bd = d
					best = String(n["id"])
		if best != "":
			gs.note("가까이에 무언가 있는 듯하다. %s" % HiddenSystem.status_text(best))
	return found


## 국가유산 이벤트 노드의 발견 조건: discover{skill: search|gather|camp|hunt, sa: 파티 사(士) 지식 요구}
static func _discover_ok(n: Dictionary, skill: String) -> bool:
	var dc: Dictionary = n.get("discover", {})
	if dc.is_empty():
		return skill == "search"
	if String(dc.get("skill", "search")) != skill:
		return false
	return int(GameState.party_knowledge().get("sa", 0)) >= int(dc.get("sa", 0))


## [채집]·[야영]·[사냥]으로만 드러나는 은닉지(약초 캐다 발견한 폐사지 등). 반경·확률은 [탐색]과 같음
static func reveal_by_skill(skill: String) -> Array:
	return _reveal(skill, _search_params())


## [채집] 권역·절기 기반 약초/구황 식물 (농 지식 수확 보너스)
static func gather() -> Array:
	var gs := GameState
	var cfg: Dictionary = _fac().get("gather", {})
	var pool := []
	for h in DataDB.table("10_herbs.json", "herbs"):
		var regs: Array = h.get("regions", [])
		if String(h.get("source", "")) == "gather" and ("*" in regs or gs.current_region in regs) and int(h["tier"]) <= gs.rank + 1:
			pool.append(h["id"])
		elif String(h.get("source", "")) == "yakbang" and int(h["tier"]) == 1:
			pool.append(h["id"])
	for f in DataDB.table("04_food_staples.json", "foods"):
		var regs2: Array = f.get("regions", [])
		if String(f.get("kind", "")) == "forage" and ("*" in regs2 or gs.current_region in regs2) and int(f.get("tier", 1)) <= gs.rank + 1:
			pool.append(f["id"])
	for m in DataDB.table("05_materials.json", "materials"):
		if String(m.get("kind", "")) == "daily_gather":
			var regs3: Array = m.get("regions", ["*"])
			if "*" in regs3 or gs.current_region in regs3:
				pool.append(m["id"])
	if gs.season() == 3:  # 겨울엔 구황·세시 채집 위주
		pool = pool.filter(func(id): return DataDB.sheet_of(id) == "04_food_staples.json:foods" or String(DataDB.get_row(String(id)).get("kind", "")) == "daily_gather")
	var y: Array = cfg.get("yield", [1, 3])
	var g_bonus := 1.0 + gs.life_effect("nong", "gather_yield") + float(gs.class_passive().get("gather_yield_bonus", 0.0))
	var n := int(round(gs.rng.randi_range(int(y[0]), int(y[1])) * g_bonus))
	if gs.has_life_passive("pas_nong") and gs.rng.randf() < 0.2:
		n *= 2
	var got := []
	# 활성 세시·일상(daily_custom) 의뢰가 있으면 해당 권역 채집 시 필요 재료 1개 확정 보충
	for rcp in DataDB.docs.get("24_story.json", {}).get("daily_crafting_recipes", []):
		var qid := String(rcp.get("quest_id", ""))
		if qid == "" or not gs.active_quests.has(qid):
			continue
		var rreg := String(rcp.get("region", ""))
		if rreg != "" and rreg != gs.current_region:
			continue
		for inp in rcp.get("inputs", []):
			var iid := String(inp.get("id", ""))
			if iid != "" and DataDB.has(iid) and gs.count(iid) < int(inp.get("qty", 1)):
				gs.add_item(iid)
				got.append(iid)
				break
	var far := []  # 다른 권역 산물 — 낮은 확률로 섞여 나온다
	for h2 in DataDB.table("10_herbs.json", "herbs"):
		var rg: Array = h2.get("regions", [])
		if String(h2.get("source", "")) == "gather" and not rg.is_empty() and not ("*" in rg) and not (gs.current_region in rg) and int(h2["tier"]) <= gs.rank + 1:
			far.append(h2["id"])
	for i in n:
		if pool.is_empty():
			break
		var id: String = pool[gs.rng.randi_range(0, pool.size() - 1)]
		if not far.is_empty() and gs.rng.randf() < 0.12:
			id = String(far[gs.rng.randi_range(0, far.size() - 1)])
		gs.add_item(id)
		got.append(id)
	gs.add_knowledge_xp("nong", int(DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {}).get("gather_nong", 8)))
	gs.advance_minutes(int(float(cfg.get("hours", 2)) * 60))
	_report("gather", got, int(float(cfg.get("hours", 2)) * 60), ["풀숲과 나무 밑을 뒤져 캐고 주웠다." if got.size() > 0 else "한참 뒤졌지만 빈손이다."])
	gs.note("채집: " + (", ".join(PackedStringArray(got.map(func(x): return DataDB.display_name(String(x))))) if got.size() > 0 else "빈손"))
	return got


## 지역 가중 무작위 뽑기: 이 권역 산물이면 가중 4, 권역 제한이 없으면 2, 다른 권역 산물이면 1 (확률이니 타지 물건도 나올 수 있다)
static func _pick_weighted(ids: Array) -> String:
	var gs := GameState
	var total := 0.0
	var ws := []
	for id in ids:
		var regs: Array = DataDB.get_row(String(id)).get("regions", [])
		var w := 2.0 if regs.is_empty() or "*" in regs else (4.0 if gs.current_region in regs else 1.0)
		ws.append(w)
		total += w
	var roll := gs.rng.randf() * total
	for i in ids.size():
		roll -= float(ws[i])
		if roll <= 0.0:
			return String(ids[i])
	return "" if ids.is_empty() else String(ids[ids.size() - 1])


## 적 처치 추가 전리품 — 고정 드롭 말고도 재료·약초(등급 ≤ 적 등급)가 낮은 확률로 더 나온다. 상점이 없는 지역 재료·희귀 재료 포함, 지역 산물 우선.
static func bonus_drop(enemy: Dictionary, sure: bool = false) -> String:
	var gs := GameState
	var tier := int(enemy.get("tier", 1))
	var chance := 0.10 + 0.04 * tier + (0.25 if int(enemy.get("boss_tier", 0)) > 0 else 0.0)
	if not sure and gs.rng.randf() > chance:
		return ""
	# 그 지역 산지의 귀한 것(3등급 이상: 고동·철광석·약초·맹수 고기 등)을 절반쯤은 먼저 노린다 — 지역 보스·정예를 잡는 보람
	var reach := tier + (1 if int(enemy.get("boss_tier", 0)) > 0 else 0)
	var local := []
	for src in [["05_materials.json", "materials"], ["10_herbs.json", "herbs"], ["04_food_staples.json", "foods"]]:
		for r in DataDB.table(src[0], src[1]):
			var regs: Array = r.get("regions", [])
			var rt := int(r.get("tier", 1))
			if regs.is_empty() or "*" in regs or not (gs.current_region in regs) or rt < 3 or rt > reach:
				continue
			if src[0] == "04_food_staples.json" and String(enemy.get("kind", "")) != "beast":
				continue
			if src[0] == "05_materials.json" and String(r.get("kind", "")) == "daily_gather":
				continue
			local.append(String(r["id"]))
	if not local.is_empty() and gs.rng.randf() < 0.5:
		return String(local[gs.rng.randi_range(0, local.size() - 1)])
	var pool := []
	for m in DataDB.table("05_materials.json", "materials"):
		if String(m["id"]).begins_with("mat_") and String(m.get("kind", "")) != "daily_gather" and int(m["tier"]) >= 2 and int(m["tier"]) <= tier:
			pool.append(String(m["id"]))
	for h in DataDB.table("10_herbs.json", "herbs"):
		if int(h["tier"]) >= 2 and int(h["tier"]) <= tier:
			pool.append(String(h["id"]))
	return _pick_weighted(pool)


## 산길에서 이겼을 때의 덤: 물리친 적 가운데 가장 높은 등급(적어도 2등급)까지의 재료·약초 하나, 그 고장 산물 우선
static func mountain_spoil(defeated: Array) -> String:
	var top := 2
	for row in defeated:
		top = maxi(top, int(row.get("tier", 1)))
	return bonus_drop({"tier": top}, true)


## [사냥] 맹수 조우 웨이브 반환 (전투는 UI 가 시작)
static func hunt_waves() -> Array:
	var gs := GameState
	gs.advance_minutes(int(float(_fac().get("hunt", {}).get("hours", 3)) * 60))
	var beasts := []
	for e in DataDB.table("12_enemies.json", "enemies"):
		if String(e.get("kind", "")) == "beast" and int(e.get("boss_tier", 0)) == 0 and int(e["tier"]) <= gs.rank + 1:
			var regs: Array = e.get("spawn_conditions", {}).get("regions", ["*"])
			if "*" in regs or gs.current_region in regs:
				beasts.append(e)
	beasts = TravelSystem.early_filter(beasts, TravelSystem.early_rule(Vector2.INF, "hunt")).map(func(e): return e["id"])  # 신분 1·2에는 윗등급 정예 짐승을 뺀다
	if beasts.is_empty() or gs.rng.randf() > float(_fac().get("hunt", {}).get("encounter_beast_chance", 0.6)):
		var got := _hunt_game()
		gs.add_item(got)
		var hunt_items := [got]
		var hh := []  # 사냥 약재(녹용·우황·사향 등) — 지역 우선, 타지 것도 가능
		for h3 in DataDB.table("10_herbs.json", "herbs"):
			if String(h3.get("source", "")) == "hunt" and int(h3["tier"]) <= gs.rank + 1:
				hh.append(String(h3["id"]))
		if not hh.is_empty() and gs.rng.randf() < 0.12:
			var hid := _pick_weighted(hh)
			gs.add_item(hid)
			hunt_items.append(hid)
			gs.note("사냥: %s도 얻었다." % DataDB.display_name(hid))
		gs.add_knowledge_xp("nong", int(DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {}).get("hunt_nong", 12)))
		gs.note("사냥: %s을(를) 얻었다." % DataDB.display_name(got))
		_report("hunt", hunt_items, int(float(_fac().get("hunt", {}).get("hours", 3)) * 60), ["짐승의 자취를 따라가 사냥감을 잡았다."])
		return []
	return [[beasts[gs.rng.randi_range(0, beasts.size() - 1)]]]


## 맹수와 마주치지 않은 사냥의 수렵육 — 신분 Rank 이하 등급, 낮은 등급일수록 흔함(가중치 2^(Rank−등급)), 권역 한정(regions) 반영
static func _hunt_game() -> String:
	var gs := GameState
	var pool := []
	var total := 0.0
	for f in DataDB.table("04_food_staples.json", "foods"):
		var regs: Array = f.get("regions", ["*"])
		if String(f.get("kind", "")) != "game" or int(f["tier"]) > gs.rank:
			continue
		var w := pow(2.0, gs.rank - int(f["tier"]))
		if not ("*" in regs or gs.current_region in regs):
			w *= 0.2  # 다른 권역 짐승도 드물게
		pool.append([String(f["id"]), w])
		total += w
	var roll := gs.rng.randf() * total
	for p in pool:
		roll -= float(p[1])
		if roll <= 0.0:
			return String(p[0])
	return "food_hare"


# ================================================================ 화첩
static func hwacheop_available() -> Array:
	var gs := GameState
	var n := DataDB.get_row(gs.current_node)
	var out := []
	if gs.rank < 2 and int(gs.counters.get("heritage", 0)) < 1:  # 화첩은 신분이 오르거나 첫 답사를 마친 뒤에 열린다
		return out
	var hs: Array = DataDB.heritages_at(gs.current_node)
	if not hs.is_empty() and not hs.any(func(h): return gs.heritage_state.has(String(h["id"]))):
		return out  # 유산이 있는 곳은 그곳을 답사해 본 뒤에야 화첩에 담을 장면이 눈에 들어온다
	for sc in _sd().get("hwacheop", {}).get("scenes", []):
		if not hwacheop_here(sc, gs.current_node):
			continue
		var key := String(sc["id"])
		if sc.get("repeatable_per_node", false):
			key = "%s@%s" % [sc["id"], gs.current_node]
		if gs.hwacheop.has(key):
			continue
		var t: Dictionary = sc.get("trigger", {})
		if t.has("facility") and not (String(t["facility"]) in n.get("facilities", [])):
			continue
		if t.has("node_type") and String(n.get("type", "")) != String(t["node_type"]):
			continue
		if t.has("solar_terms") and not (gs.solar_term() in t["solar_terms"]):
			continue
		if String(t.get("time", "")) == "NIGHT" and not gs.is_night():
			continue
		if String(t.get("time", "")) == "DAY" and gs.is_night():
			continue
		out.append({"key": key, "scene": sc})
	return out


const HW_COST := 30       ## 화첩 한 장면을 그려 남기는 종이·물감값(냥)
const HW_MINUTES := 120   ## 그리는 데 드는 시간(분)


## 화첩은 전국에 흩어져 있다 — 한 장면은 어느 고을에서나 보이는 게 아니라 정해진 몇몇 거점에서만 그릴 수 있다
static func hwacheop_here(sc: Dictionary, node_id: String) -> bool:
	return absi(hash(String(sc.get("id", "")) + "@" + node_id)) % 100 < 14


## 그려 남기기. 종이·물감값과 시간이 든다. 못 하면 false
static func take_snapshot(entry: Dictionary) -> bool:
	var gs := GameState
	var hw: Dictionary = _sd().get("hwacheop", {})
	if gs.money < HW_COST:
		gs.note("화첩에 옮길 종이와 물감값(%d냥)이 모자랍니다." % HW_COST)
		return false
	gs.add_money(-HW_COST)
	gs.advance_minutes(HW_MINUTES)
	gs.hwacheop[String(entry["key"])] = gs.day()
	var r: Dictionary = hw.get("reward", {})
	for k in r.get("knowledge_xp", {}).keys():
		gs.add_knowledge_xp(k, int(r["knowledge_xp"][k]))
	# 명성은 화첩을 남긴 것만으로는 오르지 않는다 — 화첩 완성(완결 보너스)이나 퀘스트 보고로만
	var sc: Dictionary = entry["scene"]
	if String(DataDB.get_row(gs.current_node).get("type", "")) == "scenic":  # 팔도 절경: 최대 HP 영구 가산
		var cap := float(DataDB.classes_doc.get("hp_cap", 250))
		if gs.hp_max() < cap:
			gs.permanent_hp += int(DataDB.classes_doc.get("permanent_hp_per_scenic", 1))
			gs.note("%s — 최대 체력 영구 +1" % ("옛사람의 자취" if TravelogueSystem.is_historic(gs.current_node) else "절경의 기운"))
		gs.fatigue = 0.0
	gs.note("화첩 기록: 「%s」(%s)" % [sc["title"], sc["painter"]])
	var total := 0
	for s in hw.get("scenes", []):
		if not s.get("repeatable_per_node", false):
			total += 1
	var have := gs.hwacheop.keys().filter(func(k): return not ("@" in String(k))).size()
	if have >= total and not gs.hwacheop.has("_complete"):
		gs.hwacheop["_complete"] = gs.day()
		gs.add_reputation(int(hw.get("complete_bonus", {}).get("reputation", 0)), gs.current_region)
		gs.note("화첩 완성! 칭호 「%s」" % hw.get("complete_bonus", {}).get("title", ""))
	return true


# ================================================================ 현상수배
## 현상수배·토벌 청부에 붙일 적: 신분 1·2(wanted_cap)는 신분 이하만, 그 위로는 산길에서 실제로 만날 수 있는 적만
static func _wanted_pool(pool: Array) -> Array:
	if bool(TravelSystem.early_rule().get("wanted_cap", false)):
		return pool.filter(func(e): return int(e["tier"]) <= GameState.rank)
	var rule := TravelSystem.early_rule(Vector2(-1.0e6, -1.0e6), "mountain")  # 시작 고장 둘레 값이 섞이지 않게 먼 자리로 본다
	return TravelSystem.early_filter(pool, rule) if rule.has("over_chance") else pool


## 이 권역의 길에서 지금 신분으로 실제로 만날 수 있는 적. 특정 지점·절기에만 나오는 적과 물길에서만 나오는 적은 뺀다
static func _local_enemies() -> Array:
	var reg := GameState.current_region
	var far := Vector2(-1.0e6, -1.0e6)  # 시작 고장 둘레 값이 섞이지 않게 먼 자리로 본다
	var rules := {}
	for t in ["mountain", "road", "trail"]:
		rules[t] = [TravelSystem.threat_rank(t), TravelSystem.early_rule(far, t)]
	return DataDB.table("12_enemies.json", "enemies").filter(func(e):
		var sc: Dictionary = e.get("spawn_conditions", {})
		var regs: Array = sc.get("regions", ["*"])
		if int(e.get("boss_tier", 0)) > 0 or not ("*" in regs or reg in regs) or not sc.get("nodes", []).is_empty() or not sc.get("seasonal_trigger", []).is_empty():
			return false
		var terrs: Array = sc.get("terrains", [])
		for t in rules.keys():
			if not (terrs.is_empty() or t in terrs or (t == "road" and "village_outskirt" in terrs)):
				continue
			var tr := int(rules[t][0])
			if absi(int(e["tier"]) - tr) <= 1 and not TravelSystem.early_filter([e], rules[t][1], tr).is_empty():
				return true
		return false)


## 수배·토벌에 붙일 적: 이 권역에 사는 신분 lo~hi 등급. 셋이 안 되면 아래 등급까지 넓힌다
static func _hunt_targets(lo: int, hi: int) -> Array:
	var all := _wanted_pool(_local_enemies().filter(func(e): return int(e["tier"]) <= hi))
	var pool := all.filter(func(e): return int(e["tier"]) >= lo)
	while pool.size() < 3 and lo > 1:
		lo -= 1
		pool = all.filter(func(e): return int(e["tier"]) >= lo)
	return pool


## 그 적이 나오는 곳을 쉬운 말로: "밤에 산길에서 만날 수 있다."
static func enemy_where(id: String) -> String:
	var sc: Dictionary = DataDB.get_row(id).get("spawn_conditions", {})
	var terrs: Array = sc.get("terrains", [])
	var at := []
	for p in [["mountain", "산길"], ["road", "큰길"], ["trail", "오솔길"], ["village_outskirt", "마을 어귀"], ["water", "물가"]]:
		if p[0] in terrs:
			at.append(p[1])
	return "%s%s에서 만날 수 있다." % ["밤에 " if String(sc.get("allowed_time", "ANY")) == "NIGHT_ONLY" else "", "·".join(at) if not at.is_empty() else "길"]


## 이 권역에서 찾고 있는 적(맡은 토벌 청부 + 현상수배). 소문을 따라가는 셈이라 길에서 조금 더 자주 만난다
static func wanted_ids() -> Array:
	var gs := GameState
	var out := []
	for b in gs.bounties:
		if String(b.get("region", "")) == gs.current_region and int(b["killed"]) < int(b["count"]):
			out.append(TravelSystem._base_of(DataDB.get_row(String(b["enemy"]))))
	for c in gs.board_commissions:
		if String(c.get("kind", "")) == "hunt_bounty" and bool(c.get("accepted", false)) and String(c.get("region", "")) == gs.current_region and int(c.get("progress", 0)) < int(c.get("need", 1)):
			out.append(TravelSystem._base_of(DataDB.get_row(String(c["target_id"]))))
	return out


## 옆 권역으로 옮겨 와 갈아 붙여야 할 수배가 있는가(한 마리도 못 잡은 것만)
static func bounties_stale() -> bool:
	return GameState.bounties.any(func(b): return int(b["killed"]) == 0 and String(b.get("region", "")) != GameState.current_region)


static func refresh_bounties() -> void:
	var gs := GameState
	var cfg: Dictionary = _sd().get("bounty", {})
	gs.bounties = gs.bounties.filter(func(b): return int(b["expire"]) > gs.day() and not b.get("done", false) and (int(b["killed"]) > 0 or String(b.get("region", "")) == gs.current_region))
	var tw: Array = cfg.get("tier_window", [-1, 1])
	var pool := _hunt_targets(gs.rank + int(tw[0]), gs.rank + int(tw[1]))
	var kc: Array = cfg.get("kill_count", [1, 3])
	while gs.bounties.size() < int(cfg.get("board_size", 3)):
		pool = pool.filter(func(p): return not gs.bounties.any(func(b): return String(b["enemy"]) == String(p["id"])))
		if pool.is_empty():
			break
		var e: Dictionary = pool[gs.rng.randi_range(0, pool.size() - 1)]
		var n := gs.rng.randi_range(int(kc[0]), int(kc[1])) if String(e.get("enemy_tier", "NORMAL")) != "ELITE" else 1  # 정예는 드물어 한 마리만
		var mult := sqrt(float(n))
		gs.bounties.append({"id": "bt_%d_%d" % [gs.day(), gs.rng.randi()], "enemy": e["id"], "region": gs.current_region, "count": n, "killed": 0,
			"rep": int(Balance.quest_reward(int(e["tier"]), "bounty", "rep") * mult),
			"money": int(Balance.quest_reward(int(e["tier"]), "bounty", "money") * mult),
			"expire": gs.day() + int(cfg.get("expire_days", 15))})
	gs.bounty_refresh_day = gs.day()


static func on_kill(enemy_id: String) -> void:
	var gs := GameState
	var base := TravelSystem._base_of(DataDB.get_row(enemy_id))  # 붉은 호랑이도 호랑이로 친다
	for b in gs.bounties:
		if TravelSystem._base_of(DataDB.get_row(String(b["enemy"]))) == base and not b.get("done", false):
			b["killed"] = int(b["killed"]) + 1
	for c in gs.board_commissions:
		if String(c.get("kind", "")) == "hunt_bounty" and bool(c.get("accepted", false)) and not bool(c.get("done", false)):
			if TravelSystem._base_of(DataDB.get_row(String(c.get("target_id", "")))) == base:
				c["progress"] = mini(int(c.get("need", 1)), int(c.get("progress", 0)) + 1)


static func on_visit_node(node_id: String) -> void:
	var gs := GameState
	for c in gs.board_commissions:
		if String(c.get("kind", "")) == "consign_haul" and can_complete_commission(c):
			complete_commission(String(c["id"]))  # 짐은 닿은 자리에서 넘기고 바로 삯을 받는다
			continue
		if String(c.get("kind", "")) == "escort_patrol" and bool(c.get("accepted", false)) and not bool(c.get("done", false)):
			if String(c.get("target_id", "")) == node_id:
				c["progress"] = int(c.get("need", 1))
				gs.note("【순찰 완료】 %s 순찰 확인 — 관아 게시판에서 보고하세요." % DataDB.display_name(node_id))


static func _make_commission(board: String, kind: String, cfg: Dictionary, seq: int) -> Dictionary:
	var gs := GameState
	var reg := gs.current_region
	var tdef: Dictionary = cfg.get("types", {}).get(kind, {})
	var job := {}
	match kind:
		"hunt_bounty":
			job = _job_hunt_bounty()
		"escort_patrol":
			job = _job_escort_patrol(reg)
		"official_supply":
			job = _job_official_supply()
		"gather_herb":
			job = _job_gather_herb()
		"cook_brew":
			job = _job_cook_brew()
		"hunt_game":
			job = _job_hunt_game()
		"craft_order":
			job = _job_craft_order()
		"local_trade":
			job = _job_local_trade(reg)
		"consign_haul":
			job = _job_consign_haul(reg)
	var target_tier := int(job.get("target_tier", 1))
	var need := int(job.get("need", 1))
	var base_rep := int(Balance.quest_reward(target_tier, "bounty", "rep"))
	var base_mon := int(Balance.quest_reward(target_tier, "bounty", "money"))
	var qty_mult := sqrt(float(maxi(1, need))) * float(job.get("pay_scale", 1.0))
	var season := gs.season()
	var lines: Array = tdef.get("lines", []).filter(func(l): return not l.has("seasons") or l["seasons"].any(func(x): return int(x) == season))
	var opening := "" if lines.is_empty() else String(lines[gs.rng.randi_range(0, lines.size() - 1)]["t"]) + " "
	# 급한 청부: 기한이 짧은 대신 삯이 후하다. 그 안에 다녀올 수 있는 일에만 붙인다(way = 가는 날수)
	var urgent := gs.rng.randf() < float(cfg.get("urgent_chance", 0.0)) and float(job.get("way", 0.0)) * 2.0 <= int(cfg.get("urgent_days", 6)) - 1
	var bonus := float(cfg.get("urgent_mult", 1.25)) if urgent else 1.0
	if urgent:
		opening += "%d일 안에 끝내 주면 웃돈을 얹어 준다고 한다. " % int(cfg.get("urgent_days", 6))
	return {
		"load_weight": float(job.get("load_weight", 0.0)),
		"item": String(job.get("item", "")),
		"id": "bc_%s_%s_%d_%d" % [reg, kind, gs.day(), seq],
		"board": board,
		"region": reg,
		"kind": kind,
		"kind_name": String(tdef.get("name", kind)),
		"hero_bonus_class": String(tdef.get("hero_bonus_class", "")),
		"title": ("[급함] " if urgent else "") + String(job.get("title", "")),
		"desc": opening + String(job.get("desc", "")),
		"target_id": job.get("target_id", ""),
		"target_tier": target_tier,
		"need": need,
		"progress": 0,
		"accepted": false,
		"done": false,
		"rep": maxi(15, int(round(float(base_rep) * float(tdef.get("rep_mult", 0.45)) * qty_mult))),
		"money": int(round(maxf(35.0, maxf(float(base_mon) * float(tdef.get("money_mult", 0.75)) * qty_mult, float(job.get("cost", 0.0)) * need * COST_MARGIN)) * bonus)) + int(job.get("fare", 0)),
		"xp_key": String(tdef.get("xp_key", "sa")),
		"xp_val": 12 + target_tier * 5,
		"expire": gs.day() + (int(cfg.get("urgent_days", 6)) if urgent else maxi(int(cfg.get("expire_days", 10)), ceili(float(job.get("way", 0.0)) * 2.0) + 1 if float(job.get("way", 0.0)) < 90.0 else 0)),
	}


const COST_MARGIN := 1.2  ## 납품 청부의 삯은 물건을 사서 낼 때 드는 값의 이만큼은 된다(밑지지 않게)


## 기한 안에 다녀올 수 있는 거점들 [[거점, 가는 날수]], 가까운 순서. 하루는 볼일 보는 몫으로 남긴다
static func _near_nodes(limit: float = 0.0) -> Array:
	if limit <= 0.0:
		limit = (int(_sd().get("board_commissions", {}).get("expire_days", 10)) - 1) / 2.0
	var days := TravelSystem.days_from(GameState.current_node, limit)
	var out := []
	for nid in days:
		var n := DataDB.get_row(String(nid))
		if String(nid) != GameState.current_node and not bool(n.get("hidden", false)):
			out.append([n, float(days[nid])])
	out.sort_custom(func(a, b): return a[1] < b[1])
	return out


## 그 고을 가게가 이 물건을 파는가. TradeSystem.shop_list 의 재료·식재·약재·특산물 조건과 같다
static func _node_sells(n: Dictionary, row: Dictionary) -> bool:
	var fac: Array = n.get("facilities", [])
	var nid := String(n["id"])
	var id := String(row["id"])
	var reg := DataDB.region_of_node(nid)
	var regs: Array = row.get("regions", [])
	var sheet := DataDB.sheet_of(id)
	if sheet == "10_herbs.json:herbs":
		if not ("yakbang" in fac or "yakryeongsi" in fac or "hyeminseo" in fac) or String(row.get("source", "")) != "yakbang" or int(row.get("tier", 1)) > 3:
			return false
		return "yakryeongsi" in fac or reg in regs or (regs.is_empty() and ShopSupply.stock_of(nid).has(id))
	if not ("market" in fac or "market5" in fac):
		return false
	var carries := "market" in fac or ShopSupply.town_carries(nid, reg, id)
	if sheet == "03_specialties.json:specialties":
		var open := int(GameState.town_dev.get(String(row.get("node", "")), 0)) + RegionStamps.dev_bonus(reg) >= int(row.get("dev_level", 0)) and (int(row.get("grade", 0)) == 0 or GameState.rank >= int(row["tier"]))
		return open and String(row["region"]) == reg and String(row["kind"]) != "crafted" and (String(row.get("node", "")) == nid or carries)
	if regs.is_empty():
		return ShopSupply.stock_of(nid).has(id)
	return reg in regs and int(row.get("tier", 1)) <= 3 and carries


## 이 고을에는 없고 다녀올 수 있는 고을에서 파는 물건만 [[행, 가장 가까운 파는 고을, 가는 날수]]. 신분에 맞는 등급이 있으면 그것부터
static func _buyable_nearby(rows: Array, limit: float = 0.0) -> Array:
	var gs := GameState
	var here := DataDB.get_row(gs.current_node)
	var near := _near_nodes(limit)
	var out := []
	for r in rows:
		if int(r.get("tier", 1)) > gs.rank or _node_sells(here, r):
			continue
		for n in near:
			if _node_sells(n[0], r):
				out.append([r, DataDB.display_name(String(n[0]["id"])), n[1]])
				break
	return _fit_rank(out)


## [[행, …]] 가운데 신분 −1등급 이상을 먼저 쓰고, 셋이 안 되면 한 등급씩 내려간다
static func _fit_rank(list: Array) -> Array:
	var lo := maxi(1, GameState.rank - 1)
	var pool := list.filter(func(p): return int(p[0].get("tier", 1)) >= lo)
	while pool.size() < 3 and lo > 1:
		lo -= 1
		pool = list.filter(func(p): return int(p[0].get("tier", 1)) >= lo)
	return pool


static func _draw(pool: Array) -> Array:
	return pool[GameState.rng.randi_range(0, pool.size() - 1)]


static func _knows_book(book: String) -> bool:
	return book == "" or GameState.has_item(book) or Inventory.book_learned(book)


## 만들 줄 아는 것을 먼저 고른다. 아는 것이 없으면 아무거나 내고, 필요한 책을 글에 적는다
static func _known_first(rows: Array) -> Dictionary:
	var fit := _fit_rank(rows.filter(func(r): return _knows_book(String(_book_of(r)))).map(func(r): return [r]))
	if fit.is_empty():
		fit = _fit_rank(rows.map(func(r): return [r]))
	return _draw(fit)[0]


## 하나를 만드는 재료값. 묶음 재료(곡식 아무거나 등)는 그 묶음에서 가장 싼 것으로 친다. 완제품 값보다 비싸게는 보지 않는다
static func _make_cost(r: Dictionary) -> float:
	var sum := 0.0
	for m in r.get("ingredients", r.get("craft", {}).get("materials", [])):
		var unit := 0.0
		if m.has("id"):
			unit = TradeSystem.buy_price(String(m["id"]))
		else:
			var cheap := DataDB.table("04_food_staples.json", "foods").filter(func(f): return String(f.get("group", f.get("kind", ""))) == String(m.get("group", ""))).map(func(f): return TradeSystem.buy_price(String(f["id"])))
			unit = 10.0 if cheap.is_empty() else float(cheap.min())
		sum += unit * float(m.get("qty", 1))
	return minf(sum, TradeSystem.base_value(String(r["id"]))) if sum > 0.0 else float(TradeSystem.base_value(String(r["id"])))


static func _book_of(r: Dictionary) -> String:
	return String(r.get("book", r.get("craft", {}).get("book", "")))


static func _book_hint(r: Dictionary) -> String:
	var b := _book_of(r)
	return "" if _knows_book(b) else " 만드는 법은 『%s』에 있습니다." % DataDB.display_name(b)


static func _job_hunt_bounty() -> Dictionary:
	var gs := GameState
	var pool := _hunt_targets(gs.rank - 1, gs.rank + 1)
	var fresh := pool.filter(func(e): return not gs.bounties.any(func(b): return String(b["enemy"]) == String(e["id"])))  # 수배와 겹치지 않게
	if not fresh.is_empty():
		pool = fresh
	var row: Dictionary = pool[gs.rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() else DataDB.get_row("en_bandit")
	var target_id := String(row.get("id", "en_bandit"))
	var target_tier := int(row.get("tier", 1))
	var need := gs.rng.randi_range(1, 3) if String(row.get("enemy_tier", "NORMAL")) != "ELITE" else 1  # 정예는 드물어 하나만
	var title := "%s 토벌 ×%d" % [String(row.get("name", target_id)), need]
	var desc := "이 고장의 「%s」 물리치기: %s. %s" % [String(row.get("name", target_id)), "모두 %d번" % need if need > 1 else "한 번", enemy_where(target_id)]
	var way := 99.0 if String(row.get("enemy_tier", "NORMAL")) == "ELITE" else 0.0  # 정예는 언제 만날지 몰라 급한 청부로 내지 않는다
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc, "way": way}


static func _job_escort_patrol(reg: String) -> Dictionary:
	var gs := GameState
	var near := _near_nodes()
	var npool := near.filter(func(p): return DataDB.region_of_node(String(p[0]["id"])) == reg)
	if npool.is_empty():
		npool = near
	var pick := _draw(_or_else(npool, gs.current_node))
	var nrow: Dictionary = pick[0]
	var target_id := String(nrow.get("id", gs.current_node))
	var target_tier := maxi(1, gs.rank)
	var need := 1
	var title := "%s 일대 순찰" % String(nrow.get("name", target_id))
	var li := DataDB.node_pos(gs.current_node).distance_to(DataDB.node_pos(target_id)) / float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0)) if DataDB.region_of_node(target_id) == reg else 100.0
	var desc := "%s에 직접 들러 마을 사정을 살핀 뒤 이 고장 관아에 알려 주십시오. %s에서 %d리쯤 됩니다." % [String(nrow.get("name", target_id)), DataDB.display_name(gs.current_node), int(li)]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc, "way": float(pick[1]) if pick[1] is float else 0.0, "pay_scale": PATROL_NEAR + (1.0 - PATROL_NEAR) * minf(1.0, li / 100.0)}


const PATROL_NEAR := 0.4  ## 바로 옆 고을 순찰의 삯 비율. 100리부터 온전한 삯


static func _job_official_supply() -> Dictionary:
	var gs := GameState
	var pick := _draw(_or_else(_buyable_nearby(DataDB.table("05_materials.json", "materials").filter(func(m): return String(m["id"]).begins_with("mat_") and String(m.get("kind", "")) != "daily_gather")), "mat_iron"))
	var mrow: Dictionary = pick[0]
	var target_id := String(mrow["id"])
	var target_tier := int(mrow.get("tier", 1))
	var need := gs.rng.randi_range(2, 4)
	var title := "%s ×%d 관수 납품" % [String(mrow.get("name", target_id)), need]
	var desc := "관아 창고에 %s %d개를 가져다주십시오.%s" % [String(mrow.get("name", target_id)), need, _seller_hint(pick)]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc, "way": pick[2], "cost": TradeSystem.buy_price(target_id)}


## 고를 것이 하나도 없을 때 쓸 물건
static func _or_else(pool: Array, id: String) -> Array:
	return pool if not pool.is_empty() else [[DataDB.get_row(id), "", 0.0]]


static func _seller_hint(pick: Array) -> String:
	return "" if String(pick[1]) == "" else " %s 가게에서 판다고 합니다." % String(pick[1])


static func _job_gather_herb() -> Dictionary:
	var gs := GameState
	var herbs := DataDB.table("10_herbs.json", "herbs").filter(func(h): return not String(h["id"]).begins_with("flv_"))
	var hpool := _buyable_nearby(herbs)
	if gs.season() != 3:  # 겨울에는 산에서 약초가 나지 않는다. gather() 와 같은 조건
		for h in herbs:
			var regs: Array = h.get("regions", [])
			var wild: bool = String(h.get("source", "")) == "gather" and ("*" in regs or gs.current_region in regs) and int(h["tier"]) <= gs.rank
			if wild or (String(h.get("source", "")) == "yakbang" and int(h["tier"]) == 1 and gs.rank <= 2):
				hpool.append([h, "", 0.0, "wild"])
	var pick := _draw(_or_else(_fit_rank(hpool), "herb_gamcho"))
	var hrow: Dictionary = pick[0]
	var target_id := String(hrow["id"])
	var target_tier := int(hrow.get("tier", 1))
	var need := gs.rng.randi_range(2, 4) if target_tier <= 3 else gs.rng.randi_range(1, 2)
	var title := "%s ×%d 약초 납품" % [String(hrow.get("name", target_id)), need]
	var desc := "%s %d개를 구해 주십시오.%s" % [String(hrow.get("name", target_id)), need,  " 이 고장 산과 들에서 캘 수 있습니다." if pick.size() > 3 else (_seller_hint(pick) if String(pick[1]) != "" else " 약방에서 살 수 있습니다.")]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc, "way": pick[2], "cost": TradeSystem.buy_price(target_id)}


static func _job_cook_brew() -> Dictionary:
	var gs := GameState
	var cpool := []
	for fr in DataDB.table("11_food_recipes.json", "recipes"):
		if int(fr.get("tier", 1)) <= gs.rank:
			cpool.append(fr)
	for hr in DataDB.table("09_herbal_recipes.json", "recipes"):
		if int(hr.get("tier", 1)) <= gs.rank:
			cpool.append(hr)
	var crow: Dictionary = _known_first(cpool if not cpool.is_empty() else DataDB.table("11_food_recipes.json", "recipes"))
	var target_id := String(crow.get("id", "fd_gukbap"))
	var target_tier := int(crow.get("tier", 1))
	var need := gs.rng.randi_range(1, 2) if target_tier <= 3 else 1
	var title := "%s ×%d 조리·달임 납품" % [String(crow.get("name", target_id)), need]
	var desc := "%s %d개를 만들어 주막에 가져다주십시오.%s" % [String(crow.get("name", target_id)), need, _book_hint(crow)]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc, "way": 0.0 if _knows_book(_book_of(crow)) else 99.0, "cost": _make_cost(crow)}


static func _job_hunt_game() -> Dictionary:
	var gs := GameState
	var gpool := []
	for f in DataDB.table("04_food_staples.json", "foods"):  # 이 고장에서 사냥하거나 캘 수 있는 것만
		var regs: Array = f.get("regions", ["*"])
		if String(f.get("kind", "")) in ["game", "forage"] and int(f.get("tier", 1)) <= gs.rank and ("*" in regs or gs.current_region in regs):
			gpool.append([f, ""])
	var grow: Dictionary = _draw(_or_else(_fit_rank(gpool), "food_hare"))[0]
	var target_id := String(grow["id"])
	var target_tier := int(grow.get("tier", 1))
	var need := gs.rng.randi_range(1, 3) if target_tier <= 3 else 1
	var title := "%s ×%d 부엌 납품" % [String(grow.get("name", target_id)), need]
	var desc := "%s %d개를 구해 주십시오. 이 고장 %s 얻을 수 있습니다." % [String(grow.get("name", target_id)), need, "산에서 사냥하면" if String(grow["kind"]) == "game" else "들과 물가에서 채집하면"]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc, "cost": TradeSystem.base_value(target_id)}


static func _job_craft_order() -> Dictionary:
	var gs := GameState
	var opool := DataDB.table("08_capture_tools.json", "tools").filter(func(t): return int(t.get("tier", 1)) <= gs.rank)
	var orow: Dictionary = _known_first(opool) if not opool.is_empty() else DataDB.get_row("cap_yu_1")
	var target_id := String(orow.get("id", "cap_yu_1"))
	var target_tier := int(orow.get("tier", 1))
	var need := 1
	var title := "%s 제작 납품" % String(orow.get("name", target_id))
	var desc := "%s 하나를 만들어 전해 주십시오.%s" % [String(orow.get("name", target_id)), _book_hint(orow)]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc, "way": 0.0 if _knows_book(_book_of(orow)) else 99.0, "cost": _make_cost(orow)}


static func _job_local_trade(reg: String) -> Dictionary:
	var gs := GameState
	# 이웃 권역 특산물. 도시를 키우거나 신분이 오르면 상품·진상품도 나온다(가게 잠금과 같은 조건)
	var goods := DataDB.table("03_specialties.json", "specialties").filter(func(s): return String(s.get("region", "")) != reg and not s.get("only_here", false))
	var spool := _buyable_nearby(goods)
	if spool.is_empty():  # 외진 고을은 더 멀리 보고, 기한도 그만큼 늘려 준다(_make_commission)
		spool = _buyable_nearby(goods, 10.0)
	var pick := _draw(_or_else(spool, "sp_jeonju_hanji" if reg != "MAP_07" else "sp_hansan_mosi"))
	var srow: Dictionary = pick[0]
	var target_id := String(srow["id"])
	var target_tier := int(srow.get("tier", 1))
	var need := gs.rng.randi_range(2, 4)
	match int(srow.get("grade", 0)):
		0: need += maxi(0, gs.rank - 2) * 2  # 큰 상인에게는 큰 주문이 온다(기본 물량은 장마다 스물)
		2: need = 2  # 진상품은 장마다 셋뿐
	var title := "%s ×%d 장터 조달" % [String(srow.get("name", target_id)), need]
	var desc := "%s 특산물 %s %d개를 장터 객주에 들여놓아 주십시오.%s" % [DataDB.display_name(String(srow["region"])), String(srow.get("name", target_id)), need, _seller_hint(pick)]
	# 그냥 가져다 파는 것(기본값의 1.1~1.2배)보다는 후하게
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc, "way": pick[2], "cost": float(srow["base_price"]) * 1.1}


const HAUL_FULL_LI := 100.0  ## 이만큼 나르면 온전한 삯. 더 가깝거나 멀면 거리에 맞춘다
const HAUL_MIN_LI := 40.0  ## 이보다 가까운 고을로는 운송이 나오지 않는다(경계의 두 고을을 오가며 버는 일을 막는다)
const HAUL_FERRY_LI := 40.0  ## 뱃길 하루를 걸은 거리로 친 값


## 위탁 운송: 이 고장 특산물 짐을 맡아 다른 권역 장터로 나른다. 짐은 배낭에 물건으로 들어오지 않고 무게만 차지한다
static func _job_consign_haul(reg: String) -> Dictionary:
	var gs := GameState
	var pick := []
	var li := 0.0
	var fare := 0
	for limit in [0.0, 10.0]:  # 외진 고을은 더 멀리 본다
		var pool := _near_nodes(limit).filter(func(p): return DataDB.region_of_node(String(p[0]["id"])) != reg and (DataDB.node_has(String(p[0]["id"]), "market") or DataDB.node_has(String(p[0]["id"]), "market5")))
		while pick.is_empty() and not pool.is_empty():
			var p: Array = pool.pop_at(gs.rng.randi_range(0, pool.size() - 1))
			var legs := TravelSystem.find_path(gs.current_node, String(p[0]["id"]))
			li = 0.0
			for l in legs:
				li += float(l.get("days", 1)) * HAUL_FERRY_LI if String(l["kind"]) == "ferry" else float(l["li"])
			if li >= HAUL_MIN_LI:
				pick = p
				fare = TravelSystem.path_fare(legs)
		if not pick.is_empty():
			break
	if pick.is_empty():
		pick = [DataDB.get_row("ND_02_CITY_HANYANGGYEONGJO"), 0.0]
	var goods := _fit_rank(DataDB.table("03_specialties.json", "specialties").filter(func(s): return String(s.get("region", "")) == reg and String(s["name"]).length() <= 12 and not s.get("only_here", false)).map(func(s): return [s]))
	var srow: Dictionary = _draw(_or_else(goods, "sp_jeonju_hanji"))[0]
	var target_id := String(pick[0]["id"])
	var place := DataDB.display_name(target_id)
	var load_w := 4.0 + 2.0 * gs.rank
	var title := "%s 짐 운송 → %s" % [String(srow["name"]), place]
	var desc := "%s 짐을 %s까지 날라 주십시오. 길은 %d리쯤이고 짐 무게는 %d입니다. 닿으면 그 자리에서 삯을 받습니다." % [String(srow["name"]), place, int(li), int(load_w)]
	if fare > 0:
		desc += " 뱃삯 %d냥은 삯에 얹어 줍니다." % fare
	return {"target_id": target_id, "target_tier": maxi(1, gs.rank), "need": 1, "title": title, "desc": desc, "way": float(pick[1]), "item": String(srow["id"]), "load_weight": load_w, "fare": fare, "pay_scale": clampf(li / HAUL_FULL_LI, 0.3, 2.0)}


static func is_haul(c: Dictionary) -> bool:
	return String(c.get("kind", "")) == "consign_haul"


## 지금 나르는 위탁 짐. 기한이 지난 짐은 화주가 도로 찾아간다
static func hauls() -> Array:
	return GameState.board_commissions.filter(func(c): return is_haul(c) and bool(c.get("accepted", false)) and not bool(c.get("done", false)) and int(c.get("expire", 0)) > GameState.day())


static func haul_weight() -> float:
	var w := 0.0
	for c in hauls():
		w += float(c.get("load_weight", 0.0))
	return w


static func refresh_board_commissions(force := false) -> void:
	var gs := GameState
	var cfg: Dictionary = _sd().get("board_commissions", {})
	if cfg.is_empty():
		return
	var rdays := int(cfg.get("refresh_days", 5))
	if not force and not gs.board_commissions.is_empty() and (gs.day() - gs.board_refresh_day < rdays):
		gs.board_commissions = gs.board_commissions.filter(func(c): return int(c.get("expire", 0)) > gs.day() and not bool(c.get("done", false)))
		if not gs.board_commissions.is_empty():
			return
	var kept := []
	for c in gs.board_commissions:
		if bool(c.get("accepted", false)) and not bool(c.get("done", false)) and int(c.get("expire", 0)) > gs.day():
			kept.append(c)
	gs.board_commissions = kept
	var boards: Dictionary = cfg.get("boards", {})
	var per_board := int(cfg.get("per_board", 3))
	var seq := 0
	for bkey in boards.keys():
		var board := String(bkey)
		var held := gs.board_commissions.filter(func(c): return String(c.get("board", "")) == board and String(c.get("region", "")) == gs.current_region).map(func(c): return String(c.get("kind", "")))
		var missing: Array = (boards[board] as Array).filter(func(k): return not (String(k) in held))  # 이 고장에서 이미 맡은 종류는 또 붙이지 않는다
		for kind in missing.slice(0, maxi(0, per_board - held.size())):
			gs.board_commissions.append(_make_commission(board, String(kind), cfg, seq))
			seq += 1
	gs.board_refresh_day = gs.day()


static func board_commissions_for(fac: String) -> Array:
	var b := "market" if fac == "market5" else fac
	var stale_reg := false
	for c in GameState.board_commissions:
		if not bool(c.get("accepted", false)) and String(c.get("region", GameState.current_region)) != GameState.current_region:
			stale_reg = true
			break
	refresh_board_commissions(GameState.board_commissions.is_empty() or stale_reg)
	return GameState.board_commissions.filter(func(c): return String(c.get("board", "")) == b and not bool(c.get("done", false)))


## 보고는 맡은 권역의 게시판에서만(산지에서 사서 산지 장터에 바로 내는 일을 막는다). 위탁 운송은 짐을 넘길 고을에서
static func commission_here(c: Dictionary) -> bool:
	if is_haul(c):
		return String(c.get("target_id", "")) == GameState.current_node and not GameState.in_field()
	return String(c.get("region", GameState.current_region)) == GameState.current_region


static func can_complete_commission(c: Dictionary) -> bool:
	if not bool(c.get("accepted", false)) or bool(c.get("done", false)) or not commission_here(c):
		return false
	if is_haul(c):
		return int(c.get("expire", 0)) > GameState.day()
	var kind := String(c.get("kind", ""))
	if kind in ["hunt_bounty", "escort_patrol"]:
		return int(c.get("progress", 0)) >= int(c.get("need", 1))
	return GameState.count(String(c.get("target_id", ""))) >= int(c.get("need", 1))


static func accept_commission(cid: String) -> String:
	for c in GameState.board_commissions:
		if String(c.get("id", "")) == cid and not bool(c.get("done", false)):
			if bool(c.get("accepted", false)):
				return "이미 수락한 청부입니다."
			var most := int(_sd().get("board_commissions", {}).get("max_accepted", 6))
			if GameState.board_commissions.filter(func(x): return bool(x.get("accepted", false)) and not bool(x.get("done", false)) and int(x.get("expire", 0)) > GameState.day()).size() >= most:
				return "청부는 한 번에 %d건까지 맡을 수 있습니다." % most
			var room := GameState.carry_capacity() - GameState.carry_weight()
			if is_haul(c) and float(c["load_weight"]) > room:
				return "짐이 무거워 맡을 수 없습니다. 짐 무게는 %d인데 여유는 %.1f입니다. 짐을 덜고 다시 오십시오." % [int(c["load_weight"]), maxf(0.0, room)]
			c["accepted"] = true
			GameState.bump("commission_accept")
			GameState.note("【게시판 청부 수락】 %s — %s" % [String(c.get("title", "")), String(c.get("desc", ""))])
			GameState.stats_changed.emit()
			return ""
	return "해당 의뢰를 찾을 수 없습니다."


static func complete_commission(cid: String) -> String:
	var gs := GameState
	for c in gs.board_commissions:
		if String(c.get("id", "")) != cid:
			continue
		if not can_complete_commission(c):
			return "완료 조건이 부족합니다."
		var kind := String(c.get("kind", ""))
		if not (kind in ["hunt_bounty", "escort_patrol", "consign_haul"]):
			if not gs.remove_item(String(c.get("target_id", "")), int(c.get("need", 1))):
				return "납품 물품이 부족합니다."
		c["done"] = true
		gs.bump("commission")
		RivalSystem.on_job_done(String(c.get("region", gs.current_region)))
		var bonus := 1.15 if String(c.get("hero_bonus_class", "")) == gs.class_id else 1.0
		var rep := gs.add_reputation(int(round(float(c.get("rep", 0)) * bonus)), gs.current_region, true)
		var mon := int(round(float(c.get("money", 0)) * bonus))
		gs.add_money(mon)
		gs.add_knowledge_xp(String(c.get("xp_key", "sa")), int(c.get("xp_val", 15)))
		gs.note("【청부 완료】 %s — 명성 +%d, +%d냥%s" % [String(c.get("title", "")), rep, mon, " (성향 +15%)" if bonus > 1.0 else ""])
		if String(c.get("board", "")) == "gwana":
			CallingSystem.on_gwana_work(int(c.get("target_tier", gs.rank)))
		gs.stats_changed.emit()
		return ""
	return "의뢰를 찾을 수 없습니다."


static func claim_bounties() -> int:
	var gs := GameState
	var n := 0
	for b in gs.bounties:
		if not b.get("done", false) and int(b["killed"]) >= int(b["count"]):
			b["done"] = true
			var r := gs.add_reputation(int(b["rep"]), gs.current_region, true)
			gs.add_money(int(b["money"]))
			gs.note("현상금 수령: %s ×%d — 명성 +%d, %d냥" % [DataDB.display_name(String(b["enemy"])), int(b["count"]), r, int(b["money"])])
			CallingSystem.on_gwana_work(int(DataDB.get_row(String(b["enemy"])).get("tier", 1)))
			n += 1
	return n


# ================================================================ 세시풍속
static func seasonal_today() -> Dictionary:
	for s in _sd().get("seasonal", []):
		if s["term"] == GameState.solar_term():
			return s
	return {}


static func seasonal_available() -> String:
	var gs := GameState
	var s := seasonal_today()
	if s.is_empty():
		return "해당 절기 활동 없음"
	if gs.seasonal_done.has("%d:%s" % [gs.year(), s["term"]]):
		return "이번 절기에는 이미 참여함"
	var rule: Dictionary = _sd().get("seasonal_rule", {})
	var ok := false
	for f in rule.get("requires_facility_any", []):
		if DataDB.node_has(gs.current_node, String(f)):
			ok = true
	if s.has("facility") and not DataDB.node_has(gs.current_node, String(s["facility"])):
		ok = false
	return "" if ok else "마을(주막·장터·관아·사찰)에서 참여할 수 있습니다"


static func do_seasonal() -> String:
	var gs := GameState
	var err := seasonal_available()
	if err != "":
		return err
	var s := seasonal_today()
	gs.seasonal_done["%d:%s" % [gs.year(), s["term"]]] = true
	var fx: Dictionary = s.get("effect", {})
	for k in fx.keys():
		match k:
			"reputation": gs.add_reputation(int(fx[k]), gs.current_region, true)
			"money": gs.add_money(int(fx[k]))
			"hp": gs.hp = minf(gs.hp_max(), gs.hp + float(fx[k]))
			"fatigue": gs.fatigue = clampf(gs.fatigue + float(fx[k]), 0, 100)
			"satiety": gs.satiety = minf(100.0, gs.satiety + float(fx[k]))
			"cure": gs.cure_field(fx[k])
			"knowledge_xp":
				for kk in fx[k].keys():
					gs.add_knowledge_xp(kk, int(fx[k][kk]))
			"weather_force": gs.weather = String(fx[k])
			"hwacheop_bonus":
				if bool(fx[k]):
					gs.add_reputation(40, gs.current_region, true)
					gs.note("설경 화첩 영감으로 풍류 명성이 올랐습니다.")
			"event":
				var ev_id := String(fx[k])
				if ev_id != "" and not EventSystem.is_active(ev_id):
					EventSystem.start(ev_id)
	var buff := {}
	for k in ["reputation_gain", "res_all", "atk_pct", "fatigue_gain_mult", "satiety_drain_mult"]:
		if fx.has(k):
			buff[k] = fx[k]
	if not buff.is_empty():
		DataDB.field_buffs["BUFF_SEASONAL"] = {"id": "BUFF_SEASONAL", "name": String(s["activity"])}
		DataDB.field_buffs["BUFF_SEASONAL"].merge(buff)
		gs.add_field_status("BUFF_SEASONAL", float(_sd().get("seasonal_rule", {}).get("buff_days", 15)))
	gs.note("세시풍속 「%s」(%s)" % [s["activity"], s["term"]])
	return ""


# ================================================================ 탁본
static func takbon_sheets_here() -> Array:
	var r := DataDB.get_row(GameState.current_region)
	return r.get("daedong_sheets", []).filter(func(n): return not GameState.takbon.has(str(n)))


static func takbon_can() -> String:
	var gs := GameState
	var t: Dictionary = _sd().get("takbon", {})
	var ok := false
	for f in t.get("facilities", []):
		if DataDB.node_has(gs.current_node, String(f)):
			ok = true
	if not ok:
		return "봉수대·관아·서점에서 판목을 빌릴 수 있습니다"
	if takbon_sheets_here().is_empty():
		return "이 권역의 첩은 모두 인출했습니다"
	if not MapRecord.complete(gs.current_region) and not gs.has_materials(t.get("materials", [])):
		return "재료 부족(닥나무 껍질 2, 참숯 1)"
	return ""


static func takbon_done(ok: bool) -> void:
	var gs := GameState
	var t: Dictionary = _sd().get("takbon", {})
	if not MapRecord.complete(gs.current_region):  # 지도를 완성한 고장에서는 종이와 숯을 내어 준다
		gs.consume_materials(t.get("materials", []))
	if not ok:
		gs.note("탁본이 번졌습니다… 다시 시도하세요.")
		return
	var sheet := int(takbon_sheets_here()[0])
	gs.takbon[str(sheet)] = gs.day()
	var ps: Dictionary = t.get("per_sheet", {})
	gs.add_reputation(int(ps.get("reputation", 0)), gs.current_region)
	if ps.get("reveal_region_nodes", false):
		# v3 §2.5 원복: 권역 은닉지를 1단계 단서(소문·방향 글)로 해금하되, 제주 튜토리얼·초반(Rank 1~2) 입문 은닉지(sa 0) 최대 2곳은 발견 완화
		var direct_left := 2 if (gs.current_region == "MAP_17" or gs.rank <= 2) else 0
		var ways := PackedStringArray()
		var direct_n := 0
		for n in DataDB.nodes_in(gs.current_region):
			if not bool(n.get("hidden", false)):
				continue
			var nid := String(n["id"])
			if gs.discovered.has(nid):
				continue
			var sa_req := int(n.get("unlock", {}).get("sa", 0))
			if direct_left > 0 and sa_req <= 0:
				gs.discovered[nid] = true
				direct_left -= 1
				direct_n += 1
			else:
				HiddenSystem.lead(nid)
				ways.append(HiddenSystem.clue_text(nid))
		if direct_n > 0 or not ways.is_empty():
			gs.note("【탁본 지형 단서】 숨은 곳 %d군데의 방향%s 확보!" % [ways.size(), (" · 입문 은닉지 %d곳 발견" % direct_n) if direct_n > 0 else ""])
			if not ways.is_empty():
				gs.add_hint("탁본", "%s 판목에 이름 없이 표시된 자리: %s" % [DataDB.display_name(gs.current_region), " · ".join(ways)])
	gs.note("대동여지도 제%d첩 인출 (%d/22)" % [sheet, takbon_count()])
	if takbon_count() >= int(t.get("sheets", 22)) and not gs.takbon.has("_complete"):
		gs.takbon["_complete"] = gs.day()
		var cb: Dictionary = t.get("complete_bonus", {})
		gs.add_reputation(int(cb.get("reputation", 0)), gs.current_region)
		if cb.has("item"):
			gs.add_item(String(cb["item"]))
		gs.note("22첩 완성! 칭호 「%s」" % cb.get("title", ""))


## [M4] 인출한 첩 수("_complete" 기록 키 제외)
static func takbon_count() -> int:
	return GameState.takbon.keys().filter(func(k): return String(k) != "_complete").size()


## 기록한 화첩 장면 수("_complete"·노드별 반복 "@" 키 제외)
static func hwacheop_count() -> int:
	return GameState.hwacheop.keys().filter(func(k): return String(k) != "_complete" and not ("@" in String(k))).size()


static func takbon_region_bonus() -> float:
	## 해당 권역 첩을 모두 인출했으면 피로 누적 −5%
	var r := DataDB.get_row(GameState.current_region)
	for n in r.get("daedong_sheets", []):
		if not GameState.takbon.has(str(n)):
			return 1.0
	return float(_sd().get("takbon", {}).get("per_sheet", {}).get("region_fatigue_gain_mult", 0.95))


# ================================================================ 일일 처리
static func daily(d: int) -> void:
	var gs := GameState
	if d - gs.bounty_refresh_day >= int(_sd().get("bounty", {}).get("refresh_days", 5)):
		refresh_bounties()
	for c in gs.board_commissions.filter(func(x): return bool(x.get("accepted", false)) and not bool(x.get("done", false)) and int(x.get("expire", 0)) <= d):
		gs.board_commissions.erase(c)
		gs.note("【%s 기한 지남】 %s — %s 삯은 없습니다." % ["운송" if is_haul(c) else "청부", String(c.get("title", "")), RivalSystem.expired_line(c)])
	RivalSystem.daily(d)
	# 게시판 청부는 게시판을 볼 때(board_commissions_for) 그 고을을 기준으로 갈아 붙인다. 길 위에서 미리 만들면 거리와 파는 곳이 어긋난다
