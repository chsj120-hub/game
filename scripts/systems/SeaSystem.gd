class_name SeaSystem
extends RefCounted
## 바다: 뱃삯 계산(짐·일행 웃돈) · 내 배(항구에 매어 두고 항구로만 다닌다) · 바다에서 만나는 일.
## 항구와 물길은 31_sea.json, 배의 상태는 flags["boats"] = {배 id: {port, paid, ready}} 에 둔다.

const PARTY_FEE := 0.2        ## 동행 한 사람마다
const LOAD_FEES := [[0.8, 0.4], [0.5, 0.2]]  ## 짐 비율이 이보다 크면 붙는 웃돈
const FARE_CAP := 2.0         ## 웃돈을 다 더해도 두 배까지
const UPKEEP_MAX_DAYS := 30   ## 정박료는 아무리 밀려도 한 달 치
const EVENT_BASE := 0.35      ## 뱃길에서 일이 생길 확률(하루 뱃길)
const EVENT_PER_DAY := 0.12


static func doc() -> Dictionary:
	return DataDB.docs.get("31_sea.json", {})


# ================================================================ 뱃삯
## 김만덕의 1장(섬을 오가며 배우는 동안)에는 짐·일행 웃돈을 받지 않는다
static func surcharge_waived() -> bool:
	var gs := GameState
	return gs.class_id == "cls_merchant" and gs.events_state.has("ev_main_mandeok") and not OutpostSystem.has_home()


## 뱃삯과 그 까닭 {fare, lines}. 웃돈을 붙인 다음 비·깎아 주는 값을 셈한다. 0냥 뱃길은 늘 0냥
static func fare_quote(leg: Dictionary) -> Dictionary:
	var gs := GameState
	var base := int(leg.get("fare", 0))
	if base <= 0:
		return {"fare": 0, "lines": []}
	var f: Dictionary = DataDB.overview.get("facilities", {}).get("ferry", {})
	var lines := ["기본 %d냥" % base]
	var add := 0.0
	if not surcharge_waived():
		if not gs.party.is_empty():
			add += PARTY_FEE * gs.party.size()
			lines.append("일행 %d명 +%d%%" % [gs.party.size(), int(round(PARTY_FEE * gs.party.size() * 100))])
		var load := gs.weight_ratio()
		for row in LOAD_FEES:
			if load > float(row[0]):
				add += float(row[1])
				lines.append("무거운 짐 +%d%%" % int(round(float(row[1]) * 100)))
				break
	var fare := int(base * minf(FARE_CAP, 1.0 + add))
	if gs.weather == "rain" and not CompanionSystem.has_boatman():
		fare = int(fare * float(f.get("fare_mult_rain", 1.5)))
		lines.append("궂은 날 ×%.1f" % float(f.get("fare_mult_rain", 1.5)))
	var per_sang := float(f.get("sang_discount_per_rank", 0.0))  # 상(商) 지식 랭크당 뱃삯 할인
	var sang := int(gs.knowledge.get("sang", 0))
	if per_sang > 0.0 and sang > 0:
		fare = int(fare * maxf(0.5, 1.0 - per_sang * float(sang)))
		lines.append("흥정 −%d%%" % int(round(minf(0.5, per_sang * sang) * 100)))
	var boat_disc := CompanionSystem.ferry_discount()
	if boat_disc > 0.0:
		fare = maxi(0, int(round(float(fare) * (1.0 - boat_disc))))
		lines.append("사공 동행 −%d%%" % int(round(boat_disc * 100)))
	return {"fare": fare, "lines": lines}


# ================================================================ 내 배
static func is_boat(id: String) -> bool:
	return DataDB.sheet_of(id) == "07_mounts.json:mounts" and String(DataDB.get_row(id).get("terrain", "")) == "water"


static func owned() -> Array:
	return GameState.inventory.keys().filter(func(id): return is_boat(String(id)))


static func is_port(nid: String) -> bool:
	return nid in doc().get("ports", [])


## 배를 타고 갈 줄 아는 곳인가: 지도에 있는 곳이거나, 소문이나 이야기로 들은 섬
static func known(nid: String) -> bool:
	return GameState.node_visible(nid) or bool(DataDB.get_row(nid).get("by_sea", false)) and HiddenSystem.clue_level(nid) > 0


static func spec(id: String) -> Dictionary:
	return doc().get("boats", {}).get(id, {"km_per_day": 90, "max_km": 180, "upkeep": 2})


## 배를 매어 둔 기록. 처음 보는 배는 가장 가까운 항구에 매어 둔다
static func boat(id: String) -> Dictionary:
	var gs := GameState
	var all: Dictionary = gs.flags.get("boats", {})
	if not all.has(id):
		all[id] = {"port": nearest_port(gs.current_node), "paid": gs.day(), "ready": gs.day()}
		gs.flags["boats"] = all
	return all[id]


static func nearest_port(nid: String) -> String:
	if is_port(nid):
		return nid
	var here: Array = DataDB.get_row(nid).get("geo", [])
	var best := "ND_17_FORT_HWABUKJIN"
	var best_d := INF
	for p in doc().get("ports", []):
		var g: Array = DataDB.get_row(String(p)).get("geo", [])
		if here.size() < 2 or g.size() < 2 or not GameState.node_visible(String(p)):
			continue
		var d := Vector2((float(g[1]) - float(here[1])) * 0.8, float(g[0]) - float(here[0])).length()
		if d < best_d:
			best_d = d
			best = String(p)
	return best


## 배를 얻었을 때(가게·의뢰 보상)
static func on_gain(id: String) -> void:
	var all: Dictionary = GameState.flags.get("boats", {})
	all.erase(id)
	GameState.flags["boats"] = all
	GameState.note("%s을(를) %s 나루에 매어 두었습니다. 나루터의 [뱃길 선택]에서 몰고 나갑니다." % [DataDB.display_name(id), DataDB.display_name(String(boat(id)["port"]))])


## 배는 들고 다니지 못한다 — 탈것 칸에 배가 들어 있으면 내린다(불러오기 뒤)
static func unequip_boats() -> void:
	if is_boat(String(GameState.equipped.get("mount", ""))):
		GameState.equipped.erase("mount")


## 밀린 정박료(냥)
static func upkeep_due(id: String) -> int:
	return int(spec(id)["upkeep"]) * clampi(GameState.day() - int(boat(id)["paid"]), 0, UPKEEP_MAX_DAYS)


## 항구에서 항구까지 물길 {항구: km}. 바닷가를 따라 이어진 물길만 간다
static func _km_from(port: String, max_km: float) -> Dictionary:
	var out := {port: 0.0}
	var todo := [port]
	while not todo.is_empty():
		var cur: String = todo.pop_front()
		for l in doc().get("links", []):
			var nx := String(l[1]) if String(l[0]) == cur else (String(l[0]) if String(l[1]) == cur else "")
			if nx == "":
				continue
			var d := float(out[cur]) + float(l[2])
			if d <= max_km and (not out.has(nx) or d < float(out[nx])):
				out[nx] = d
				todo.append(nx)
	return out


static func days_for(id: String, km: float) -> int:
	return maxi(1, int(ceil(km / float(spec(id)["km_per_day"]))) - CompanionSystem.ferry_days_reduction())


## 이 배가 지금 항구에서 갈 수 있는 곳 [{to, km, days}] (가까운 곳부터)
static func routes(id: String) -> Array:
	var from := String(boat(id)["port"])
	var km := _km_from(from, float(spec(id)["max_km"]))
	var blocked := EventSystem.blocked_nodes()
	var out := []
	for to in km.keys():
		if to == from or to in blocked or not known(String(to)):
			continue
		out.append({"to": to, "km": km[to], "days": days_for(id, float(km[to]))})
	out.sort_custom(func(a, b): return float(a["km"]) < float(b["km"]))
	return out


## 배를 몰고 간다. 반환: 오류 문구("" = 도착할 준비가 됨). 도착 처리는 부른 쪽에서 TravelSystem.arrive 로 한다
static func sail(id: String, to: String) -> String:
	var gs := GameState
	var b := boat(id)
	if gs.current_node != String(b["port"]) or gs.in_field():
		return "배는 %s에 매여 있습니다" % DataDB.display_name(String(b["port"]))
	if int(b["ready"]) > gs.day():
		return "배가 아직 오는 중입니다 (%d일 뒤)" % (int(b["ready"]) - gs.day())
	if gs.weather == "storm":
		return "풍랑이 심해 배를 띄울 수 없습니다"
	var r := routes(id).filter(func(x): return String(x["to"]) == to)
	if r.is_empty():
		return "이 배로는 갈 수 없는 곳입니다"
	var due := upkeep_due(id)
	if not gs.spend_money(due):
		return "밀린 정박료 %d냥을 내야 배를 풀어 줍니다" % due
	gs.advance_minutes(int(r[0]["days"]) * 1440)
	b["port"] = to
	b["paid"] = gs.day()
	b["ready"] = gs.day()
	gs.note("%s을(를) 몰아 물길 %d일%s" % [DataDB.display_name(id), int(r[0]["days"]), " (정박료 −%d냥)" % due if due > 0 else ""])
	return ""


## 다른 항구에 있는 배를 이곳으로 불러올 때 {cost, days}. 물길이 아주 멀어도 뱃사람을 사면 온다
static func call_quote(id: String) -> Dictionary:
	var km: float = float(_km_from(String(boat(id)["port"]), 9999.0).get(GameState.current_node, 1200.0))
	return {"cost": upkeep_due(id) + 20 + int(km * 0.15), "days": maxi(1, int(ceil(km / float(spec(id)["km_per_day"]))))}


static func call_boat(id: String) -> String:
	var gs := GameState
	if not is_port(gs.current_node):
		return "나루터가 있는 항구에서만 배를 부를 수 있습니다"
	var q := call_quote(id)
	if not gs.spend_money(int(q["cost"])):
		return "뱃사람 품삯 %d냥이 모자랍니다" % int(q["cost"])
	var b := boat(id)
	b["port"] = gs.current_node
	b["ready"] = gs.day() + int(q["days"])
	b["paid"] = int(b["ready"])
	gs.note("뱃사람을 보냈습니다. %s이(가) %d일 뒤 이 나루에 닿습니다. (−%d냥)" % [DataDB.display_name(id), int(q["days"]), int(q["cost"])])
	return ""


# ================================================================ 뱃길 장면과 바다에서 만나는 일
## 뱃길을 건넌 뒤(뱃삯·날짜·도착이 모두 정해진 다음) 부른다: 배가 가는 장면을 띄우고, 가끔 일 하나를 만난다
static func after_voyage(from: String, to: String, days: int, boat_id: String = "") -> void:
	var gs := GameState
	gs.reveal_queue.append({"kind": "voyage", "from": from, "to": to, "days": days, "boat": boat_id})
	if not gs.node_visible(to):  # 소문만 듣고 찾아온 섬
		gs.discover(to)
	if gs.tutorial_id != "" and gs.tutorial_step < 11:
		return
	if gs.rng.randf() >= minf(0.7, EVENT_BASE + EVENT_PER_DAY * float(days - 1)):
		return
	var regs := [DataDB.region_of_node(from), DataDB.region_of_node(to)]
	var wreck := wreck_on_way(from, to)
	if wreck != "" and gs.rng.randf() < float(doc()["wrecks"]["chance"]) and wreck_scene(wreck, to):
		return
	if fight_ready() and gs.rng.randf() < float(doc()["fights"]["chance"]) and fight_scene(to, regs, boat_id != ""):
		return
	RoadEventSystem.try_water_scene("sea", to, regs)


# ---------------------------------------------------------------- 침몰선 소문
## 이 뱃길이 곁을 지나는, 아직 소문이 모자란 침몰선("" = 없음)
static func wreck_on_way(from: String, to: String) -> String:
	var a := _km_from(from, 9999.0)
	var b := _km_from(to, 9999.0)
	if not a.has(to):
		return ""
	var wr: Dictionary = doc().get("wrecks", {})
	for nid in wr:
		if not (wr[nid] is Array) or GameState.discovered.has(nid) or HiddenSystem.rumor_count(nid) >= int(HiddenSystem.reqs(nid)["rumors"]):
			continue
		for l in wr[nid]:
			for p in [[l[0], l[1]], [l[1], l[0]]]:
				if a.has(p[0]) and b.has(p[1]) and float(a[p[0]]) + _link_km(p[0], p[1]) + float(b[p[1]]) <= float(a[to]) + 0.5:
					return String(nid)
	return ""


static func _link_km(x: String, y: String) -> float:
	for l in doc()["links"]:
		if (l[0] == x and l[1] == y) or (l[0] == y and l[1] == x):
			return float(l[2])
	return INF


static func wreck_scene(wreck: String, near: String) -> bool:
	var dlg := RoadEventSystem.pick_water_scene("sea_wreck", near, [])
	if dlg.is_empty():
		return false
	for c in dlg["choices"]:
		c["effects"]["rumor"] = wreck
	GameState.request_dialogue(dlg)
	return true


# ---------------------------------------------------------------- 바다 싸움
## 지금 해적 같은 무리를 만나도 되는가: 신분 2부터, 싸울 몸이고, 얼마 전에 만나지 않았을 때
static func fight_ready() -> bool:
	var gs := GameState
	var f: Dictionary = doc()["fights"]
	return gs.rank >= int(f["rank_min"]) and not surcharge_waived() and gs.hp >= gs.hp_max() * 0.5 \
		and gs.day() - int(gs.flags.get("sea_fight_day", -999)) >= int(f["gap_days"])


static func _by_rank(row: Array) -> Variant:
	return row[clampi(GameState.rank - 2, 0, row.size() - 1)]


## 내 배이거나 사공 동료가 있으면 달아날 때 잃는 것이 없다
static func fight_scene(near: String, regs: Array, own_boat: bool) -> bool:
	var gs := GameState
	var dlg := RoadEventSystem.pick_water_scene("sea_fight", near, regs)
	if dlg.is_empty():
		return false
	gs.flags["sea_fight_day"] = gs.day()
	var toll := int(_by_rank(doc()["fights"]["toll"]))
	var free := own_boat or CompanionSystem.has_boatman()
	for c in dlg["choices"]:
		match String(c.get("act", "")):
			"pay":
				c["text"] = String(c["text"]).replace("{toll}", str(toll))
				c["req"] = {"money": toll}
				c["effects"] = {"money": -toll}
			"flee":
				c["free"] = free
				c["text"] += " (%s)" % ("잃는 것 없음" if free else SpecialSystem.flee_text(FLEE))
	gs.request_dialogue(dlg)
	return true


const FLEE := {"terrain": "water"}  ## 남의 배로 달아날 때 잃는 것은 싸우다 도망칠 때와 같다(먼저 달아나는 쪽이 손해가 되지 않게)


## 선택지의 act 를 처리한다. 싸움이 시작되면 true
static func on_choice(host, dlg: Dictionary, choice: Dictionary) -> bool:
	match String(choice.get("act", "")):
		"flee":
			if not bool(choice.get("free", false)):
				SpecialSystem.apply_flee(FLEE)
		"fight":
			var foe: Dictionary = doc()["fights"]["foes"][String(dlg["sea_fight"])]
			host._begin_battle({"id": "sea_fight", "name": String(foe["name"]), "waves": [_by_rank(foe["waves"])], "terrain": "water", "sea": true,
				"enemy_scale": float(_by_rank(foe["scale"])), "resume_travel": bool(dlg.get("resume_travel", false))}, "")
			return true
	return false


## 나루터 목록에 붙이는 장사 귀띔: 이 고장 물건이 저쪽에서 얼마나 귀한가
static func trade_tip(to: String) -> String:
	var hops := TradeSystem.region_hops(GameState.current_region, DataDB.region_of_node(to))
	return "" if hops <= 0 else "이 고장 특산물 값 ×%.1f" % Balance.trade_sell_mult(hops)
