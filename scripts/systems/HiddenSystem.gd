class_name HiddenSystem
extends RefCounted
## 은닉지 3단계: 모름 → '?' (위치만 앎, sighted) → 발견(discovered, 진입 가능)
##  · '?' 가 되는 길: 걸어서 가까이 감 · 행군 중 소문 · [탐색] · 주막 [소문 듣기]
##  · 발견 조건(모두 충족해야 함, 노드 unlock{} 로 덮어쓰기 가능):
##      사(士) 지식 ≥ sa · 모은 소문 ≥ rumors · 선행 퀘스트/이벤트 완료(quest) · 조사 방법(skill: 탐색=걸어가기 / 채집·야영·사냥)
##  · 조건이 맞은 상태로 '?' 에 다가가거나(1.5리) 그 방법을 쓰면 발견
## 무작정 걸어다니며 숨은 곳을 다 찾는 것을 막고, 소문·지식·이야기로 찾아가게 한다.

const SKILL_KO := {"search": "걸어가 살피기", "gather": "[채집]", "camp": "[야영]", "hunt": "[사냥]"}


static func reqs(nid: String) -> Dictionary:
	var n := DataDB.get_row(nid)
	var dc: Dictionary = n.get("discover", {})
	var un: Dictionary = n.get("unlock", {})
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("hidden_unlock", {})
	var rumors := int(cfg.get("rumors_default", 1)) + (1 if int(dc.get("grade", 0)) >= int(cfg.get("grade_extra_rumor", 7)) else 0)
	return {
		"sa": int(un.get("sa", dc.get("sa", 0))),
		"rumors": int(un.get("rumors", rumors)),
		"quest": String(un.get("quest", "")),
		"skill": String(un.get("skill", dc.get("skill", "search"))),
	}


static func is_sighted(nid: String) -> bool:
	return GameState.sighted.has(nid) and not GameState.discovered.has(nid)


static func rumor_count(nid: String) -> int:
	return int(GameState.rumors.get(nid, 0))


## 조건 중 모자란 것 목록(스킬 방법 제외). 빈 배열이면 발견 가능
static func missing(nid: String) -> Array:
	var r := reqs(nid)
	var out := []
	var sa := int(GameState.party_knowledge().get("sa", 0))
	if sa < int(r["sa"]):
		out.append("사(士) 지식 %d/%d" % [sa, int(r["sa"])])
	if rumor_count(nid) < int(r["rumors"]):
		out.append("소문 %d/%d (주막 [소문 듣기]·행군·[탐색])" % [rumor_count(nid), int(r["rumors"])])
	var q := String(r["quest"])
	if q != "" and not (GameState.completed_quests.has(q) or String(GameState.events_state.get(q, {}).get("status", "")) == "done"):
		out.append("선행 이야기: %s" % DataDB.display_name(q))
	return out


static func status_text(nid: String) -> String:
	var r := reqs(nid)
	var m := missing(nid)
	var how := String(SKILL_KO.get(String(r["skill"]), "[탐색]"))
	if m.is_empty():
		return "조건 충족 — 가서 %s" % how
	return "아직 모름 — " + " · ".join(PackedStringArray(m)) + " · 조사: " + how


## 위치를 알게 됨('?' 표시). 이미 알거나 발견했으면 무시
static func sight(nid: String, why: String = "") -> void:
	var gs := GameState
	if gs.discovered.has(nid) or gs.sighted.has(nid):
		return
	gs.sighted[nid] = true
	gs.note("지도에 '?' 표시 — %s%s" % [why, String(DataDB.get_row(nid).get("discover", {}).get("clue", "무언가 숨은 곳이 있는 듯하다."))])
	gs.stats_changed.emit()


static func add_rumor(nid: String, why: String) -> void:
	var gs := GameState
	if gs.discovered.has(nid):
		return
	gs.rumors[nid] = rumor_count(nid) + 1
	sight(nid, why + " ")
	gs.note("소문 +1 — 「?」 %d/%d" % [rumor_count(nid), int(reqs(nid)["rumors"])])
	gs.add_hint("소문", "%s 어딘가에 사람들이 모르는 곳이 있다는 이야기를 들었다 (%s)" % [DataDB.display_name(gs.current_region), why.trim_suffix(":")])


## 발견 시도. skill = 지금 쓴 방법(search = 걸어가기). 성공하면 true
static func try_discover(nid: String, skill: String, quiet := false) -> bool:
	var gs := GameState
	if gs.discovered.has(nid):
		return true
	var r := reqs(nid)
	var m := missing(nid)
	if m.is_empty() and String(r["skill"]) == skill:
		gs.sighted.erase(nid)
		gs.discover(nid)
		return true
	sight(nid)
	if not quiet:
		if not m.is_empty():
			gs.note("「?」 여기는 아직 들어갈 수 없다 — " + " · ".join(PackedStringArray(m)))
		else:
			gs.note("「?」 조건은 갖췄다. %s(으)로 조사해 보자." % String(SKILL_KO.get(String(r["skill"]), "[탐색]")))
	return false


## 주막 [소문 듣기]: 도시 내 숨은 명소(rumor) 우선 해금 → 없으면 권역 내 가까운 은닉지 소문 1개
static func hear_rumor() -> String:
	var gs := GameState
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("hidden_unlock", {})
	var lm := LandmarkSystem.unlock_rumor_here()
	if not lm.is_empty():
		gs.advance_minutes(int(float(cfg.get("rumor_hours", 1)) * 60))
		EventSystem.check_triggers()
		return ""
	var qr := RouteQueue.try_rumor_quest("inn")
	var here := gs.here_pos()
	var best := ""
	var bd := INF
	for n in DataDB.nodes_in(gs.current_region):
		var id := String(n["id"])
		if not n.get("hidden", false) or gs.discovered.has(id):
			continue
		if rumor_count(id) >= int(reqs(id)["rumors"]) + 1:
			continue  # 이미 충분히 들음
		var d := here.distance_to(DataDB.node_pos(id)) + rumor_count(id) * 2000.0  # 아직 못 들은 곳 우선
		if d < bd:
			bd = d
			best = id
	gs.advance_minutes(int(float(cfg.get("rumor_hours", 1)) * 60))
	if best != "":
		add_rumor(best, "주막 손님의 이야기:")
		return ""
	if qr != "":
		return ""
	var hr := HeritageSystem.reveal_by_rumor()  # 숨은 장소 소문이 바닥나면, 주막 손님이 이 고을의 유적을 귀띔한다
	if not hr.is_empty():
		var place := String(hr.get("name", ""))
		var about := String(hr.get("desc", ""))
		gs.add_hint("소문", "%s에 「%s」이(가) 있다는 소문을 들었다. %s" % [DataDB.display_name(gs.current_node), place, about], gs.current_node)
		gs.request_dialogue({"bg": gs.current_node, "cast": ["hero", "npc:traveler:주막 손님"], "lines": [
			{"who": "npc:traveler:주막 손님", "text": "손님, 이 고을 사람이면 다 아는 이야기인데… 「%s」 말이오. %s" % [place, about]},
			{"who": "hero@think", "text": "「%s」… 그런 곳이 있었군요. 한번 찾아가 봐야겠어요." % place},
			{"who": "narration", "text": "【소문】 이 고을에서 「%s」을(를) 알게 되었습니다. 거점의 [유산 · 화첩]에서 답사할 수 있습니다." % place},
		], "title": "주막 소문", "key": "rumor:" + String(hr["id"])})
		return ""
	return "이 고을에서 더 들을 만한 소문은 없다."


## 서점 강독서/고문서 → 현재 권역(없으면 인접 권역) 미발견 은닉지 소문 +1
static func rumor_from_book(_knowledge_key: String = "") -> String:
	var gs := GameState
	var here := gs.here_pos()
	var best := ""
	var bd := INF
	for n in DataDB.nodes_in(gs.current_region):
		var id := String(n["id"])
		if not n.get("hidden", false) or gs.discovered.has(id):
			continue
		if rumor_count(id) >= int(reqs(id)["rumors"]) + 1:
			continue
		var d := here.distance_to(DataDB.node_pos(id)) + rumor_count(id) * 2000.0
		if d < bd:
			bd = d
			best = id
	if best == "":
		for adj_reg in DataDB.adjacent(gs.current_region):
			for n in DataDB.nodes_in(String(adj_reg)):
				var id2 := String(n["id"])
				if not n.get("hidden", false) or gs.discovered.has(id2):
					continue
				if rumor_count(id2) >= int(reqs(id2)["rumors"]) + 1:
					continue
				best = id2
				break
			if best != "":
				break
	if best == "":
		return ""
	add_rumor(best, "서책에서 읽은 기록:")
	return best


## 탐험 의뢰 완료/단서 → 지정 노드(은닉일 때) 또는 해당 권역(없으면 인접 권역) 미발견 은닉지 '?'·소문 +1
static func reveal_region_hidden(region: String, target_node: String = "", why: String = "탐험 단서:") -> String:
	var gs := GameState
	if target_node != "" and DataDB.has(target_node):
		var tr := DataDB.get_row(target_node)
		if tr.get("hidden", false) and not gs.discovered.has(target_node):
			add_rumor(target_node, why)
			return target_node
	var here := gs.here_pos()
	var best := ""
	var bd := INF
	for n in DataDB.nodes_in(region):
		var id := String(n["id"])
		if not n.get("hidden", false) or gs.discovered.has(id):
			continue
		if rumor_count(id) >= int(reqs(id)["rumors"]) + 1:
			continue
		var d := here.distance_to(DataDB.node_pos(id)) + rumor_count(id) * 2000.0
		if d < bd:
			bd = d
			best = id
	if best == "":
		for adj_reg in DataDB.adjacent(region):
			for n in DataDB.nodes_in(String(adj_reg)):
				var id2 := String(n["id"])
				if not n.get("hidden", false) or gs.discovered.has(id2):
					continue
				if rumor_count(id2) >= int(reqs(id2)["rumors"]) + 1:
					continue
				best = id2
				break
			if best != "":
				break
	if best == "":
		return ""
	add_rumor(best, why)
	return best
