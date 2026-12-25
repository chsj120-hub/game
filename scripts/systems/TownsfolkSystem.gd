class_name TownsfolkSystem
extends RefCounted
## 거점 엑스트라 NPC — "사람들과 이야기" (data/25_townsfolk.json)
##  · 거점마다 조건(노드 유형·시설·권역·노드)에 맞는 사람 2~3명이 날마다 바뀌어 나타난다.
##  · 말을 걸면 인사 한 줄 + 귀띔 한 줄: 숨은 곳 소문 · 특산물 시세 · 강 건널 곳 · 진행 중 이야기 · 가까운 거점 길
##  · 같은 사람의 귀띔은 하루 한 번(GameState.flags "talk:<노드>:<역할>" = 날짜). 대화 한 번에 20분.

const DIR8 := ["동", "남동", "남", "남서", "서", "북서", "북", "북동"]


## 받침에 따라 조사 고르기: _j("한강", "을", "를") → "한강을"
static func _j(word: String, with_final: String, without: String) -> String:
	if word == "":
		return word
	var c := word.unicode_at(word.length() - 1)
	if c >= 0xAC00 and c <= 0xD7A3:
		return word + (with_final if (c - 0xAC00) % 28 != 0 else without)
	return word + with_final


static func _doc() -> Dictionary:
	return DataDB.docs.get("25_townsfolk.json", {})


static func _fits(role: Dictionary, nid: String) -> bool:
	var n := DataDB.get_row(nid)
	var w: Dictionary = role.get("where", {})
	if w.has("nodes") and not (nid in w["nodes"]):
		return false
	if w.has("flag") and not bool(GameState.flags.get(String(w["flag"]), false)):
		return false  # 이야기가 진행돼야 나타나는 사람(예: 거점 건물이 열린 뒤의 안내인)
	if w.has("class") and GameState.class_id != String(w["class"]):
		return false  # 안내인은 자기 주인공에게만 보인다
	if w.has("types") and not (String(n.get("type", "")) in w["types"]):
		return false
	if w.has("regions") and not (String(n.get("region", "")) in w["regions"]):
		return false
	if w.has("facilities"):
		var ok := false
		for f in w["facilities"]:
			if f in n.get("facilities", []):
				ok = true
				break
		if not ok:
			return false
	return true


## 오늘 이 거점에 있는 사람들 [{role, name, ...}] — 노드 지정 인물이 먼저, 나머지는 날마다 섞임
static func people_here(nid: String = "") -> Array:
	if nid == "":
		nid = GameState.current_node
	var fixed := []
	var pool := []
	for r in _doc().get("roles", []):
		if not _fits(r, nid):
			continue
		if r.get("where", {}).has("nodes"):
			fixed.append(r)
		else:
			pool.append(r)
	var seed := hash("%s:%d" % [nid, GameState.day()])
	pool.sort_custom(func(a, b): return hash("%s%d" % [a["id"], seed]) < hash("%s%d" % [b["id"], seed]))
	var out := fixed + pool
	return out.slice(0, int(_doc().get("max_people", 3)))


## 사람들이 어울리는 시설에 있다: 시설이 지정된 인물은 그 시설에, 지정이 없는 인물은 관아·주막·장터 중 첫 곳에 둔다
static func fac_of(role: Dictionary, nid: String = "") -> String:
	var n := DataDB.get_row(nid if nid != "" else GameState.current_node)
	var facs: Array = n.get("facilities", [])
	if String(role.get("id", "")).begins_with("guide_") and OutpostSystem.has_home() and (nid if nid != "" else GameState.current_node) == GameState.home_node:
		return "homestead"  # 거점 안내인은 거점 건물 안에 있다
	for f in role.get("where", {}).get("facilities", []):
		if f in facs:
			return String(f)
	for f in ["gwana", "jumak", "market", "market5", "gaekju"]:
		if f in facs:
			return f
	return ""


static func people_at(fac: String) -> Array:
	return people_here().filter(func(r): return fac_of(r) == fac)


## 목록 아이콘용 초상 id (이름이 정해진 인물은 전용 초상)
static func portrait_id(role: Dictionary) -> String:
	return String(DialogueSystem.NAMED_NPC_PORTRAIT.get("%s:%s" % [role["id"], role["name"]], "npc_" + String(role["id"])))


static func speaker(role: Dictionary) -> String:
	return "npc:%s:%s" % [role["id"], role["name"]]


## 대화 장면을 만들고(귀띔 효과 적용) 대화 대기열에 넣는다
static func talk(role: Dictionary) -> void:
	var gs := GameState
	var nid := gs.current_node
	var who := speaker(role)
	var lines: Array = role.get("lines", ["…"])
	var greet := String(lines[abs(hash("%s%d%d" % [role["id"], gs.day(), gs.minutes / 60])) % lines.size()])
	var known := RegionStamps.greeting(gs.current_region, absi(hash(role["id"])) + gs.day())  # 고장 도장을 모은 곳에서는 알아본다
	if known != "" and gs.day() % 2 == 0:
		greet = known
	var key := "talk:%s:%s" % [nid, role["id"]]
	var hint := ""
	var lore := {}
	if int(gs.flags.get(key, -1)) == gs.day():
		hint = "오늘은 더 해 줄 이야기가 없구려. 내일 또 들르시오."
	else:
		hint = _hint(role)
		gs.flags[key] = gs.day()
		gs.add_hint("들은 말", "%s (%s): %s" % [String(role.get("name", "")), DataDB.display_name(nid), hint])
		lore = SpecialSystem.hear_daily()
	gs.advance_minutes(int(_doc().get("talk_minutes", 20)))
	var d := {"bg": nid, "title": "%s · 사람들과 이야기" % DataDB.display_name(nid), "cast": ["hero", who],
		"lines": [{"who": who, "text": greet}, {"who": who, "text": hint}] + (SpecialSystem.hear_lines(lore, who) if not lore.is_empty() else [])}
	gs.dialogue_queue.append({"dialogue": d})
	gs.dialogue_requested.emit()


static func _hint(role: Dictionary) -> String:
	var order: Array = role.get("hints", []).duplicate()
	for k in ["rumor", "event", "crossing", "trade", "route"]:
		if not (k in order):
			order.append(k)
	for k in order:
		var t := ""
		match String(k):
			"rumor": t = _rumor(role)
			"event": t = _event()
			"crossing": t = _crossing()
			"trade": t = _trade()
			"route": t = _route()
		if t != "":
			return t
	return "요즘은 조용하구려. 몸조심하시오."


static func _dir_li(from: String, to: String) -> String:
	return dir_li(from, to)


## 방향·거리 말하기. HiddenSystem 의 숨은 장소 단서도 같은 말투를 쓴다
static func dir_of(from: String, to: String) -> String:
	return _dir_name(DataDB.node_pos(to) - DataDB.node_pos(from))


static func _dir_name(v: Vector2) -> String:
	return DIR8[int(round(fposmod(atan2(v.y, v.x), TAU) / (TAU / 8.0))) % 8]


static func round_li(li: float) -> int:
	return int(round(li / 5.0)) * 5 if li >= 10.0 else maxi(1, int(round(li)))


static func dir_li(from: String, to: String) -> String:
	return dir_li_from(DataDB.node_pos(from), DataDB.node_pos(to))


static func dir_li_from(from: Vector2, to: Vector2) -> String:
	var v := to - from
	return "%s쪽으로 %d리쯤" % [_dir_name(v), round_li(v.length() / float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0)))]


## 이 권역에서 아직 모르는 은닉지 하나 → 소문 +1
static func _rumor(role: Dictionary) -> String:
	var gs := GameState
	var here := gs.current_node
	var best := ""
	var bd := INF
	for n in DataDB.nodes_in(gs.current_region):
		var id := String(n["id"])
		if not n.get("hidden", false) or gs.discovered.has(id):
			continue
		if HiddenSystem.rumor_count(id) >= int(HiddenSystem.reqs(id)["rumors"]):
			continue
		var d := DataDB.node_pos(here).distance_to(DataDB.node_pos(id))
		if d < bd:
			bd = d
			best = id
	if best == "":
		return ""
	HiddenSystem.add_rumor(best, "%s에게 들은 이야기:" % String(role["name"]))
	var talk := String(HiddenSystem.PLACE_TALK.get(String(DataDB.get_row(best).get("type", "")), "옛 자취라는"))
	return "%s에 아무도 모르는 곳이 있다더군요. %s 말도 있는데, 가 본 사람을 못 봤소." % [HiddenSystem.clue_text(best), talk]


## 진행 중인 이야기(이벤트)의 다음 장소
static func _event() -> String:
	for eid in GameState.events_state.keys():
		if not EventSystem.is_active(String(eid)):
			continue
		var st := EventSystem.current_stage(String(eid))
		var node := String(st.get("node", ""))
		if node == "" or node == GameState.current_node:
			continue
		return "듣자 하니 %s에서 '%s' 일로 사람을 찾는다더군요. %s 가면 되오." % [DataDB.display_name(node),
			String(EventSystem.definition(String(eid)).get("name", "")), _dir_li(GameState.current_node, node) if DataDB.region_of_node(node) == GameState.current_region else "다른 고을이니 길을 넉넉히 잡고"]
	return ""


## 가장 가까운 실제 나루·다리
static func _crossing() -> String:
	var here := GameState.current_node
	var best := {}
	var bd := INF
	for n in DataDB.nodes_in(GameState.current_region):
		if not n.has("crossing") or String(n["id"]) == here:
			continue
		var d := DataDB.node_pos(here).distance_to(DataDB.node_pos(String(n["id"])))
		if d < bd:
			bd = d
			best = n
	if best.is_empty():
		return ""
	var c: Dictionary = best["crossing"]
	var fare := int(DataDB.overview.get("movement", {}).get("ferry_fare", {}).get("default_fare", 5))
	var how := "뱃삯 %d냥이면 건너 주오" % fare if String(c.get("kind", "")) == "나루" else "다리라 그냥 건너면 되오"
	var msg := "%s 건너려면 %s(%s)로 가시오. %s 있고, %s." % [_j(String(c.get("river", "강")), "을", "를"), String(c.get("label", best["name"])),
		String(c.get("kind", "")), _dir_li(here, String(best["id"])), how]
	if TravelSystem.is_flood_active():
		msg += " 허나 큰비로 물이 불었으니 나루 사정을 살피시오."
	return msg


## 이 권역 특산물 + 비싸게 팔리는 먼 고을
static func _trade() -> String:
	var news := MarketEventSystem.rumor_line()
	if news != "" and abs(hash("%d%s" % [GameState.day(), GameState.current_node])) % 2 == 0:
		return news
	var gs := GameState
	var mine := []
	for s in DataDB.table("03_specialties.json", "specialties"):
		if String(s.get("region", "")) == gs.current_region and (not s.get("only_here", false) or String(s["node"]) == gs.current_node):
			mine.append(s)
	if mine.is_empty():
		return ""
	var sp: Dictionary = mine[abs(hash("%d%s" % [gs.day(), gs.current_node])) % mine.size()]
	var adj: Array = DataDB.get_row(gs.current_region).get("adjacent", [])
	var far := []
	for r in DataDB.regions():
		if String(r["id"]) != gs.current_region and not (String(r["id"]) in adj):
			far.append(String(r["name"]))
	var where := String(far[abs(hash(sp["id"])) % far.size()]) if far.size() > 0 else "먼 고을"
	return "여기 %s %d냥 남짓인데, 멀리 %s 쪽 장터에 가져가면 곱절 가까이 받는다오." % [_j(String(sp["name"]), "은", "는"), int(sp.get("base_price", 0)), where]


## 아직 안 가 본 가까운 거점
static func _route() -> String:
	var gs := GameState
	var here := gs.current_node
	var best := ""
	var bd := INF
	for n in DataDB.nodes_in(gs.current_region):
		var id := String(n["id"])
		if n.get("hidden", false) or id == here or gs.visited_nodes.has(id):
			continue
		var d := DataDB.node_pos(here).distance_to(DataDB.node_pos(id))
		if d < bd:
			bd = d
			best = id
	if best == "":
		return ""
	return "%s에는 가 보셨소? %s 가면 되오. %s" % [DataDB.display_name(best), _dir_li(here, best),
		String(DataDB.get_row(best).get("note", "")).left(40)]
