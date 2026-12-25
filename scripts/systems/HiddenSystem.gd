class_name HiddenSystem
extends RefCounted
## 은닉지: 모름 → 들어서 앎(sighted, 글로만) → 눈에 띔(spotted, 지도 '?') → 발견(discovered, 진입 가능)
##  · 소문·이야기·의뢰·책은 지도에 아무것도 찍지 않는다. "○○ 부근 동쪽 어딘가" 같은 글 단서만 준다(clue_text)
##      소문 하나 = 방향만, 소문 둘이나 이야기·의뢰의 안내 = 방향과 거리
##  · 지도의 '?' 는 단서를 따라 실제로 가까이 걸어갔을 때만 나타난다
##  · 발견 조건(모두 충족해야 함, 노드 unlock{} 로 덮어쓰기 가능):
##      사(士) 지식 ≥ sa · 모은 소문 ≥ rumors · 선행 퀘스트/이벤트 완료(quest) · 조사 방법(skill: 탐색=걸어가기 / 채집·야영·사냥)
##  · 조건이 맞은 상태로 다가가거나(1.5리) 그 방법을 쓰면 발견
##  · 제안받았거나 진행 중인 이야기·의뢰가 가리키는 곳은 조건 없이 걸어가면 찾는다(이야기가 막히지 않게)
## 무작정 걸어다니며 숨은 곳을 다 찾는 것을 막고, 소문·지식·이야기로 찾아가게 한다.

const SKILL_KO := {"search": "걸어가 살피기", "gather": "[채집]", "camp": "[야영]", "hunt": "[사냥]"}
## 소문에 섞이는 귀띔(장소 유형)
const PLACE_TALK := {"scenic": "숨은 절경이라는", "stupa": "오래된 탑이나 불상이라는", "shrine": "제 올리던 터라는", "tomb": "옛 무덤이라는", "ruin": "옛터라는",
	"wreck": "가라앉은 배라는", "fort": "옛 성이라는", "seowon": "옛 서원이라는", "temple": "작은 절이라는"}
const SETTLED := ["city", "town", "station"]  ## 길을 물을 때 먼저 기준 삼는 곳


## 진행 중인 이야기·의뢰의 다음 장소이거나, 제안받은 이야기를 들으러 갈 곳인가(그곳에 못 들어가면 이야기를 맡을 수가 없다)
static func is_lead(nid: String) -> bool:
	for k in GameState.events_state.keys():
		var eid := String(k)
		if EventSystem.is_active(eid):
			if String(EventSystem.current_stage(eid).get("node", "")) == nid:
				return true
		elif EventSystem.is_offered(eid) and EventSystem.offer_node(eid) == nid:
			return true
	for qid in GameState.active_quests.keys():
		if DataDB.node_of(RouteQueue.current_target(String(qid))) == nid:
			return true
	return false


static func reqs(nid: String) -> Dictionary:
	var n := DataDB.get_row(nid)
	var dc: Dictionary = n.get("discover", {})
	var un: Dictionary = n.get("unlock", {})
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("hidden_unlock", {})
	var rumors := int(cfg.get("rumors_default", 1)) + (1 if int(dc.get("grade", 0)) >= int(cfg.get("grade_extra_rumor", 7)) else 0)
	if is_lead(nid):
		return {"sa": 0, "rumors": 0, "quest": "", "skill": "search"}
	return {
		"sa": int(un.get("sa", dc.get("sa", 0))),
		"rumors": int(un.get("rumors", rumors)),
		"quest": String(un.get("quest", "")),
		"skill": String(un.get("skill", dc.get("skill", "search"))),
	}


## 가까이 가서 눈으로 본 곳(지도에 '?' 를 그리는 유일한 조건)
static func is_spotted(nid: String) -> bool:
	return GameState.spotted.has(nid) and not GameState.discovered.has(nid)


## 숨은 곳인데 아직 지도에 없음 → 자리를 그대로 보여 주지 말고 clue_text 로 알려야 한다
static func is_off_map(nid: String) -> bool:
	return bool(DataDB.get_row(nid).get("hidden", false)) and not GameState.discovered.has(nid) and not GameState.spotted.has(nid)


static func rumor_count(nid: String) -> int:
	return int(GameState.rumors.get(nid, 0))


# ------------------------------------------------------------ 방향 단서
## 0 들은 것 없음 · 1 방향만 · 2 방향과 거리
static func clue_level(nid: String) -> int:
	if rumor_count(nid) >= 2 or is_lead(nid):
		return 2
	return 1 if rumor_count(nid) >= 1 or GameState.sighted.has(nid) else 0


static func _li(a: String, b: String) -> float:
	return DataDB.node_pos(a).distance_to(DataDB.node_pos(b)) / float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0))


## 기준 삼을 곳: 같은 권역의 공개 거점 가운데 가까운 순. 고을·역참을 먼저 친다(다른 곳은 1.5배 멀게 셈)
static func _anchors(nid: String) -> Array:
	var out := []
	for n in DataDB.nodes_in(DataDB.region_of_node(nid)):
		if bool(n.get("hidden", false)):
			continue
		var id := String(n["id"])
		out.append([_li(id, nid) * (1.0 if String(n.get("type", "")) in SETTLED else 1.5), id])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return out.map(func(x: Array) -> String: return String(x[1]))


static func clue_anchor(nid: String) -> String:
	var a := _anchors(nid)
	return String(a[0]) if not a.is_empty() else ""


## "안동대도호부 부근 북동쪽 어딘가" / "안동대도호부에서 북동쪽으로 15리쯤". 한 곳 기준으로 어긋남이 크면 둘째 기준을 붙인다
static func clue_text(nid: String) -> String:
	if bool(DataDB.get_row(nid).get("by_sea", false)):  # 섬: 걸어서는 못 가니 배가 뜨는 나루를 알려 준다
		var docks := PackedStringArray(DataDB.neighbors(nid).filter(func(l): return String(l["kind"]) == "ferry").map(func(l): return DataDB.display_name(String(l["to"]))))
		return "%s 나루에서 배로 가는 섬" % "·".join(docks)
	var near := _anchors(nid)
	if clue_level(nid) <= 0 or near.is_empty():
		return "%s 어딘가" % DataDB.display_name(DataDB.region_of_node(nid))
	var a := String(near[0])
	if clue_level(nid) == 1:
		return "%s 부근 %s쪽 어딘가" % [DataDB.display_name(a), TownsfolkSystem.dir_of(a, nid)]
	var out := "%s에서 %s" % [DataDB.display_name(a), TownsfolkSystem.dir_li(a, nid)]
	if _clue_gap(a, nid) > 2.5 and near.size() > 1:
		var line := (DataDB.node_pos(nid) - DataDB.node_pos(a)).angle()
		var best := String(near[1])
		var bs := -1.0
		for i in range(1, mini(5, near.size())):  # 첫 기준과 옆으로 엇갈리는 곳일수록 자리가 잘 좁혀진다
			var cross := absf(sin((DataDB.node_pos(nid) - DataDB.node_pos(String(near[i]))).angle() - line))
			if cross > bs:
				bs = cross
				best = String(near[i])
		out += ", %s에서는 %s" % [DataDB.display_name(best), TownsfolkSystem.dir_li(best, nid)]
	return out


## 글대로 갔을 때 실제 자리와 어긋나는 거리(리)
static func _clue_gap(a: String, nid: String) -> float:
	var v := DataDB.node_pos(nid) - DataDB.node_pos(a)
	var said := Vector2.from_angle(round(v.angle() / (TAU / 8.0)) * (TAU / 8.0)) * float(TownsfolkSystem.round_li(_li(a, nid)))
	return said.distance_to(v / float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0)))


## 장소 이름 뒤에 붙일 길 안내. 지도에 보이는 곳이면 ""
static func way_text(nid: String) -> String:
	return clue_text(nid) if is_off_map(nid) else ""


## 이름 + 길 안내: "안동 도산서원 (안동대도호부에서 북동쪽으로 15리쯤)"
static func place_text(nid: String) -> String:
	var w := way_text(nid)
	return DataDB.display_name(nid) if w == "" else "%s (%s)" % [DataDB.display_name(nid), w]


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


## 가까이 걸어가 눈에 띔 → 이때 처음 지도에 '?' 가 찍힌다. 이미 봤거나 발견했으면 무시
static func sight(nid: String, why: String = "") -> void:
	var gs := GameState
	if gs.discovered.has(nid) or gs.spotted.has(nid):
		return
	gs.sighted[nid] = true
	gs.spotted[nid] = true
	gs.note("지도에 '?' 표시 — %s근처에 무언가 숨은 곳이 있다. 지도를 펴서 '?' 로 가 보자." % why)
	gs.stats_changed.emit()


## 이야기·의뢰·감식안으로 어디쯤인지 알게 됨(지도에는 찍지 않음)
static func lead(nid: String, rumors_min: int = 1) -> void:
	var gs := GameState
	if nid == "" or not is_off_map(nid):
		return
	gs.sighted[nid] = true
	gs.rumors[nid] = maxi(rumors_min, rumor_count(nid))


## 소문 하나. here 를 주면(탐색) 지금 선 자리에서 본 방향도 알려 준다
static func add_rumor(nid: String, why: String, here: Vector2 = Vector2.INF) -> void:
	var gs := GameState
	if gs.discovered.has(nid):
		return
	gs.rumors[nid] = rumor_count(nid) + 1
	gs.sighted[nid] = true
	var talk := "옛 자취가 남았다는" if TravelogueSystem.is_historic(nid) else String(PLACE_TALK.get(String(DataDB.get_row(nid).get("type", "")), ""))
	var line := "%s에 사람들이 잘 모르는 곳이 있다%s." % [clue_text(nid), " — %s 말이 있다" % talk if talk != "" else ""]
	var need := int(reqs(nid)["rumors"])
	gs.note("【소문】 %s %s (소문 %d/%d)" % [why, line, mini(rumor_count(nid), maxi(1, need)), maxi(1, need)])
	if here != Vector2.INF:
		gs.note("지금 선 자리에서 보면 %s이다." % TownsfolkSystem.dir_li_from(here, DataDB.node_pos(nid)))
	gs.add_hint("소문", line)
	gs.stats_changed.emit()


## 발견 시도. skill = 지금 쓴 방법(search = 걸어가기). 성공하면 true
static func try_discover(nid: String, skill: String, quiet := false) -> bool:
	var gs := GameState
	if gs.discovered.has(nid):
		return true
	var r := reqs(nid)
	var m := missing(nid)
	if m.is_empty() and String(r["skill"]) == skill:
		gs.sighted.erase(nid)
		gs.spotted.erase(nid)
		gs.discover(nid)
		return true
	if not quiet:  # quiet = 멀리서 살핀 것([탐색] 등): 눈앞까지 간 것이 아니므로 지도에 찍지 않는다
		sight(nid)
		if not m.is_empty():
			gs.note("「?」 여기는 아직 들어갈 수 없다 — " + " · ".join(PackedStringArray(m)))
		else:
			gs.note("「?」 조건은 갖췄다. %s(으)로 조사해 보자." % String(SKILL_KO.get(String(r["skill"]), "[탐색]")))
	return false


## 주막 [소문 듣기]: 도시 내 숨은 명소(rumor) 우선 해금 → 없으면 권역 내 가까운 은닉지 소문 1개
static func hear_rumor() -> String:
	var gs := GameState
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("hidden_unlock", {})
	var lore := SpecialSystem.hear_daily()  # 하루 한 번, 이 고장 적의 약점 하나를 곁들여 듣는다
	if not lore.is_empty():
		var guest := "npc:traveler:주막 손님"
		gs.request_dialogue({"bg": gs.current_node, "cast": ["hero", guest], "lines": SpecialSystem.hear_lines(lore, guest), "title": "주막 소문"})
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
	return "이 고을에서 더 들을 만한 소문은 없다." if lore.is_empty() else ""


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


## 탐험 의뢰 완료/단서 → 지정 노드(은닉일 때) 또는 해당 권역(없으면 인접 권역) 미발견 은닉지 소문 +1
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
