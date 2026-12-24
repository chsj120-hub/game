class_name ConditionEval
extends RefCounted
## 공용 조건/트리거 평가기 — RouteQueue · EventSystem · LandmarkSystem · SideSystems 가 공유.
## 반환값: "" = 충족, 비어 있지 않은 문자열 = 미충족 사유.


static func _as_list(v) -> Array:
	if typeof(v) == TYPE_ARRAY:
		return v
	if typeof(v) == TYPE_STRING and String(v) != "":
		return [v]
	return []


## 앞 의뢰를 마쳤는지. 그 의뢰가 열어 줄 유산을 다른 길로 이미 답사했으면 의뢰는 사라지므로 마친 것으로 친다(뒤 의뢰가 영영 막히지 않게)
static func prereq_met(qid: String) -> bool:
	if qid == "" or qid in GameState.completed_quests:
		return true
	var opened := String(DataDB.get_row(qid).get("avail", {}).get("heritage_unvisited", ""))
	return opened != "" and GameState.heritage_state.has(opened)


static func check_landmarks(req: Dictionary) -> String:
	var gs := GameState
	for lid in _as_list(req.get("landmark_unlocked", [])):
		var s := String(lid)
		var lm := DataDB.landmark(s)
		if not (gs.is_landmark_unlocked(s) or (not lm.is_empty() and LandmarkSystem.is_unlocked(lm))):
			return "%s 해금 필요" % String(lm.get("name", s))
	for lid2 in _as_list(req.get("landmark_visited", [])):
		var s2 := String(lid2)
		if not gs.is_landmark_visited(s2):
			return "%s 방문 필요" % String(DataDB.landmark(s2).get("name", s2))
	for lid3 in _as_list(req.get("not_landmark_visited", [])):
		var s3 := String(lid3)
		if gs.is_landmark_visited(s3):
			return "이미 방문한 명소입니다"
	var here_arch := String(req.get("archetype_here", req.get("has_archetype", "")))
	if here_arch != "" and not DataDB.node_has_archetype(gs.current_node, here_arch):
		return "%s 필요" % String(LandmarkSystem.ARCHETYPE_LABELS.get(here_arch, here_arch))
	return ""


static func check(req: Dictionary, opts: Dictionary = {}) -> String:
	if req.is_empty():
		return ""
	var gs := GameState
	if req.has("region") and not bool(opts.get("skip_location", false)) and gs.current_region != String(req["region"]):
		return "%s 권역 진입 필요" % DataDB.display_name(String(req["region"]))
	if req.has("node") and not bool(opts.get("skip_location", false)) and gs.current_node != String(req["node"]):
		return "%s 도착 필요" % DataDB.display_name(String(req["node"]))
	if req.has("scenario") and gs.scenario_id != String(req["scenario"]):
		return "전용 시나리오 필요"
	if req.has("class") and gs.class_id != String(req["class"]):
		return "전용 직업 필요"
	var min_r := int(req.get("rank", req.get("rank_min", 0)))
	if min_r > 0 and gs.rank < min_r:
		return "신분 Rank %d 필요" % min_r
	if req.has("req_flag") and not bool(gs.flags.get(String(req["req_flag"]), false)):
		return "선행 이야기 진행 필요"
	if req.has("req_flags"):
		for rf in req["req_flags"]:
			if not bool(gs.flags.get(String(rf), false)):
				return "선행 조건 미충족"
	if req.has("prereq_quest"):
		var pq := String(req["prereq_quest"])
		if not prereq_met(pq):
			return "선행 의뢰 완료 필요: %s" % DataDB.display_name(pq)
	if req.has("heritage_resolved"):
		var hid := String(req["heritage_resolved"])
		if not (String(gs.heritage_state.get(hid, "")) in ["donate", "sell", "sell_black"]):
			return "%s 답사 후 비전서를 기증·매각했을 때만" % DataDB.display_name(hid)
	if req.has("min_knowledge") and typeof(req["min_knowledge"]) == TYPE_DICTIONARY:
		var pk := gs.party_knowledge()
		var knames: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("names", {})
		for k in req["min_knowledge"].keys():
			var need := int(req["min_knowledge"][k])
			if int(pk.get(k, 0)) < need:
				return "%s %d랭크 필요" % [String(knames.get(k, k)), need]
	var lm_err := check_landmarks(req)
	if lm_err != "":
		return lm_err
	if (bool(req.get("main_ending_completed", false)) or bool(req.get("ending_done", false))) and not gs.ending_seen:
		return "메인 시나리오 엔딩 완료 필요"
	if req.has("solar_terms") and not (gs.solar_term() in req["solar_terms"]):
		return "특정 절기(%s) 필요" % "/".join(PackedStringArray(req["solar_terms"]))
	var tmode := String(req.get("time", ""))
	if (tmode == "NIGHT" or tmode == "NIGHT_ONLY") and not gs.is_night():
		return "밤 시간대 필요"
	if tmode == "DAY" and gs.is_night():
		return "낮 시간대 필요"
	return ""
