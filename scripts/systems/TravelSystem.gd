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
		if not has_w and not (to == dest and is_shore_site(to)):
			return "선박 필요"
	var blk: Array = blocked_cache if blocked_cache != null else EventSystem.blocked_nodes()
	if to in blk:
		return "봉쇄"
	if String(DataDB.get_row(to).get("type", "")) == "fort" and to != dest and checkpoint_block(to) != "":
		return "검문"
	return ""


## 침몰선·수로 유적: 물가 끝자리라 걸어서 드나든다(지나가는 길로는 쓰지 못함). 자유 이동으로는 닿는데 길 찾기만 막혀 있었다
static func is_shore_site(node_id: String) -> bool:
	return String(DataDB.get_row(node_id).get("type", "")) == "wreck"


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


## Dijkstra → legs [{from, to, li, terrain, kind, fare, days, wind, pass}] (실패 시 [])
## allow_pass: 고갯길 지름길까지 쓴다. 기본은 관도로만(역참·귀환·오른쪽 클릭은 늘 안전한 길)
## by_land: 뱃길을 빼고 걸어서만
static func find_path(from: String, to: String, allow_pass: bool = false, by_land: bool = false) -> Array:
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
			if leg.has("pass") and not allow_pass or by_land and String(leg["kind"]) == "ferry":
				continue
			if leg_passable(leg, to, blocked_now, has_water_now or cur == from and is_shore_site(from)) != "":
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


const WALK_MINUTES_PER_DAY := 720.0  ## 하루에 걷는 시간(나머지는 쉬고 볼일 보는 시간)


## 여기서 관도로 갈 수 있는 거점들까지의 날수 {거점: 날}. max_days 를 넘으면 더 가지 않는다. 뱃길은 배 타는 날수 그대로
static func days_from(from: String, max_days: float) -> Dictionary:
	var blocked_now := EventSystem.blocked_nodes()
	var has_water_now := GameState.has_water_mount()
	var out := {from: 0.0}
	var heap := [[0.0, from]]
	var done := {}
	while heap.size() > 0:
		var cur: String = _heap_pop(heap)[1]
		if done.has(cur):
			continue
		done[cur] = true
		for leg in DataDB.neighbors(cur):
			var nx := String(leg["to"])
			if leg.has("pass") or done.has(nx) or leg_passable(leg, "", blocked_now, has_water_now or cur == from and is_shore_site(from)) != "":
				continue
			var nd: float = float(out[cur]) + eta_minutes([leg]) / (1440.0 if String(leg["kind"]) == "ferry" else WALK_MINUTES_PER_DAY)
			if nd <= max_days and (not out.has(nx) or nd < float(out[nx])):
				out[nx] = nd
				_heap_push(heap, [nd, nx])
	return out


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


## 가는 길에 낼 뱃삯 합(짐·일행 웃돈과 깎는 값까지)
static func path_fare(legs: Array) -> int:
	var t := 0
	for l in legs:
		t += int(SeaSystem.fare_quote(l)["fare"])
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
	var minutes := int(eta_minutes(legs) * float(cfg.get("time_ratio", 0.3)))
	gs.reveal_queue.append({"kind": "ride", "from": gs.current_node, "to": to_station, "li": li, "minutes": minutes, "mount": StationRide.pick_mount(has_cheonma)})  # 도착하며 생기는 발견 창보다 먼저 보인다
	gs.advance_minutes(minutes)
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
	var days := maxi(1, int(leg.get("days", 1)) - CompanionSystem.ferry_days_reduction())
	if leg.get("work", false):  # 돈이 없으면 짐을 나르고 얻어 탄다(하루 더 걸린다)
		gs.advance_minutes((days + 1) * 1440)
		gs.note("뱃짐을 나르고 얻어 탄 뱃길 %d일" % (days + 1))
		return ""
	var q := SeaSystem.fare_quote(leg)
	var fare := int(q["fare"])
	if not gs.spend_money(fare):
		return "뱃삯 부족 (%d냥) — 나루터에서 짐을 나르고 얻어 탈 수 있습니다" % fare
	gs.advance_minutes(days * 1440)
	gs.note("뱃길 %d일 (−%d냥%s)" % [days, fare, " · " + " · ".join(PackedStringArray(q["lines"])) if q["lines"].size() > 1 else ""])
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
		TravelogueSystem.first_visit_note(node_id)
	if gs.current_region != prev_region:
		gs.note("%s 권역에 들어섰습니다.%s" % [DataDB.display_name(gs.current_region), region_threat_text(gs.current_region)])
		if gs.has_life_passive("pas_sa"):
			for hn in DataDB.nodes_in(gs.current_region):
				var hnid := String(hn["id"])
				if hn.get("hidden", false) and not gs.discovered.has(hnid) and not gs.sighted.has(hnid):
					HiddenSystem.lead(hnid)
					gs.note("【선비의 안목】 %s 권역 비경 「%s」의 실마리를 포착했습니다 — %s." % [DataDB.display_name(gs.current_region), hn.get("name", hnid), HiddenSystem.clue_text(hnid)])
					gs.add_hint("안목", "「%s」 — %s" % [hn.get("name", hnid), HiddenSystem.clue_text(hnid)])
					break
		if IntroView.REGION_CLIPS.has(gs.current_region):
			var clip: String = IntroView.REGION_CLIPS[gs.current_region]
			if gs.reveal_queue.any(func(e): return String(e["kind"]) == "ride"):
				gs.reveal_queue.append({"kind": "clip", "clip": clip})
			else:
				gs.cutscene_requested.emit([clip], clip)
	RouteQueue.on_node_visited(node_id)
	SideSystems.on_visit_node(node_id)
	EventSystem.on_node(node_id)
	MapRecord.light(gs.current_region, DataDB.node_pos(node_id))
	RegionStamps.check(gs.current_region)
	StoryPaths.check()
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
const WANTED_WEIGHT := 3.0       ## 이 고장에서 토벌을 맡았거나 수배된 적의 가중치


## 이 길의 적 등급(1~5). 적은 주인공을 따라 끝없이 강해지지 않고 권역에 매인다(movement.encounter.region_rank = {권역: [산 하한, 관도 상한]}).
## 관도·평지·오솔길은 신분과 권역 상한 중 낮은 쪽, 산길은 신분과 권역 하한 중 높은 쪽. 물길·사냥과 지형을 모를 때는 신분 그대로
static func threat_rank(terrain: String = "", region: String = "") -> int:
	var r := GameState.rank
	var band: Array = DataDB.overview.get("movement", {}).get("encounter", {}).get("region_rank", {}).get(region if region != "" else GameState.current_region, [])
	if band.size() < 2 or terrain in ["", "hunt", "water"]:
		return r
	return maxi(r, int(band[0])) if terrain == "mountain" else mini(r, int(band[1]))


## 권역에 들어설 때 덧붙일 말: 신분보다 관도가 쉬우면, 산길이 버거우면 알린다
static func region_threat_text(region: String) -> String:
	var out := ""
	if threat_rank("road", region) < GameState.rank:
		out += " 관도의 적은 이제 손쉬운 상대입니다."
	if threat_rank("mountain", region) > GameState.rank:
		out += " 산길에는 신분에 버거운 적이 있습니다."
	return out


## 출현 조건(권역·지형·시간·절기·노드)에 맞는 일반·정예 적. 등급은 그 길의 적 등급 ±1
static func encounter_pool(terrain: String, near_node: String) -> Array:
	var gs := GameState
	var pool := []
	var tr := threat_rank(terrain)
	for e in DataDB.table("12_enemies.json", "enemies"):
		if int(e.get("boss_tier", 0)) > 0:
			continue
		if absi(int(e["tier"]) - tr) > 1:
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


## 신분별 길 위 싸움 규칙. movement.encounter.early 의 by_rank(관도·평지·물길·오솔길) 위에
## by_terrain(mountain = 산길, hunt = 사냥) 값을 덮어쓰고, 처음 떠난 고장 둘레(start_zone.radius_li)에서는
## start_zone.by_rank 값을 마지막에 덮어쓴다. 빈 사전이면 평소대로. 신분 자리에는 그 길의 적 등급(threat_rank)을 쓴다
static func early_rule(pos: Vector2 = Vector2.INF, terrain: String = "") -> Dictionary:
	var rule := tier_rule(threat_rank(terrain), terrain)
	if rule.has("wild_scale"):  # 산길 노상 싸움에만 더하는 세기(고갯길·산 오르기는 tier_rule 을 바로 써서 받지 않는다)
		rule["enemy_scale"] = float(rule.get("enemy_scale", 1.0)) * float(rule["wild_scale"])
	var zone: Dictionary = DataDB.overview.get("movement", {}).get("encounter", {}).get("early", {}).get("start_zone", {})
	if in_start_zone(pos, float(zone.get("radius_li", 0))):
		rule.merge(zone.get("by_rank", {}).get(str(GameState.rank), {}), true)
	return rule


## 적 등급 tr 인 길의 싸움 규칙(자리와 상관없는 부분)
static func tier_rule(tr: int, terrain: String) -> Dictionary:
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("encounter", {}).get("early", {})
	var rule: Dictionary = cfg.get("by_rank", {}).get(str(tr), {}).duplicate()
	rule.merge(cfg.get("by_terrain", {}).get(terrain, {}).get(str(tr), {}), true)
	return rule


## 처음 길을 떠난 고장(시나리오 시작 장소, 없으면 직업별 시작 마을)에서 이 거리(리) 안인가
static func in_start_zone(pos: Vector2, radius_li: float) -> bool:
	var home := String(DataDB.get_row(GameState.scenario_id).get("start_node", NewGameSetup.START_NODES.get(GameState.class_id, "")))
	if home == "" or DataDB.region_of_node(home) != GameState.current_region:
		return false
	var at := pos if pos != Vector2.INF else GameState.here_pos()
	return at.distance_to(DataDB.node_pos(home)) / float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0)) <= radius_li


## 길 위 싸움의 적 체력·공격 배율(1.0 = 그대로). 의뢰·이야기 싸움에는 쓰지 않는다
static func early_enemy_scale(pos: Vector2 = Vector2.INF, terrain: String = "") -> float:
	return float(early_rule(pos, terrain).get("enemy_scale", 1.0))


## 규칙이 있으면 길의 적 등급(tr, 비우면 신분)보다 높은 정예는 over_elite 가 켜진 곳(4등급 산길)에서만, 높은 일반 적은 over_chance 가 0 보다 클 때만 남긴다
static func early_filter(pool: Array, rule: Dictionary, tr: int = 0) -> Array:
	if rule.is_empty():
		return pool
	var base := tr if tr > 0 else GameState.rank
	return pool.filter(func(e):
		var over: bool = int(e["tier"]) > base
		if String(e.get("enemy_tier", "NORMAL")) == "ELITE":
			return not bool(rule.get("no_elite", false)) and (not over or bool(rule.get("over_elite", false)))
		return not over or float(rule.get("over_chance", 1.0)) > 0.0)


## 권역 지도의 그 자리가 산길인가. 행군(TravelController._sample_mask)과 같은 그림을 같은 기준으로 읽는다
## (길 찾기용 격자는 16px 로 뭉쳐 있어 산 가장자리를 지나는 거리를 크게 적게 센다)
static func is_mountain(region: String, p: Vector2) -> bool:
	var im := TravelController.mask_image(region)
	if im == null:
		return false
	var ms: Array = DataDB.docs.get("regions.json", {}).get("map_size", [3840, 2160])
	var x := clampi(int(p.x / float(ms[0]) * im.get_width()), 0, im.get_width() - 1)
	var y := clampi(int(p.y / float(ms[1]) * im.get_height()), 0, im.get_height() - 1)
	var r := int(im.get_pixel(x, y).r8)
	return r < 32 or (r >= 96 and r < 192)


## 두 점 사이를 산길과 아닌 곳으로 나눈 토막들 [[시작, 끝, 산길인가]]. 1리 단위로 보고, 2리가 안 되는 토막은 앞 토막에 붙인다
static func terrain_runs(region: String, a: Vector2, b: Vector2) -> Array:
	var n := maxi(1, int(ceilf(a.distance_to(b) / float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0)))))
	var cuts := []  # [시작 칸, 산길인가]
	for k in n:
		var hill := is_mountain(region, a.lerp(b, (float(k) + 0.5) / n))
		if cuts.is_empty() or cuts[-1][1] != hill:
			cuts.append([k, hill])
	var kept := []
	for i in cuts.size():
		var end: int = int(cuts[i + 1][0]) if i + 1 < cuts.size() else n
		if not kept.is_empty() and (end - int(cuts[i][0]) < 2 or kept[-1][1] == cuts[i][1]):
			continue
		kept.append(cuts[i])
	var out := []
	for i in kept.size():
		var to: float = float(kept[i + 1][0]) / n if i + 1 < kept.size() else 1.0
		out.append([a.lerp(b, float(kept[i][0]) / n), a.lerp(b, to), kept[i][1]])
	return out


## 걸어갈 길(지도 좌표 점들)의 앞날: {li, mountain_li, minutes}. 산길은 산길 속도로 시간을 잰다
static func route_outlook(region: String, pts: PackedVector2Array) -> Dictionary:
	var ppl := float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0))
	var li := 0.0
	var hill := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i]) / ppl
		var n := maxi(1, int(ceilf(seg)))  # 1리마다 한 번씩 본다
		li += seg
		for k in n:
			if is_mountain(region, pts[i - 1].lerp(pts[i], (float(k) + 0.5) / n)):
				hill += seg / n
	var per_sec := float(DataDB.overview.get("movement", {}).get("game_minutes_per_walk_second", 24))
	var mins := ((li - hill) / maxf(SurvivalSystem.speed_now("road"), 1.0) + hill / maxf(SurvivalSystem.speed_now("mountain"), 1.0)) * ppl * per_sec
	return {"li": li, "mountain_li": hill, "minutes": int(mins)}


## 거점을 이어 가는 길에서 산을 지나는 거리(리). 권역을 넘는 구간은 관도이거나 따로 보여 주는 고갯길이라 세지 않는다
static var _leg_hill: Dictionary = {}  ## "from>to" -> 산길 비율. 지형은 바뀌지 않으므로 한 번만 잰다


static func legs_mountain_li(legs: Array) -> float:
	var hill := 0.0
	for l in legs:
		var reg := DataDB.region_of_node(String(l["from"]))
		if String(l["kind"]) in ["border", "ferry"] or reg != DataDB.region_of_node(String(l["to"])):
			continue
		var key := "%s>%s" % [l["from"], l["to"]]
		if not _leg_hill.has(key):
			var a := DataDB.node_pos(String(l["from"]))
			var b := DataDB.node_pos(String(l["to"]))
			var n := maxi(1, int(ceilf(float(l["li"]))))
			var hits := 0
			for k in n:
				hits += 1 if is_mountain(reg, a.lerp(b, (float(k) + 0.5) / n)) else 0
			_leg_hill[key] = float(hits) / n
		hill += float(l["li"]) * float(_leg_hill[key])
	return hill


## 지도 안내 문구: 산을 거의 안 지나면 "관도·평지", 지나면 "산길 12리(위험 · 재료 덤)"
static func route_note(mountain_li: float) -> String:
	return "산길 %.0f리(위험 · 재료 덤)" % mountain_li if mountain_li >= 1.0 else "관도·평지(적이 드묾)"


static func _base_of(e: Dictionary) -> String:
	var v := String(e.get("variant_of", ""))
	return v if v != "" else String(e["id"])


## 주인공의 약점을 찌르는 적: 상성에서 이기거나, 주인공 무기 속성에 저항한다
static func is_counter(e: Dictionary, hero: Dictionary) -> bool:
	if Balance.affinity_beats(String(e.get("yu_bul_seon_type", "none")), String(hero.get("aff", "none"))):
		return true
	return float(e.get("res", {}).get(String(hero.get("element", "none")), 0.0)) > 0.0


static func _pick(list: Array, last_bases: Array, low_weight: float = 1.0, tr: int = 0) -> Dictionary:
	var total := 0.0
	var weights := []
	var night_w: Dictionary = DataDB.overview.get("movement", {}).get("encounter", {}).get("night_kind_weight", {}) if GameState.is_night() else {}
	var wanted := SideSystems.wanted_ids()
	for e in list:
		var w := REPEAT_WEIGHT if _base_of(e) in last_bases else 1.0
		if _base_of(e) in wanted:
			w *= WANTED_WEIGHT
		w *= float(night_w.get(String(e.get("kind", "")), 1.0))  # 밤에는 짐승·요괴·귀신이 더 자주
		if int(e["tier"]) < tr:
			w *= low_weight  # 관도에서는 길의 등급보다 낮은 적이 더 자주
		weights.append(w)
		total += w
	var r := GameState.rng.randf() * total
	for i in list.size():
		r -= float(weights[i])
		if r <= 0.0:
			return list[i]
	return list[list.size() - 1]


## 규칙에 따른 일반 전투 편성: count(1·2·3마리 비중)만큼 길의 적 등급(tr) 이하 적을 뽑고, over_chance 확률로 그중 하나만 윗등급.
## 윗등급밖에 없는 길에서는 한 마리만 나온다
static func _early_pack(normals: Array, last_bases: Array, rule: Dictionary, tr: int) -> Array:
	var rng := GameState.rng
	var low := normals.filter(func(e): return int(e["tier"]) <= tr)
	var ups := normals.filter(func(e): return int(e["tier"]) > tr)
	if low.is_empty():
		return [_pick(ups, last_bases)]
	var picked := []
	if not ups.is_empty() and rng.randf() < float(rule.get("over_chance", 0.0)):
		picked.append(_pick(ups, last_bases))
	var count := rng.rand_weighted(PackedFloat32Array(rule.get("count", [1, 1, 1]))) + 1
	while picked.size() < count:
		picked.append(_pick(low, last_bases, float(rule.get("low_weight", 1.0)), tr))
	return picked


static func roll_encounter(terrain: String, near_node: String, pos: Vector2 = Vector2.INF) -> Array:
	var gs := GameState
	var rule := early_rule(pos, terrain)
	var tr := threat_rank(terrain)
	var pool := early_filter(encounter_pool(terrain, near_node), rule, tr)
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
	if not rule.has("count"):  # 신분 5: 평소 편성
		var count := gs.rng.randi_range(1, 3)
		while picked.size() < count and not normals.is_empty():
			picked.append(_pick(normals, last_bases))
	elif not want_elite and not normals.is_empty():  # 초반에는 정예가 혼자 나온다
		picked = _early_pack(normals, last_bases, rule, tr)
	if picked.is_empty():  # 정예만 있는데 차례가 아닌 경우
		picked.append(_pick(pool, last_bases))
	gs.encounter_log = {
		"since": 0 if want_elite else since + 1,
		"gap": gs.rng.randi_range(ELITE_GAP[0], ELITE_GAP[1]) if want_elite else gap,
		"bases": picked.map(func(e): return _base_of(e)),
		"counter": picked.any(func(e): return is_counter(e, hero)),
	}
	return [picked.map(func(e): return e["id"])]
