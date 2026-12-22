class_name PeopleSystem
extends RefCounted
## 인물 도감 — 주인공·역사 인물·NPC(데이터 22_side_systems.json 'people')와 흔적(전설·기록의 자취).
## 동료(13_companions)는 자동 수록. 새 저장 키 없이 GameState.flags 만 쓴다(저장 버전 3 유지):
##   ppl_seen_<id> = 대화에서 만난 인물 · trace_<id> = 발견한 흔적(이야기 단계 effects.flag 로 세운다)


static func _doc() -> Dictionary:
	return DataDB.side_doc.get("people", {})


static func entries() -> Array:
	return _doc().get("entries", [])


static func traces() -> Array:
	return _doc().get("traces", [])


static func traces_of(pid: String) -> Array:
	return traces().filter(func(t): return String(t.get("person", "")) == pid)


static func trace_found(tid: String) -> bool:
	return bool(GameState.flags.get("trace_" + tid, false))


static func found_traces(pid: String) -> Array:
	return traces_of(pid).filter(func(t): return trace_found(String(t.get("id", ""))))


## 항목이 열려 있는가(본인 · 대화로 만남 · 흔적 발견)
static func known(e: Dictionary) -> bool:
	var gs := GameState
	var pid := String(e.get("id", ""))
	if String(e.get("unlock", "")) == "class" and gs.class_id == String(e.get("class", "")):
		return true
	if bool(gs.flags.get("ppl_seen_" + pid, false)):
		return true
	return not found_traces(pid).is_empty()


## 대화 화자가 도감 인물이면 등록 (DialogueSystem.speaker 가 부른다). 반복 호출해도 한 번만 기록.
static func meet_speaker(base: String, shown_name: String) -> void:
	var gs := GameState
	if base.begins_with("cp_"):
		var ck := "ppl_seen_" + base
		if not gs.flags.has(ck):
			gs.flags[ck] = true
		return
	if shown_name == "":
		return
	for e in entries():
		if String(e.get("unlock", "")) != "speaker" or String(e.get("name", "")) != shown_name:
			continue
		var k := "ppl_seen_" + String(e["id"])
		if not gs.flags.has(k):
			gs.flags[k] = true
			gs.note("인물 도감 등록: %s" % shown_name)


## 이야기 단계가 trace_<id> 플래그를 세운 직후 알림
static func on_trace(tid: String) -> void:
	for t in traces():
		if String(t.get("id", "")) == tid:
			GameState.note("흔적 발견 — %s (%s)" % [String(t.get("name", tid)), String(t.get("place", ""))])
			return


static func trace_progress() -> Vector2i:
	var have := 0
	for t in traces():
		if trace_found(String(t.get("id", ""))):
			have += 1
	return Vector2i(have, traces().size())
