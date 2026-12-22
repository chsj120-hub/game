class_name TravelSystem
extends RefCounted
## 노드 그래프 경로 탐색 (권역 내 도로·오솔길 / 국경 링크 / 나루터 뱃길 / 이벤트 우회로)
## 제약: 미발견 은닉 노드 통과 불가, 수계(water) 구간은 수상·비행 탈것 필요, 이벤트 봉쇄 노드 우회, 군사관문 검문.

const FERRY_COST_PER_DAY := 120.0  ## 경로 비용 환산(리)
const FLOOD_TERMS := ["망종", "하지", "소서", "대서", "입추"]


static func is_flood_active() -> bool:
	return GameState.weather == "storm" or (GameState.weather == "rain" and GameState.solar_term() in FLOOD_TERMS)


static func flood_block_reason(node_id: String) -> String:
	if not is_flood_active():
		return ""
	var ev: Dictionary = DataDB.get_row(node_id).get("crossing", {}).get("event", {})
	if not ev.is_empty() and EventSystem.is_active(String(ev.get("id", ""))):
		return ""
	return "장마·큰비로 강물이 불어 %s 나루·여울 통행이 일시 중단되었습니다." % DataDB.display_name(node_id)


static func leg_passable(leg: Dictionary, dest: String, blocked_cache: Variant = null, has_water_cache: Variant = null) -> String:
	var to := String(leg["to"])
	if not GameState.node_visible(to) and to != dest:
		return "미발견"
	if not GameState.node_visible(to) and to == dest:
		return "미발견"
	if String(leg["terrain"]) == "water" and String(leg["kind"]) != "ferry":
		var has_w: bool = bool(has_water_cache) if has_water_cache != null else GameState.has_water_mount()
		if not has_w:
			return "선박 필요"
	var blk: Array = blocked_cache if blocked_cache != null else EventSystem.blocked_nodes()
	if to in blk:
		return "봉쇄"
	if String(DataDB.get_row(to).get("type", "")) == "fort" and to != dest and checkpoint_block(to) != "":
		return "검문"
	return ""


static func checkpoint_block(node_id: String) -> String:
	var cp: Dictionary = DataDB.overview.get("facilities", {}).get("checkpoint", {})
	if not DataDB.node_has(node_id, "checkpoint"):
		return ""
	if GameState.rank >= int(cp.get("min_rank", 3)) or GameState.has_item(String(cp.get("pass_item", ""))):
		return ""
	return "군사관문 검문: 신분 Rank %d 이상 또는 통행증 필요" % int(cp.get("min_rank", 3))


static func _cost(leg: Dictionary) -> float:
	if String(leg["kind"]) == "ferry":
		return float(leg.get("days", 1)) * FERRY_COST_PER_DAY
	var t := float(DataDB.overview.get("movement", {}).get("terrain", {}).get(String(leg["terrain"]), 1.0))
	return float(leg["li"]) / maxf(0.3, t)


## Dijkstra → legs [{from, to, li, terrain, kind, fare, days, wind}] (실패 시 [])
static func find_path(from: String, to: String) -> Array:
	if from == to:
		return []
	var blocked_now := EventSystem.blocked_nodes()
	var has_water_now := GameState.has_water_mount()
	var dist := {from: 0.0}
	var prev := {}
	var heap := [[0.0, from]]  # 이진 힙 [거리, 노드] — 노드 760여 곳에서 O(E log V)
	var done := {}
	while heap.size() > 0:
		var top: Array = _heap_pop(heap)
		var cur: String = top[1]
		if cur == to:
			break
		if done.has(cur):
			continue
		done[cur] = true
		for leg in DataDB.neighbors(cur):
			if leg_passable(leg, to, blocked_now, has_water_now) != "":
				continue
			var nx := String(leg["to"])
			var nd := float(dist[cur]) + _cost(leg)
			if not dist.has(nx) or nd < float(dist[nx]):
				dist[nx] = nd
				prev[nx] = {"from": cur, "leg": leg}
				_heap_push(heap, [nd, nx])
	if not prev.has(to):
		return []
	var legs := []
	var c := to
	while c != from:
		var p: Dictionary = prev[c]
		var leg: Dictionary = p["leg"].duplicate()
		leg["from"] = p["from"]
		legs.push_front(leg)
		c = String(p["from"])
	return legs


static func _heap_push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if float(h[p][0]) <= float(h[i][0]):
			break
		var t = h[p]
		h[p] = h[i]
		h[i] = t
		i = p


static func _heap_pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if h.size() > 0:
		h[0] = last
		var i := 0
		var n := h.size()
		while true:
			var l := 2 * i + 1
			var r := l + 1
			var m := i
			if l < n and float(h[l][0]) < float(h[m][0]):
				m = l
			if r < n and float(h[r][0]) < float(h[m][0]):
				m = r
			if m == i:
				break
			var t = h[m]
			h[m] = h[i]
			h[i] = t
			i = m
	return top


static func path_li(legs: Array) -> float:
	var t := 0.0
	for l in legs:
		t += float(l.get("li", 0.0))
	return t


static func path_fare(legs: Array) -> int:
	var t := 0
	for l in legs:
		t += int(l.get("fare", 0))
	return t


## 예상 소요(분): 현재 조건 속도 기준 (뱃길은 days)
static func eta_minutes(legs: Array) -> int:
	var m := 0.0
	var per_sec := float(DataDB.overview.get("movement", {}).get("game_minutes_per_walk_second", 24))
	var ppl := float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0))
	for l in legs:
		if String(l["kind"]) == "ferry":
			var days := maxi(1, int(l.get("days", 1)) - CompanionSystem.ferry_days_reduction())
			m += float(days) * 1440.0
		else:
			var v := SurvivalSystem.speed_now(String(l["terrain"]))
			m += (float(l["li"]) * ppl / maxf(v, 1.0)) * per_sec
	return int(m)


## 역참 간 쾌속 이동(경유지 이벤트 스킵, 엽전·시간 소모)
static func station_fast_travel(to_station: String) -> String:
	var gs := GameState
	if not DataDB.node_has(gs.current_node, "yeokcham") or not DataDB.node_has(to_station, "yeokcham"):
		return "역참 간에만 쾌속 이동 가능"
	var legs := find_path(gs.current_node, to_station)
	if legs.is_empty():
		return "경로 없음"
	var has_cheonma := gs.mounted() and bool(DataDB.skill(String(DataDB.get_row(String(gs.equipped.get("mount", ""))).get("skill", ""))).get("effects", {}).get("field_fast_travel", false))
	for l in legs:
		if String(l["kind"]) == "ferry" and not has_cheonma:
			return "뱃길이 포함된 경로는 쾌속 이동 불가"
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("station_fast_travel", {})
	var li := path_li(legs)
	var cost := int(ceil(li * float(cfg.get("money_per_li", 0.4)) * maxf(0.2, 1.0 - Balance.dev_benefit("fast_travel_discount", gs.current_node))))
	if has_cheonma:
		cost = maxi(0, int(round(float(cost) * 0.5)))
	if not gs.spend_money(cost):
		return "역마 삯 부족"
	gs.advance_minutes(int(eta_minutes(legs) * float(cfg.get("time_ratio", 0.3))))
	gs.fatigue = minf(100.0, gs.fatigue + li * 0.05)
	arrive(to_station, true)
	gs.note("%s 쾌속 이동 %.0f리 (−%d냥)" % ["천마 비천" if has_cheonma else "역마", li, cost])
	return ""


## 나루터 뱃길 (풍향: 폭풍우면 결항, 비면 요금 1.5배)
static func ferry(leg: Dictionary) -> String:
	var gs := GameState
	var f: Dictionary = DataDB.overview.get("facilities", {}).get("ferry", {})
	if leg.get("wind", false) and gs.weather in f.get("wind_cancel_weather", ["storm"]):
		return "풍랑으로 결항 — 날씨가 개면 다시 오세요"
	var fare := int(leg.get("fare", 0))
	if gs.weather == "rain" and not CompanionSystem.has_boatman():
		fare = int(fare * float(f.get("fare_mult_rain", 1.5)))
	var per_sang := float(f.get("sang_discount_per_rank", 0.0))  # 상(商) 지식 랭크당 뱃삯 할인(제주 등 원거리 해로)
	if per_sang > 0.0:
		fare = int(fare * maxf(0.5, 1.0 - per_sang * float(gs.knowledge.get("sang", 0))))
	var boat_disc := CompanionSystem.ferry_discount()
	if boat_disc > 0.0:
		fare = maxi(0, int(round(float(fare) * (1.0 - boat_disc))))
	if not gs.spend_money(fare):
		return "뱃삯 부족"
	var days := maxi(1, int(leg.get("days", 1)) - CompanionSystem.ferry_days_reduction())
	gs.advance_minutes(days * 1440)
	gs.note("뱃길 %d일 (−%d냥%s)" % [days, fare, " · 사공 동행" if boat_disc > 0.0 else ""])
	return ""


## 노드 도착 처리 (권역 변경·신선도·동선 큐·이벤트·화첩 트리거)
static func arrive(node_id: String, enter: bool) -> void:
	var gs := GameState
	var prev_region := gs.current_region
	gs.current_node = node_id
	gs.field_pos = Vector2.INF
	gs.current_region = DataDB.region_of_node(node_id)
	gs.inside_node = enter
	gs.decay_freshness()
	if not gs.visited_nodes.has(node_id):
		gs.visited_nodes[node_id] = true
	if gs.current_region != prev_region:
		gs.note("%s 권역에 들어섰습니다." % DataDB.display_name(gs.current_region))
		if gs.has_life_passive("pas_sa"):
			for hn in DataDB.nodes_in(gs.current_region):
				var hnid := String(hn["id"])
				if hn.get("hidden", false) and not gs.discovered.has(hnid) and not gs.sighted.has(hnid):
					gs.sighted[hnid] = true
					gs.rumors[hnid] = maxi(1, int(gs.rumors.get(hnid, 0)))
					gs.note("【선비의 안목】 %s 권역 비경 「%s」의 실마리를 포착했습니다." % [DataDB.display_name(gs.current_region), hn.get("name", hnid)])
					break
		if IntroView.REGION_CLIPS.has(gs.current_region):
			var clip: String = IntroView.REGION_CLIPS[gs.current_region]
			gs.cutscene_requested.emit([clip], clip)
	RouteQueue.on_node_visited(node_id)
	SideSystems.on_visit_node(node_id)
	EventSystem.on_node(node_id)
	MarketEventSystem.record_ledger(node_id)
	RoadEventSystem.check_banter("arrive", node_id)
	RoadEventSystem.try_arrival_scene(node_id)
	gs.node_changed.emit(node_id)
	gs.stats_changed.emit()


## 조우 확률 (10리당)
## 거점 주변 조우 경감 배율(1.0 = 경감 없음). 거점 등급별 반경(리)·경감폭, 중심에서 가장 세고 가장자리에서 0.
## 설정: movement.encounter.calm = {유형: {radius_li, reduce}} — 대도시 8리·읍 4리·역참 2리
static func settlement_calm(pos: Vector2) -> float:
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("encounter", {}).get("calm", {})
	if cfg.is_empty():
		return 1.0
	var ppl := float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0))
	var best := 1.0
	for n in DataDB.nodes_in(GameState.current_region):
		var rule: Dictionary = cfg.get(String(n.get("type", "")), {})
		if rule.is_empty():
			continue
		var d := pos.distance_to(DataDB.node_pos(String(n["id"]))) / ppl
		var r := float(rule.get("radius_li", 0))
		if d < r:
			best = minf(best, 1.0 - float(rule.get("reduce", 0.0)) * (1.0 - d / r))
	return best


## 판정 한 번은 10리 구간 몫이므로, 지난 판정 지점(a)에서 지금(b)까지 6곳을 재서 평균을 쓴다
static func settlement_calm_along(a: Vector2, b: Vector2) -> float:
	var sum := 0.0
	for i in 6:
		sum += settlement_calm(a.lerp(b, (float(i) + 0.5) / 6.0))
	return sum / 6.0


static func encounter_chance(terrain: String, danger_mask: float, at_hazard: bool, calm: float = 1.0) -> float:
	var e: Dictionary = DataDB.overview.get("movement", {}).get("encounter", {})
	if GameState.minutes < int(GameState.flags.get("enc_grace_until", -1)):
		return 0.0  # 막 싸운 직후에는 한동안 다시 마주치지 않는다 (grace_minutes)
	var c := float(e.get("base_per_10li", 0.04)) * float(e.get("terrain_mult", {}).get(terrain, 1.0))  # 관도는 한적, 산·오솔길은 그대로
	c += float(e.get("terrain_add", {}).get(terrain, 0.0))
	if terrain == "mountain":
		c += float(e.get("mountain_add", 0.15))
	if GameState.is_night():
		c += float(e.get("night_add", 0.05))
	c += danger_mask * float(e.get("mask_danger_max_add", 0.1))
	if at_hazard:
		c += float(e.get("hazard_node_add", 0.25))
	else:
		c *= calm  # 거점 바로 옆(2~8리)만 치안이 좋다
	c *= maxf(0.25, 1.0 - float(GameState.buff_totals().get("encounter_reduce", 0.0)))
	return clampf(c, 0.0, 0.8)


## 노상 조우 편성. 규칙은 docs/적_등장_규칙.md
const ELITE_GAP := [6, 8]        ## 일반 전투가 이만큼 지나면 정예 1회
const REPEAT_WEIGHT := 0.15      ## 직전 전투에 나온 원종의 가중치


## 출현 조건(권역·지형·시간·절기·노드)에 맞는 일반·정예 적
static func encounter_pool(terrain: String, near_node: String) -> Array:
	var gs := GameState
	var pool := []
	for e in DataDB.table("12_enemies.json", "enemies"):
		if int(e.get("boss_tier", 0)) > 0:
			continue
		if absi(int(e["tier"]) - gs.rank) > 1:
			continue
		var sc: Dictionary = e.get("spawn_conditions", {})
		var regs: Array = sc.get("regions", ["*"])
		if not ("*" in regs or gs.current_region in regs):
			continue
		var nodes: Array = sc.get("nodes", [])
		if not nodes.is_empty() and not (near_node in nodes):
			continue
		var terrs: Array = sc.get("terrains", [])
		if not terrs.is_empty() and not (terrain in terrs) and not ("village_outskirt" in terrs and terrain == "road"):
			continue
		var t := String(sc.get("allowed_time", "ANY"))
		if t == "NIGHT_ONLY" and not gs.is_night():
			continue
		var st: Array = sc.get("seasonal_trigger", [])
		if not st.is_empty() and not (gs.solar_term() in st):
			continue
		pool.append(e)
	return pool


static func _base_of(e: Dictionary) -> String:
	var v := String(e.get("variant_of", ""))
	return v if v != "" else String(e["id"])


## 주인공의 약점을 찌르는 적: 상성에서 이기거나, 주인공 무기 속성에 저항한다
static func is_counter(e: Dictionary, hero: Dictionary) -> bool:
	if Balance.affinity_beats(String(e.get("yu_bul_seon_type", "none")), String(hero.get("aff", "none"))):
		return true
	return float(e.get("res", {}).get(String(hero.get("element", "none")), 0.0)) > 0.0


static func _pick(list: Array, last_bases: Array) -> Dictionary:
	var total := 0.0
	var weights := []
	var night_w: Dictionary = DataDB.overview.get("movement", {}).get("encounter", {}).get("night_kind_weight", {}) if GameState.is_night() else {}
	for e in list:
		var w := REPEAT_WEIGHT if _base_of(e) in last_bases else 1.0
		w *= float(night_w.get(String(e.get("kind", "")), 1.0))  # 밤에는 짐승·요괴·귀신이 더 자주
		weights.append(w)
		total += w
	var r := GameState.rng.randf() * total
	for i in list.size():
		r -= float(weights[i])
		if r <= 0.0:
			return list[i]
	return list[list.size() - 1]


static func roll_encounter(terrain: String, near_node: String) -> Array:
	var gs := GameState
	var pool := encounter_pool(terrain, near_node)
	if pool.is_empty():
		return []
	var hist: Dictionary = gs.encounter_log
	var since := int(hist.get("since", 0))
	var gap := int(hist.get("gap", 0))
	if gap <= 0:
		gap = gs.rng.randi_range(ELITE_GAP[0], ELITE_GAP[1])
	var last_bases: Array = hist.get("bases", [])
	var hero := HeroStats.hero_combat_stats()
	if bool(hist.get("counter", false)):  # 역속성은 두 번 연속 내지 않는다
		var calm := pool.filter(func(e): return not is_counter(e, hero))
		if not calm.is_empty():
			pool = calm
	var elites := pool.filter(func(e): return String(e.get("enemy_tier", "NORMAL")) == "ELITE")
	var normals := pool.filter(func(e): return String(e.get("enemy_tier", "NORMAL")) != "ELITE")
	var want_elite: bool = not elites.is_empty() and (since >= gap or normals.is_empty())
	var picked := []
	if want_elite:
		var seasonal := elites.filter(func(e): return not e.get("spawn_conditions", {}).get("seasonal_trigger", []).is_empty())
		picked.append(_pick(seasonal if not seasonal.is_empty() else elites, last_bases))
	var count := gs.rng.randi_range(1, 3)
	while picked.size() < count and not normals.is_empty():
		picked.append(_pick(normals, last_bases))
	if picked.is_empty():  # 정예만 있는데 차례가 아닌 경우
		picked.append(_pick(pool, last_bases))
	gs.encounter_log = {
		"since": 0 if want_elite else since + 1,
		"gap": gs.rng.randi_range(ELITE_GAP[0], ELITE_GAP[1]) if want_elite else gap,
		"bases": picked.map(func(e): return _base_of(e)),
		"counter": picked.any(func(e): return is_counter(e, hero)),
	}
	return [picked.map(func(e): return e["id"])]
