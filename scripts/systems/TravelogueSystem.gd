class_name TravelogueSystem
extends RefCounted
## 숨은 곳 발견 장면과 《유람록》(30_travelogue.json).
##  · 발견: GameState.discover() 가 reveal_queue 에 넣고, 화면(RevealFlow)이 한가할 때 꺼내 그림·이름·글로 한 번 보여 준다
##  · 유람록: 풍경이 이름난 곳에 처음 들어서면 짧은 장면이 나오고, 남길 한 줄을 고르면 한 쪽이 채워진다
##    보상은 작은 지식·친밀도와 화첩 「팔도 절경 진경」 한 장. 전투 능력은 올리지 않는다(화첩이 주던 체력 +1 은 그대로)
## 기록은 flags["travelogue"] = {쪽 id: {day, term, party[], line, best}}


static func doc() -> Dictionary:
	return DataDB.docs.get("30_travelogue.json", {})


## 풍경이 아니라 옛 자취를 보러 가는 곳(비석·관아·다리 …). 사람이 지은 건물이 있으면 이쪽으로 친다. 장소 유형은 같은 scenic 이고 이름표만 "사적"
static func is_historic(nid: String) -> bool:
	return String(DataDB.get_row(nid).get("type_label", "")) == "사적"


# ------------------------------------------------------------ 발견 장면
## 대기열에 넣기(저장하지 않음). 지도 탁본처럼 한꺼번에 여러 곳이 열리는 경우는 부르지 않는다
static func queue_discovery(nid: String) -> void:
	GameState.reveal_queue.append({"kind": "place", "node": nid, "next": _next_clue(nid)})


## 다음 숨은 곳의 실마리 하나: 같은 권역에서 아직 아무 말도 듣지 못한 가장 가까운 곳. 없으면 ""
static func _next_clue(nid: String) -> String:
	var best := ""
	var bd := INF
	for n in DataDB.nodes_in(DataDB.region_of_node(nid)):
		var id := String(n["id"])
		if id == nid or not HiddenSystem.is_off_map(id) or HiddenSystem.clue_level(id) > 0:
			continue
		var d := DataDB.node_pos(id).distance_to(DataDB.node_pos(nid))
		if d < bd:
			bd = d
			best = id
	if best == "":
		return ""
	HiddenSystem.lead(best)
	var clue := HiddenSystem.clue_text(best)
	GameState.add_hint("발견", "%s에서 얻은 실마리: %s" % [DataDB.display_name(nid), clue])
	return clue


## 발견 창에 적을 줄들
static func discovery_lines(entry: Dictionary) -> Array:
	var gs := GameState
	var nid := String(entry["node"])
	var n := DataDB.get_row(nid)
	var out := []
	var text := String(doc().get("reveals", {}).get(nid, ""))
	if text == "":
		text = String(doc().get("reveal_default", {}).get("historic" if is_historic(nid) else String(n.get("type", "")), ""))
	if text != "":
		out.append(text)
	if not gs.party.is_empty():
		var pool: Array = doc().get("companion_looks", [])
		if not pool.is_empty():
			out.append(String(pool[absi(hash(nid)) % pool.size()]) % DataDB.display_name(String(gs.party[0])))
	if String(entry.get("next", "")) != "":
		out.append("다음 실마리: %s" % String(entry["next"]))
	return out


## 처음 와 본 공개 장소: 알림 한 줄(창을 띄우지 않는다)
static func first_visit_note(nid: String) -> void:
	var n := DataDB.get_row(nid)
	var desc := String(n.get("official", {}).get("desc", ""))
	if bool(n.get("hidden", false)) or desc == "" or not page_at(nid).is_empty():
		return
	GameState.note("처음 와 본 곳 — %s: %s" % [String(n.get("name", nid)), desc])


# ------------------------------------------------------------ 유람록
static func pages() -> Array:
	return doc().get("pages", [])


static func page(pid: String) -> Dictionary:
	for p in pages():
		if String(p["id"]) == pid:
			return p
	return {}


static func page_at(nid: String) -> Dictionary:
	for p in pages():
		if String(p["node"]) == nid and not p.get("climb", false):  # climb = 산 정상 길을 올라야 쓰는 쪽(MountainSystem)
			return p
	return {}


static func written() -> Dictionary:
	return GameState.flags.get("travelogue", {})


## 지금 있는 곳에서 써야 할 쪽(없으면 {})
static func pending() -> Dictionary:
	var gs := GameState
	if not gs.inside_node:
		return {}
	var p := page_at(gs.current_node)
	return {} if p.is_empty() or written().has(String(p["id"])) else p


## 알맞은 때인가(일출봉의 새벽, 단풍철 구룡폭 …): best = {hours:[시작,끝], seasons:[0~3], text}
static func is_best_time(p: Dictionary) -> bool:
	var b: Dictionary = p.get("best", {})
	if b.is_empty():
		return false
	var hrs: Array = b.get("hours", [])
	if hrs.size() == 2 and (GameState.hour() < int(hrs[0]) or GameState.hour() >= int(hrs[1])):
		return false
	var ss: Array = b.get("seasons", [])
	return ss.is_empty() or ss.any(func(s): return int(s) == GameState.season())


## 풍경 장면을 대화 대기열에 올린다
static func play(p: Dictionary) -> void:
	var pid := String(p["id"])
	var best := is_best_time(p)
	var lines: Array = Array(p.get("lines", [])).duplicate(true)
	if best:
		lines.append(Dictionary(p["best"]["line"]).duplicate(true))
	var choices := []
	for i in Array(p.get("records", [])).size():
		choices.append({"id": str(i), "text": String(p["records"][i])})
	GameState.request_dialogue({"bg": String(p.get("bg", p["node"])), "cast": p.get("cast", ["hero"]), "title": String(p["title"]), "key": "travelogue:" + pid,
		"lines": lines, "choices": choices}, func(choice: String): write(pid, int(choice) if choice != "" else 0, best))


## 한 쪽을 남긴다
static func write(pid: String, line_i: int, best: bool) -> void:
	var gs := GameState
	var p := page(pid)
	var book := written()
	if p.is_empty() or book.has(pid):
		return
	book[pid] = {"day": gs.day(), "term": gs.solar_term(), "party": Array(gs.party).duplicate(), "line": line_i, "best": best}
	gs.flags["travelogue"] = book
	var got := PackedStringArray()
	for k in p.get("knowledge_xp", {}).keys():
		var xp := int(p["knowledge_xp"][k]) + (int(doc().get("best_bonus_xp", 0)) if best else 0)
		gs.add_knowledge_xp(String(k), xp)
		got.append("%s 지식 +%d" % [String(DataDB.classes_doc.get("knowledge", {}).get("names", {}).get(k, k)), xp])
	for cid in gs.party:
		CompanionSystem.add_bond(String(cid), int(doc().get("bond", 2)), "유람")
	if not gs.party.is_empty():
		got.append("일행 친밀도 +%d" % int(doc().get("bond", 2)))
	var hp := _record_scenic(String(p["node"]))
	if hp > 0:
		got.append("최대 체력 +%d" % hp)
	var title := ""
	for need in doc().get("titles", {}).keys():
		if int(need) == book.size():
			title = String(doc()["titles"][need])
			gs.flags["travelogue_title"] = title
	gs.reveal_queue.append({"kind": "page", "id": pid, "got": " · ".join(got), "title": title})
	gs.stats_changed.emit()


## 화첩 「팔도 절경 진경」도 함께 채운다(같은 풍경을 두 번 그리게 하지 않는다). 새로 채웠으면 오른 체력
static func _record_scenic(nid: String) -> int:
	var gs := GameState
	var key := "hc_scenic@" + nid
	if gs.hwacheop.has(key):
		return 0
	gs.hwacheop[key] = gs.day()
	gs.fatigue = 0.0
	if gs.hp_max() >= float(DataDB.classes_doc.get("hp_cap", 250)):
		return 0
	var up := int(DataDB.classes_doc.get("permanent_hp_per_scenic", 1))
	gs.permanent_hp += up
	return up


static func recorded_line(pid: String) -> String:
	var r: Array = page(pid).get("records", [])
	var i := int(written().get(pid, {}).get("line", 0))
	return String(r[i]) if i >= 0 and i < r.size() else ""


## "입춘 무렵, 3일째 날. 함께 간 이: …"
static func memo(pid: String) -> String:
	var w: Dictionary = written().get(pid, {})
	if w.is_empty():
		return ""
	var who := PackedStringArray(Array(w.get("party", [])).map(func(c): return DataDB.display_name(String(c))))
	return "%s 무렵, 길 떠난 지 %d일째. %s" % [String(w.get("term", "")), int(w.get("day", 0)), "함께 간 이: " + ", ".join(who) if not who.is_empty() else "혼자 간 길."]
