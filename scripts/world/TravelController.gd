class_name TravelController
extends Node
## 실시간 행군: 경로(legs)를 최종 속도(px/s)로 이동, 10리(200px)마다 생존 틱·조우 판정,
## 목적지에 닿으면 바로 들어가고, 지나는 거점은 길 위의 [들르기]를 눌러 둔 때만 멈춘다. Space 긴급 정지(Main 에서 호출).
## 마스크맵(res://assets/maps/masks/map_nn_mask.png)이 있으면 픽셀 샘플링으로 지형·위험도 판정, 없으면 간선 속성 사용.

signal arrived(node_id: String, is_final: bool)
signal encounter(waves: Array, near_node: String)
signal stopped(reason: String)
signal progress_changed
signal arrived_field(pos: Vector2)  ## 자유 이동으로 들판의 한 지점에 도착

const SETTLEMENT_TYPES := ["city", "town", "station", "temple", "spring", "fort"]

var legs: Array = []
var leg_i: int = 0
var leg_px: float = 0.0          ## 현재 구간 진행 px
var tick_acc: float = 0.0
var _tick_from := Vector2(-1, -1)  ## 지난 생존 틱 지점 (조우 경감 평균용, -1 = 없음)
var moving: bool = false
var fast_forward: float = 1.0
var pos: Vector2 = Vector2.ZERO  ## 권역 지도 좌표(국경 구간은 보간)
var walked_total: float = 0.0    ## 패럴랙스 스크롤용 누적 px
var speed_now: float = 0.0
var terrain_now: String = "road"
var near_water := ""  ## 바다("sea")·강("river") 옆을 걷는 중(길 그림 고르기)
var danger_now: float = 0.0
static var _mask_cache: Dictionary = {} ## region -> Image | null  ([P2] 최근 MASK_CACHE_MAX 권역만 — 4K Image 하나가 ~33MB)
const MASK_CACHE_MAX := 3
const SEA_REGIONS := ["MAP_01", "MAP_02", "MAP_03", "MAP_04", "MAP_06", "MAP_07", "MAP_08", "MAP_10", "MAP_12", "MAP_15", "MAP_16", "MAP_17"]  ## 바다에 닿는 권역
var _last_mask_key := ""
var _last_mask_terrain := ""
var _last_mask_danger := 0.0
var _minute_acc: float = 0.0
# ---- 자유 이동(지도 오른쪽 클릭): 지형 마스크 A* 경로를 따라 걷는다
var free_mode: bool = false
var free_pts: PackedVector2Array = PackedVector2Array()
var free_i: int = 0              ## 다음에 향할 점
var free_dest: String = ""       ## 도착점이 거점이면 그 id
var _reveal_acc: float = 0.0
var _hinted: Dictionary = {}     ## 발견 조건이 안 맞는 은닉지 힌트를 한 번만


## 필드 행군 배율 (전투와 분리): 처음 길 ×field_pace_mult, 지나 본 간선 ×known_road_pace_mult
func pace_mult(leg: Dictionary) -> float:
	var mv: Dictionary = DataDB.overview.get("movement", {})
	var m := float(mv.get("field_pace_mult", 1.0)) * float(Settings.get_value("march_speed"))
	if GameState.walked_edges.has(_edge_key(leg)):
		m *= float(mv.get("known_road_pace_mult", 1.0))
	return m


func _edge_key(leg: Dictionary) -> String:
	if leg.has("pass"):
		return "pass:" + String(leg["pass"])
	var a := String(leg["from"])
	var b := String(leg["to"])
	return a + "|" + b if a < b else b + "|" + a


func px_per_li() -> float:
	return float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0))


func start(path: Array) -> void:
	visit = ""
	talk_pause = false
	free_mode = false
	legs = path
	leg_i = 0
	leg_px = 0.0
	_tick_from = DataDB.node_pos(String(legs[0]["from"])) if not legs.is_empty() else Vector2(-1, -1)
	for l in legs:
		if l.has("pass"):
			l["guard"] = [] if PassSystem.is_open(String(l["pass"])) else PassSystem.pack(String(l["pass"]))  # 떠날 때 지도에서 본 무리를 그대로 만난다
	moving = not legs.is_empty()
	pos = DataDB.node_pos(GameState.current_node)
	GameState.inside_node = false
	if moving:
		AudioManager.play_sfx("horse" if GameState.mounted() else "step")
		GameState.note("행군 시작 — %s (%.0f리)" % [DataDB.display_name(String(legs[-1]["to"])), TravelSystem.path_li(legs)])
		_begin_leg()


func stop(reason: String = "user") -> void:
	if not moving:
		return
	moving = false
	if free_mode:
		GameState.field_pos = pos
		if reason == "user":
			GameState.note("긴급 정지 — 들판(%s 부근)에서 멈췄습니다." % DataDB.display_name(nearest_node()))
		stopped.emit(reason)
		return
	if reason == "user":
		GameState.note("긴급 정지 — 현 위치(%s 부근)에서 멈췄습니다." % DataDB.display_name(String(legs[leg_i]["from"]) if leg_i < legs.size() else GameState.current_node))
	stopped.emit(reason)


func resume() -> void:
	if free_mode:
		if free_i < free_pts.size():
			moving = true
		return
	continue_march()


## 가던 길을 버린다(다른 수단으로 옮겨 갔거나 쓰러져 실려 갔을 때)
func drop_route() -> void:
	moving = false
	visit = ""
	talk_pause = false
	free_mode = false
	free_pts = PackedVector2Array()
	legs = []
	leg_i = 0
	leg_px = 0.0


func remaining_li() -> float:
	if free_mode:
		var d := 0.0
		var p := pos
		for i in range(free_i, free_pts.size()):
			d += p.distance_to(free_pts[i])
			p = free_pts[i]
		return d / px_per_li()
	var t := 0.0
	for i in range(leg_i, legs.size()):
		t += float(legs[i].get("li", 0.0))
	return t - leg_px / px_per_li()


func _leg() -> Dictionary:
	return legs[leg_i]


## 뱃길 구간은 즉시 처리(요금·일수)
func _begin_leg() -> void:
	while leg_i < legs.size() and String(_leg()["kind"]) == "ferry":
		var err := TravelSystem.ferry(_leg())
		if err != "":
			GameState.note(err)
			stop("ferry")
			return
		AudioManager.play_sfx("ferry_water")
		var to := String(_leg()["to"])
		var from := String(_leg()["from"])
		var sea_days := maxi(1, int(_leg().get("days", 1)) - CompanionSystem.ferry_days_reduction()) + int(_leg().get("work", false))
		leg_i += 1
		TravelSystem.arrive(to, false)
		SeaSystem.after_voyage(from, to, sea_days)
		pos = DataDB.node_pos(to)
		_tick_from = pos  # 뭍에 내린 자리부터 다시 잰다
		if leg_i >= legs.size():
			moving = false
			arrived.emit(to, true)
			return


func _process(delta: float) -> void:
	if free_mode:
		if moving:
			_process_free(delta)
		return
	if not moving or leg_i >= legs.size():
		return
	var leg := _leg()
	var from_p := DataDB.node_pos(String(leg["from"]))
	var to_p := DataDB.node_pos(String(leg["to"]))
	var length := float(leg["li"]) * px_per_li()
	_sample_mask(String(leg["kind"]))
	terrain_now = terrain_now if terrain_now != "" else String(leg["terrain"])
	speed_now = SurvivalSystem.speed_now(terrain_now)
	if speed_now <= 0.0:
		stop("exhausted")
		return
	var step := speed_now * delta * fast_forward * pace_mult(leg)
	leg_px += step
	walked_total += step
	tick_acc += step
	# 게임 시간은 '실제 속도'(배율 제외) 기준 거리로 계산 — 화면 배율을 바꿔도 하루 이동 거리는 동일
	_minute_acc += step / speed_now * float(DataDB.overview.get("movement", {}).get("game_minutes_per_walk_second", 24))
	if _minute_acc >= 1.0:
		GameState.advance_minutes(int(_minute_acc))
		_minute_acc -= float(int(_minute_acc))
	if String(leg["kind"]) == "border":
		pos = from_p.lerp(to_p, clampf(leg_px / maxf(length, 1.0), 0.0, 1.0)) if DataDB.region_of_node(String(leg["from"])) == DataDB.region_of_node(String(leg["to"])) else from_p
	else:
		pos = from_p.lerp(to_p, clampf(leg_px / maxf(length, 1.0), 0.0, 1.0))
	_light_map(DataDB.region_of_node(String(leg["from"])))
	var tick_px := float(DataDB.overview.get("survival", {}).get("tick_li", 10)) * px_per_li()
	while tick_acc >= tick_px and moving:
		tick_acc -= tick_px
		_on_tick(String(leg["from"]))
	if moving and not leg.get("guard", []).is_empty() and leg_px >= length * 0.5:  # 고갯마루: 길목을 지키는 무리(한 번)
		var guard: Array = leg["guard"]
		leg["guard"] = []
		GameState.flags["enc_grace_until"] = GameState.minutes + int(DataDB.overview.get("movement", {}).get("encounter", {}).get("grace_minutes", 0))
		moving = false
		encounter.emit([guard], String(leg["from"]))
	progress_changed.emit()
	if not moving:
		return
	var arrive_px := float(DataDB.overview.get("movement", {}).get("arrive_distance_px", 5.0))
	if length - leg_px <= arrive_px:
		_reach_node(String(leg["to"]))


var _lit_at := Vector2.INF


## 걸어간 둘레의 지도를 밝힌다(3리쯤마다 한 번)
func _light_map(region: String) -> void:
	if _lit_at != Vector2.INF and _lit_at.distance_to(pos) < MapRecord.CELL:
		return
	_lit_at = pos
	MapRecord.light(region, pos)


## 지금 넘고 있는 고개 id("" = 고갯길이 아님)
func pass_now() -> String:
	return String(_leg().get("pass", "")) if not free_mode and leg_i < legs.size() else ""


## 고개에서 물러남: 떠난 곳으로 되돌아온다
func retreat() -> void:
	var from := String(_leg()["from"])
	moving = false
	legs = []
	leg_i = 0
	leg_px = 0.0
	tick_acc = 0.0
	terrain_now = "road"
	pos = DataDB.node_pos(from)
	GameState.note("고개를 넘지 못하고 %s(으)로 물러났습니다." % DataDB.display_name(from))
	stopped.emit("retreat")


func _on_tick(near: String) -> void:
	var r := SurvivalSystem.tick(terrain_now)
	if r["stop"]:
		stop(String(r["reason"]))
		return
	_rumor()
	var hazard := String(DataDB.get_row(near).get("type", "")) == "hazard"
	var calm := TravelSystem.settlement_calm_along(_tick_from if _tick_from.x >= 0.0 else pos, pos)
	_tick_from = pos
	# 고갯길의 싸움은 고갯마루의 무리 하나뿐이라 우연한 조우는 없다
	if pass_now() == "" and not DemoMode.on() and GameState.rng.randf() < TravelSystem.encounter_chance(terrain_now, danger_now, hazard, calm):
		var waves := TravelSystem.roll_encounter(terrain_now, near, pos)
		if not waves.is_empty():
			var grace := int(DataDB.overview.get("movement", {}).get("encounter", {}).get("grace_minutes", 0))
			GameState.flags["enc_grace_until"] = GameState.minutes + grace  # 이번 전투 뒤 일정 시간은 조우 없음
			moving = false
			encounter.emit(waves, near)
			return
	var rev := RoadEventSystem.try_road_event(terrain_now, near, false, pos)
	if not rev.is_empty():
		stop("road_event")


func _reach_node(node_id: String) -> void:
	var pid := pass_now()
	if pid != "":
		PassSystem.on_crossed(pid)
	elif PassSystem.has_pass_beside(_leg()):
		PassSystem.on_road_taken()
	GameState.walked_edges[_edge_key(legs[leg_i])] = true
	leg_i += 1
	leg_px = 0.0
	pos = DataDB.node_pos(node_id)
	_tick_from = pos  # 권역이 바뀌면 지도 좌표도 달라진다
	var final := leg_i >= legs.size()
	var t := String(DataDB.get_row(node_id).get("type", ""))
	TravelSystem.arrive(node_id, false)
	if final or node_id == visit:
		moving = false
		visit = ""
		arrived.emit(node_id, final)
		return
	if t in SETTLEMENT_TYPES:
		GameState.note("%s 앞을 지나갑니다." % DataDB.display_name(node_id))
		if not GameState.dialogue_queue.is_empty():  # 이 고을에서 생긴 대화를 마친 뒤 가던 길을 잇는다(Main 이 부른다)
			moving = false
			talk_pause = true
			stopped.emit("talk")
			return
	_begin_leg()


var visit := ""          ## 길 위의 [들르기]로 고른, 지나는 길의 거점
var talk_pause := false  ## 지나는 거점에서 대화 때문에 멈춘 상태


## 목적지 전에 지나게 될 다음 거점 {id, li}. 없으면 {}
func next_stop() -> Dictionary:
	if free_mode or not moving:
		return {}
	var li := -leg_px / px_per_li()
	for i in range(leg_i, legs.size() - 1):
		var to := String(legs[i]["to"])
		li += float(legs[i].get("li", 0.0))
		if String(legs[i]["kind"]) != "ferry" and String(DataDB.get_row(to).get("type", "")) in SETTLEMENT_TYPES:
			return {"id": to, "li": maxf(li, 0.0)}
	return {}


# ------------------------------------------------------------ 자유 이동
## pts: 지도 좌표 경로(FreePath.find), dest_node: 도착점이 거점이면 그 id("" = 들판)
func start_free(pts: PackedVector2Array, dest_node: String = "") -> void:
	visit = ""
	talk_pause = false
	_ferried.clear()
	_last_land = pts[0] if pts.size() > 0 else pos
	_tick_from = pts[0] if pts.size() > 0 else Vector2(-1, -1)
	if pts.size() < 2:
		return
	free_mode = true
	legs = []
	free_pts = pts
	free_i = 1
	free_dest = dest_node
	pos = pts[0]
	moving = true
	GameState.inside_node = false
	GameState.field_pos = pos
	AudioManager.play_sfx("horse" if GameState.mounted() else "step")
	var where := DataDB.display_name(dest_node) if dest_node != "" else "들판 (%s 부근)" % DataDB.display_name(nearest_node(pts[pts.size() - 1]))
	GameState.note("행군 시작 — %s (%.0f리)" % [where, FreePath.length_li(pts)])


## 가장 가까운 (보이는) 거점
func nearest_node(p: Vector2 = Vector2.INF) -> String:
	if p == Vector2.INF:
		p = pos
	var best := GameState.current_node
	var bd := INF
	for n in DataDB.nodes_in(GameState.current_region):
		if not GameState.node_visible(n["id"]):
			continue
		var d := p.distance_to(DataDB.node_pos(n["id"]))
		if d < bd:
			bd = d
			best = String(n["id"])
	return best


func _process_free(delta: float) -> void:
	_sample_mask("free")
	if terrain_now == "":
		terrain_now = "road"
	speed_now = SurvivalSystem.speed_now(terrain_now)
	if speed_now <= 0.0:
		stop("exhausted")
		return
	var mv: Dictionary = DataDB.overview.get("movement", {})
	var step := speed_now * delta * fast_forward * float(mv.get("field_pace_mult", 1.0)) * float(Settings.get_value("march_speed"))
	var left := step
	var trail := PackedVector2Array([pos])  # 이번 프레임에 실제로 지나간 꺾은선(모퉁이 포함)
	while left > 0.0 and free_i < free_pts.size():
		var tgt := free_pts[free_i]
		var d := pos.distance_to(tgt)
		if d <= left:
			pos = tgt
			left -= d
			free_i += 1
		else:
			pos = pos.move_toward(tgt, left)
			left = 0.0
		trail.append(pos)
	_check_ferry(trail)
	if not moving:
		return
	walked_total += step
	tick_acc += step
	_reveal_acc += step
	_minute_acc += step / speed_now * float(mv.get("game_minutes_per_walk_second", 24))
	if _minute_acc >= 1.0:
		GameState.advance_minutes(int(_minute_acc))
		_minute_acc -= float(int(_minute_acc))
	if _reveal_acc >= px_per_li():  # 1리마다 근처 은닉지 확인
		_reveal_acc = 0.0
		_reveal_nearby()
	_light_map(GameState.current_region)
	var tick_px := float(DataDB.overview.get("survival", {}).get("tick_li", 10)) * px_per_li()
	while tick_acc >= tick_px and moving:
		tick_acc -= tick_px
		_on_tick(nearest_node())
	progress_changed.emit()
	if not moving:
		GameState.field_pos = pos
		return
	if free_i >= free_pts.size():
		moving = false
		if free_dest != "":
			TravelSystem.arrive(free_dest, false)
			arrived.emit(free_dest, true)
		else:
			GameState.field_pos = pos
			_hinted.clear()
			_reveal_nearby()
			for n in DataDB.nodes_in(GameState.current_region):  # 도착한 자리가 막 발견한 은닉지면 그곳으로 진입
				if n.get("hidden", false) and GameState.discovered.has(n["id"]) and pos.distance_to(DataDB.node_pos(n["id"])) <= 1.5 * px_per_li():
					TravelSystem.arrive(String(n["id"]), false)
					arrived.emit(String(n["id"]), true)
					return
			GameState.note("들판에 멈춰 섰습니다 — 가까운 거점: %s" % DataDB.display_name(nearest_node()))
			arrived_field.emit(pos)


var _ferried := {}  ## 이번 걸음에 이미 건넌 나루
var _last_land := Vector2.INF  ## 나루 물 위가 아닌 마지막 위치


## 걸어서 실제 나루(물 위)에 들어서면 뱃삯을 내고 배를 기다린다. 이벤트로 배다리가 놓였으면 무료·바로 건넘
func _check_ferry(trail: PackedVector2Array) -> void:
	var fid := ""
	var from_pos := trail[0]
	var hit := false
	for si in range(1, trail.size()):  # 빨리 감기·프레임 끊김으로 한 번에 여러 칸·모퉁이를 지나도 놓치지 않게 꺾은선을 따라 8px 간격 검사
		var a := trail[si - 1]
		var b := trail[si]
		var n := int(a.distance_to(b) / 8.0) + 1
		for k in n + 1:
			var sp := a.lerp(b, float(k) / n)
			fid = FreePath.ferry_at(GameState.current_region, sp)
			if fid != "" and not _ferried.has(fid):
				hit = true
				break
			if fid == "":
				_last_land = sp  # 나루 물 위에 들어서기 직전의 땅
		if hit:
			break
	if not hit:
		fid = ""
	if fid == "" or _ferried.has(fid):
		if FreePath.ferry_at(GameState.current_region, pos) == "":
			_last_land = pos  # 나루 물 위가 아닌 마지막 자리(뱃삯이 없을 때 돌아올 곳)
		return
	_ferried[fid] = true
	var c: Dictionary = DataDB.get_row(fid).get("crossing", {})
	var ev: Dictionary = c.get("event", {})
	if not ev.is_empty() and EventSystem.is_active(String(ev.get("id", ""))):
		AudioManager.play_sfx("ferry_water")
		GameState.note("%s — %s" % [String(ev.get("label", "배다리")), String(ev.get("note", "뱃삯 없이 건넌다"))])
		return
	var flood_err := TravelSystem.flood_block_reason(fid)
	if flood_err != "":
		_ferried.erase(fid)
		pos = _last_land if _last_land != Vector2.INF else from_pos
		moving = false
		free_mode = false
		GameState.field_pos = pos
		GameState.note(flood_err)
		stopped.emit("flood")
		return
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("ferry_fare", {})  # [H9] 00_overview 는 DataDB.overview
	var fare := int(c.get("fare", cfg.get("default_fare", 5)))
	var boat_disc := CompanionSystem.ferry_discount()
	if boat_disc > 0.0:
		fare = maxi(0, int(round(float(fare) * (1.0 - boat_disc))))
	if not GameState.spend_money(fare):
		_ferried.erase(fid)  # 다음에 돈을 들고 오면 다시 탈 수 있게
		pos = _last_land if _last_land != Vector2.INF else from_pos  # [H9] 강물 위에 서지 않고 물가로 돌아옴
		moving = false
		free_mode = false
		GameState.field_pos = pos
		GameState.note("%s 뱃삯 %d냥이 없어 건너지 못했습니다." % [String(c.get("label", "나루")), fare])
		stopped.emit("ferry")
		return
	AudioManager.play_sfx("ferry_water")
	GameState.advance_minutes(int(cfg.get("wait_minutes", 40)))
	GameState.note("%s에서 뱃삯 %d냥을 내고 배로 건넜다 (배 기다림 %d분)." % [String(c.get("label", "나루")), fare, int(cfg.get("wait_minutes", 40))])
	if GameState.minutes >= GameState.road_event_cd and GameState.rng.randf() < 0.15:
		if RoadEventSystem.try_water_scene("river", nearest_node(), [GameState.current_region], true):
			stop("event")


## 걸어가다 가까이 가면 은닉지를 발견: 반경 = 기본 + 사(士) 지식. 발견 방법이 [채집]·[야영] 등이면 힌트만
func _reveal_nearby() -> void:
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("free_reveal", {})
	var sa := int(GameState.party_knowledge().get("sa", 0))
	var rad := (float(cfg.get("radius_li", 4)) + float(cfg.get("radius_li_per_sa", 1)) * sa + float(GameState.buff_totals().get("reveal_radius_li", 0.0))) * px_per_li()
	for n in DataDB.nodes_in(GameState.current_region):
		if not n.get("hidden", false) or GameState.discovered.has(n["id"]):
			continue
		if pos.distance_to(DataDB.node_pos(n["id"])) > rad:
			_hinted.erase(String(n["id"]))  # 멀어졌으면 다음에 다가갈 때 다시 판정(나중에 의뢰를 받고 다시 온 경우)
			continue
		var nid := String(n["id"])
		HiddenSystem.sight(nid, "걷다가 눈에 띈 곳: ")
		if pos.distance_to(DataDB.node_pos(nid)) <= 1.5 * px_per_li() and not _hinted.has(nid):
			_hinted[nid] = true  # 한 번 다가갈 때 한 번만 판정
			HiddenSystem.try_discover(nid, "search")


## 행군 중 소문: 주변 은닉지를 탐색 없이 가끔 발견
func _rumor() -> void:
	var r: Dictionary = DataDB.overview.get("facilities", {}).get("rumor", {})
	var sa := int(GameState.party_knowledge().get("sa", 0))
	var rad := (float(r.get("radius_li", 8)) + float(r.get("radius_li_per_sa", 1)) * sa) * px_per_li()
	var ch := float(r.get("chance_per_tick", 0.12)) + float(r.get("chance_per_sa", 0.02)) * sa
	for n in DataDB.nodes_in(GameState.current_region):
		if n.get("hidden", false) and not GameState.discovered.has(n["id"]) and pos.distance_to(DataDB.node_pos(n["id"])) <= rad:
			if GameState.rng.randf() < ch:
				HiddenSystem.add_rumor(String(n["id"]), "길손들의 소문:")
			return


## 가던 길을 잇는다. 다음이 뱃길이면 배에 오른다
func continue_march() -> void:
	talk_pause = false
	if leg_i < legs.size():
		moving = true
		_begin_leg()


# ------------------------------------------------------------ 마스크맵 (완전판 2.2 → 채널 인코딩 보정안)
## R: 0–31 통행불가 · 32–95 수계 · 96–191 산악 · 192–255 평지/관로  |  G: 위험도(0~255)  |  B: ≥128 나루·도하 지점
## 권역 마스크 그림(없으면 null). 행군과 지도 안내가 같은 그림을 읽는다
static func mask_image(reg: String) -> Image:
	if not _mask_cache.has(reg):
		var path := String(DataDB.get_row(reg).get("mask_texture", ""))
		var img: Image = null
		if path != "" and ResourceLoader.exists(path):
			var tex: Texture2D = load(path)
			if tex != null:
				img = tex.get_image()
				if img != null and img.is_compressed():
					img.decompress()
		_mask_cache[reg] = img
		while _mask_cache.size() > MASK_CACHE_MAX:  # 가장 오래 전에 넣은 권역부터 해제
			_mask_cache.erase(_mask_cache.keys()[0])
	else:  # 최근 사용 순서로 맨 뒤에 (이미 맨 뒤면 딕셔너리 재해싱 생략)
		var keys := _mask_cache.keys()
		if not keys.is_empty() and String(keys[-1]) != reg:
			var keep = _mask_cache[reg]
			_mask_cache.erase(reg)
			_mask_cache[reg] = keep
	return _mask_cache[reg]


func _sample_mask(kind: String) -> void:
	terrain_now = ""
	danger_now = 0.0
	if kind == "border" or kind == "ferry":
		return
	var reg := GameState.current_region
	var im := mask_image(reg)
	if im == null:
		return
	var ms: Array = DataDB.docs.get("regions.json", {}).get("map_size", [3840, 2160])
	var x := clampi(int(pos.x / float(ms[0]) * im.get_width()), 0, im.get_width() - 1)
	var y := clampi(int(pos.y / float(ms[1]) * im.get_height()), 0, im.get_height() - 1)
	var mkey := "%s|%d|%d" % [reg, x, y]
	if mkey == _last_mask_key and _last_mask_terrain != "":
		terrain_now = _last_mask_terrain
		danger_now = _last_mask_danger
		return
	var c: Color = im.get_pixel(x, y)
	var r := int(c.r8)
	near_water = _water_kind(im, x, y, reg)
	if r < 32:
		terrain_now = "mountain"  # 통행불가 픽셀 위 간선은 험로로 취급(데이터 간선 우선)
	elif r < 96:
		terrain_now = "water"
	elif r < 192:
		terrain_now = "mountain"
	else:
		terrain_now = "road"
	danger_now = c.g
	_last_mask_key = mkey
	_last_mask_terrain = terrain_now
	_last_mask_danger = danger_now

## 주변에 물이 있으면 바다인지 강인지. 바닷가 권역에서 물이 넓게 퍼져 있으면 바다
static func _water_kind(im: Image, x: int, y: int, reg: String) -> String:
	var near := 0
	for d in [Vector2i(-6, 0), Vector2i(6, 0), Vector2i(0, -6), Vector2i(0, 6), Vector2i(-4, -4), Vector2i(4, 4), Vector2i(-4, 4), Vector2i(4, -4)]:
		if _is_water(im, x + d.x, y + d.y):
			near += 1
	if near == 0:
		return ""
	if not (reg in SEA_REGIONS):
		return "river"
	var wide := 0
	for gx in range(-3, 4):
		for gy in range(-3, 4):
			if _is_water(im, x + gx * 9, y + gy * 9):
				wide += 1
	return "sea" if wide >= 20 else "river"


static func _is_water(im: Image, x: int, y: int) -> bool:
	var v: int = im.get_pixel(clampi(x, 0, im.get_width() - 1), clampi(y, 0, im.get_height() - 1)).r8
	return v >= 32 and v < 96
