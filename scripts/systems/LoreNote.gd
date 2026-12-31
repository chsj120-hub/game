class_name LoreNote
extends RefCounted
## 어디까지가 사실인지 알려 주는 글 끝 안내: 〔각색〕 또는 〔창작〕 한 줄.
## 글은 24_story `lore_notes`: by_id(그 이야기만의 안내) → quest(의뢰 종류별) → event·companion·enemy·heritage(역사/설화/창작별).
## 쓰는 곳: 도감(CodexEntries) · 퀘스트 장부(QuestJournalModal) · 새 게임 첫 안내(OpeningSequence)


static func _cfg() -> Dictionary:
	return DialogueSystem.doc().get("lore_notes", {})


## 이야기가 어느 무리인가: quest | event | companion | enemy | heritage | ""
static func _group(id: String, q: Dictionary) -> String:
	if id.begins_with("ev_"):
		return "event"
	if id.begins_with("cp_"):
		return "companion"
	if id.begins_with("en_"):
		return "enemy"
	if id.begins_with("her_"):
		return "heritage"
	return "quest" if id.begins_with("q_") or id.begins_with("promo_") or not q.is_empty() else ""


## 역사 | 설화 | 창작. 적의 꼬리표에는 "[설화] 밀양 아랑 전설" 처럼 설명이 붙은 것도 있다
static func lore_of(id: String) -> String:
	var r := DataDB.get_row(id)
	var raw := String(r.get("lore", r.get("lore_tag", "")))
	for k in ["창작", "설화", "역사"]:
		if raw.contains(k):
			return k
	return "창작" if raw != "" else ""


## 동료의 영입·인연·승급 의뢰면 그 동료 id
static func _companion_of(id: String, q: Dictionary) -> String:
	for k in ["bond_companion", "companion"]:
		if String(q.get(k, "")).begins_with("cp_"):
			return String(q[k])
	for prefix in ["q_bond_", "q_recruit_", "q_"]:  # 영입 의뢰는 "q_cp_…"
		if id.begins_with(prefix) and id.substr(prefix.length()).begins_with("cp_"):
			return id.substr(prefix.length())
	return id.substr(6).rsplit("_", true, 1)[0] if id.begins_with("promo_cp_") else ""


## [표시(각색|창작), 설명]. 붙일 안내가 없으면 []
static func note(id: String, q: Dictionary = {}) -> Array:
	var c := _cfg()
	if c.get("by_id", {}).has(id):
		return c["by_id"][id]
	if id.begins_with("sk_jt_"):  # 협동 기술
		return c.get("joint", [])
	var g := _group(id, q)
	if g == "quest":
		var cp := _companion_of(id, q)
		if cp != "":
			return c.get("bond", {}).get(lore_of(cp), c.get("bond", {}).get("창작", []))
		var t := String(q.get("type", DataDB.get_row(id).get("type", "")))
		return c.get("quest", {}).get(t, c.get("quest", {}).get("*", []))
	return c.get(g, {}).get(lore_of(id), [])


## 글 끝에 붙이는 한 줄. 없으면 ""
static func text(id: String, q: Dictionary = {}) -> String:
	var n := note(id, q)
	return "〔%s〕 %s" % [n[0], n[1]] if n.size() == 2 else ""


## 유산 도감 끝: 그 유산에서 겪은 이야기마다 붙는 안내(마친 이야기만)
static func heritage_stories(hid: String) -> String:
	var gs := GameState
	var reward := String(DataDB.get_row(hid).get("reward", ""))
	var out := PackedStringArray()
	for q in DataDB.story_quests():
		if String(q["id"]) in gs.completed_quests and (String(q.get("reward", {}).get("heritage_unlock", "")) == hid or hid in q.get("route", [])):
			out.append("· %s\n  %s" % [q["name"], text(String(q["id"]), q)])
	for eid in gs.events_state.keys():
		if String(gs.events_state[eid].get("status", "")) != "done":
			continue
		var rw = DataDB.get_row(String(eid)).get("reward", {})
		var item := String(rw.get("item", "")) if typeof(rw) == TYPE_DICTIONARY else ""
		if String(eid) == "ev_" + hid or (reward != "" and item == reward):
			out.append("· %s\n  %s" % [DataDB.display_name(String(eid)), text(String(eid))])
	return "" if out.is_empty() else "\n\n【이곳에서 겪은 이야기】\n" + "\n".join(out)


## 마친 의뢰 가운데 이 갈래(역사|설화|창작)에 드는 것: 각색은 설화 칸, 창작은 창작 칸
static func finished_quests(tab: String) -> Array:
	var want := {"설화": "각색", "창작": "창작"}
	if not want.has(tab):
		return []
	var out := []
	for q in DataDB.story_quests():
		if String(q["id"]) in GameState.completed_quests:
			var n := note(String(q["id"]), q)
			if n.size() == 2 and String(n[0]) == want[tab]:
				out.append(q)
	return out
