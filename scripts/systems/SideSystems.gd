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
			gs.note("절경의 기운 — 최대 체력 영구 +1")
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


static func refresh_bounties() -> void:
	var gs := GameState
	var cfg: Dictionary = _sd().get("bounty", {})
	gs.bounties = gs.bounties.filter(func(b): return int(b["expire"]) > gs.day() and not b.get("done", false))
	var tw: Array = cfg.get("tier_window", [-1, 1])
	var pool := DataDB.table("12_enemies.json", "enemies").filter(func(e): return int(e.get("boss_tier", 0)) == 0 and int(e["tier"]) >= gs.rank + int(tw[0]) and int(e["tier"]) <= gs.rank + int(tw[1]))
	pool = _wanted_pool(pool)
	var kc: Array = cfg.get("kill_count", [1, 3])
	while gs.bounties.size() < int(cfg.get("board_size", 3)) and pool.size() > 0:
		var e: Dictionary = pool[gs.rng.randi_range(0, pool.size() - 1)]
		var n := gs.rng.randi_range(int(kc[0]), int(kc[1]))
		var mult := sqrt(float(n))
		gs.bounties.append({"id": "bt_%d_%d" % [gs.day(), gs.rng.randi()], "enemy": e["id"], "count": n, "killed": 0,
			"rep": int(Balance.quest_reward(int(e["tier"]), "bounty", "rep") * mult),
			"money": int(Balance.quest_reward(int(e["tier"]), "bounty", "money") * mult),
			"expire": gs.day() + int(cfg.get("expire_days", 15))})
	gs.bounty_refresh_day = gs.day()


static func on_kill(enemy_id: String) -> void:
	var gs := GameState
	for b in gs.bounties:
		if b["enemy"] == enemy_id and not b.get("done", false):
			b["killed"] = int(b["killed"]) + 1
	var e_tier := int(DataDB.get_row(enemy_id).get("tier", 1))
	for c in gs.board_commissions:
		if String(c.get("kind", "")) == "hunt_bounty" and bool(c.get("accepted", false)) and not bool(c.get("done", false)):
			if String(c.get("target_id", "")) == enemy_id or e_tier >= int(c.get("target_tier", 1)):
				c["progress"] = mini(int(c.get("need", 1)), int(c.get("progress", 0)) + 1)


static func on_visit_node(node_id: String) -> void:
	var gs := GameState
	for c in gs.board_commissions:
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
	var target_tier := int(job.get("target_tier", 1))
	var need := int(job.get("need", 1))
	var base_rep := int(Balance.quest_reward(target_tier, "bounty", "rep"))
	var base_mon := int(Balance.quest_reward(target_tier, "bounty", "money"))
	var qty_mult := sqrt(float(maxi(1, need)))
	return {
		"id": "bc_%s_%d_%d" % [kind, gs.day(), seq],
		"board": board,
		"region": reg,
		"kind": kind,
		"kind_name": String(tdef.get("name", kind)),
		"hero_bonus_class": String(tdef.get("hero_bonus_class", "")),
		"title": job.get("title", ""),
		"desc": job.get("desc", ""),
		"target_id": job.get("target_id", ""),
		"target_tier": target_tier,
		"need": need,
		"progress": 0,
		"accepted": false,
		"done": false,
		"rep": maxi(15, int(round(float(base_rep) * float(tdef.get("rep_mult", 0.45)) * qty_mult))),
		"money": maxi(35, int(round(float(base_mon) * float(tdef.get("money_mult", 0.75)) * qty_mult))),
		"xp_key": String(tdef.get("xp_key", "sa")),
		"xp_val": 12 + target_tier * 5,
		"expire": gs.day() + int(cfg.get("expire_days", 10)),
	}


static func _job_hunt_bounty() -> Dictionary:
	var gs := GameState
	var pool := _wanted_pool(DataDB.table("12_enemies.json", "enemies").filter(func(e): return int(e.get("boss_tier", 0)) == 0 and int(e.get("tier", 1)) <= gs.rank + 1))
	var row: Dictionary = pool[gs.rng.randi_range(0, pool.size() - 1)] if not pool.is_empty() else DataDB.get_row("en_bandit")
	var target_id := String(row.get("id", "en_bandit"))
	var target_tier := int(row.get("tier", 1))
	var need := gs.rng.randi_range(1, 3)
	var title := "%s 토벌 ×%d" % [String(row.get("name", target_id)), need]
	var desc := "인근을 어지럽히는 %s %d마리를 제압하십시오." % [String(row.get("name", target_id)), need]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc}


static func _job_escort_patrol(reg: String) -> Dictionary:
	var gs := GameState
	var npool := DataDB.nodes_in(reg).filter(func(n): return String(n.get("id", "")) != gs.current_node and not bool(n.get("hidden", false)))
	if npool.is_empty():
		for adj in DataDB.adjacent(reg):
			for n2 in DataDB.nodes_in(String(adj)):
				if not bool(n2.get("hidden", false)):
					npool.append(n2)
	var nrow: Dictionary = npool[gs.rng.randi_range(0, npool.size() - 1)] if not npool.is_empty() else DataDB.get_row(gs.current_node)
	var target_id := String(nrow.get("id", gs.current_node))
	var target_tier := maxi(1, gs.rank)
	var need := 1
	var title := "%s 일대 순찰" % String(nrow.get("name", target_id))
	var desc := "%s까지 직접 들러 치안과 민심을 살핀 뒤 복명하십시오." % String(nrow.get("name", target_id))
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc}


static func _job_official_supply() -> Dictionary:
	var gs := GameState
	var mpool := DataDB.table("05_materials.json", "materials").filter(func(m):
		var mid := String(m.get("id", ""))
		return int(m.get("tier", 1)) <= gs.rank and not mid.begins_with("gift_") and not mid.begins_with("flv_") and String(m.get("source", "")) != "quest"
	)
	var mrow: Dictionary = mpool[gs.rng.randi_range(0, mpool.size() - 1)] if not mpool.is_empty() else DataDB.get_row("mat_iron")
	var target_id := String(mrow.get("id", "mat_iron"))
	var target_tier := int(mrow.get("tier", 1))
	var need := gs.rng.randi_range(2, 4)
	var title := "%s ×%d 관수 납품" % [String(mrow.get("name", target_id)), need]
	var desc := "관아 창고에 필요한 %s %d개를 조달하십시오." % [String(mrow.get("name", target_id)), need]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc}


static func _job_gather_herb() -> Dictionary:
	var gs := GameState
	var hpool := DataDB.table("10_herbs.json", "herbs").filter(func(h):
		var hid := String(h.get("id", ""))
		return int(h.get("tier", 1)) <= gs.rank and not hid.begins_with("flv_") and String(h.get("source", "")) != "quest"
	)
	var hrow: Dictionary = hpool[gs.rng.randi_range(0, hpool.size() - 1)] if not hpool.is_empty() else DataDB.get_row("herb_mugwort")
	var target_id := String(hrow.get("id", "herb_mugwort"))
	var target_tier := int(hrow.get("tier", 1))
	var need := gs.rng.randi_range(2, 4)
	var title := "%s ×%d 채집 납품" % [String(hrow.get("name", target_id)), need]
	var desc := "약방과 주막에서 급히 찾는 %s %d개를 채집해 오십시오." % [String(hrow.get("name", target_id)), need]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc}


static func _job_cook_brew() -> Dictionary:
	var gs := GameState
	var cpool := []
	for fr in DataDB.table("11_food_recipes.json", "recipes"):
		if int(fr.get("tier", 1)) <= gs.rank:
			cpool.append(fr)
	for hr in DataDB.table("09_herbal_recipes.json", "recipes"):
		if int(hr.get("tier", 1)) <= gs.rank:
			cpool.append(hr)
	var crow: Dictionary = cpool[gs.rng.randi_range(0, cpool.size() - 1)] if not cpool.is_empty() else DataDB.table("11_food_recipes.json", "recipes")[0]
	var target_id := String(crow.get("id", "fd_gukbap"))
	var target_tier := int(crow.get("tier", 1))
	var need := gs.rng.randi_range(1, 2)
	var title := "%s ×%d 조리·달임 납품" % [String(crow.get("name", target_id)), need]
	var desc := "손님들과 일행 몫으로 %s %d개를 만들어 주막에 납품하십시오." % [String(crow.get("name", target_id)), need]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc}


static func _job_hunt_game() -> Dictionary:
	var gs := GameState
	var gpool := DataDB.table("04_food_staples.json", "foods").filter(func(f): return String(f.get("kind", "")) in ["game", "meat", "forage"] and int(f.get("tier", 1)) <= gs.rank)
	var grow: Dictionary = gpool[gs.rng.randi_range(0, gpool.size() - 1)] if not gpool.is_empty() else DataDB.get_row("food_hare")
	var target_id := String(grow.get("id", "food_hare"))
	var target_tier := int(grow.get("tier", 1))
	var need := gs.rng.randi_range(1, 3)
	var title := "%s ×%d 수렵·채취 납품" % [String(grow.get("name", target_id)), need]
	var desc := "주막 부엌에 쓸 신선한 %s %d개를 구해 오십시오." % [String(grow.get("name", target_id)), need]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc}


static func _job_craft_order() -> Dictionary:
	var gs := GameState
	var opool := DataDB.table("08_capture_tools.json", "tools").filter(func(t): return int(t.get("tier", 1)) <= gs.rank)
	var orow: Dictionary = opool[gs.rng.randi_range(0, opool.size() - 1)] if not opool.is_empty() else DataDB.get_row("cap_yu_1")
	var target_id := String(orow.get("id", "cap_yu_1"))
	var target_tier := int(orow.get("tier", 1))
	var need := 1
	var title := "%s 제작 납품" % String(orow.get("name", target_id))
	var desc := "장터에서 주문이 들어온 %s 1점을 직접 만들어 전하십시오." % String(orow.get("name", target_id))
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc}


static func _job_local_trade(reg: String) -> Dictionary:
	var gs := GameState
	var adj_regs := DataDB.adjacent(reg)
	var spool := DataDB.table("03_specialties.json", "specialties").filter(func(s):
		var sreg := String(s.get("region", ""))
		return String(s.get("kind", "")) != "crafted" and sreg != reg and int(s.get("dev_level", 0)) == 0 and int(s.get("tier", 1)) <= gs.rank and (adj_regs.is_empty() or sreg in adj_regs)
	)
	if spool.is_empty():
		spool = DataDB.table("03_specialties.json", "specialties").filter(func(s):
			return String(s.get("kind", "")) != "crafted" and String(s.get("region", "")) != reg and int(s.get("dev_level", 0)) == 0 and int(s.get("tier", 1)) <= gs.rank
		)
	var srow: Dictionary = spool[gs.rng.randi_range(0, spool.size() - 1)] if not spool.is_empty() else DataDB.get_row("sp_jeonju_hanji")
	var target_id := String(srow.get("id", "sp_jeonju_hanji"))
	var target_tier := int(srow.get("tier", 1))
	var need := gs.rng.randi_range(2, 4)
	var title := "%s ×%d 장터 조달" % [String(srow.get("name", target_id)), need]
	var desc := "타 고을 산지 특산물 %s %d개를 장터 객주에 들여놓으십시오." % [String(srow.get("name", target_id)), need]
	return {"target_id": target_id, "target_tier": target_tier, "need": need, "title": title, "desc": desc}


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
		var existing_list := gs.board_commissions.filter(func(c): return String(c.get("board", "")) == board)
		var existing := existing_list.size()
		var kinds: Array = boards[board]
		var target_cnt := mini(per_board, kinds.size()) if kinds.size() > 0 else 0
		var idx := existing
		while existing < target_cnt and not kinds.is_empty():
			var kind := String(kinds[idx % kinds.size()])
			gs.board_commissions.append(_make_commission(board, kind, cfg, seq))
			seq += 1
			idx += 1
			existing += 1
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


static func can_complete_commission(c: Dictionary) -> bool:
	if not bool(c.get("accepted", false)) or bool(c.get("done", false)):
		return false
	var kind := String(c.get("kind", ""))
	if kind in ["hunt_bounty", "escort_patrol"]:
		return int(c.get("progress", 0)) >= int(c.get("need", 1))
	return GameState.count(String(c.get("target_id", ""))) >= int(c.get("need", 1))


static func accept_commission(cid: String) -> String:
	for c in GameState.board_commissions:
		if String(c.get("id", "")) == cid and not bool(c.get("done", false)):
			if bool(c.get("accepted", false)):
				return "이미 수락한 청부입니다."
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
		if not (kind in ["hunt_bounty", "escort_patrol"]):
			if not gs.remove_item(String(c.get("target_id", "")), int(c.get("need", 1))):
				return "납품 물품이 부족합니다."
		c["done"] = true
		gs.bump("commission")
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
	if not gs.has_materials(t.get("materials", [])):
		return "재료 부족(닥나무 껍질 2, 참숯 1)"
	return ""


static func takbon_done(ok: bool) -> void:
	var gs := GameState
	var t: Dictionary = _sd().get("takbon", {})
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
	if d - gs.board_refresh_day >= int(_sd().get("board_commissions", {}).get("refresh_days", 5)):
		refresh_board_commissions(true)
