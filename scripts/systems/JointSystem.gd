class_name JointSystem
extends RefCounted
## 협동 기술: 일행의 꼬리표(직업·이야기·계열)가 맞으면 쓸 수 있는 기술. 전투마다 한 번, 두 사람의 그 턴 행동을 함께 쓴다.
## 자료 = 14_skills 의 owner "joint" 줄. joint.need = 자리마다 꼬리표 하나("job:medic" · "story:imjin" · "family:yu").
## 셋이 모두 맞으면 trio 값으로 강해진다(없으면 강화 없음). 찾은 기술은 flags "joint_<id>" 에 남는다.

const FLAG := "joint_"


static func rows() -> Array:
	return DataDB.table("14_skills.json", "skills").filter(func(s): return String(s.get("owner", "")) == "joint")


static func tag_ok(cid: String, tag: String) -> bool:
	var r := DataDB.get_row(cid)
	var v := tag.get_slice(":", 1)
	match tag.get_slice(":", 0):
		"job": return String(r.get("job", {}).get("id", "")) == v
		"story": return v in r.get("story_tags", [])
		"family": return String(r.get("family", "")) == v
	return false


## 자리마다 다른 사람을 앉힌다. 못 채우면 []
static func _seat(need: Array, pool: Array) -> Array:
	if need.is_empty():
		return []
	for cid in pool:
		if not tag_ok(String(cid), String(need[0])):
			continue
		if need.size() == 1:
			return [String(cid)]
		var rest := _seat(need.slice(1), pool.filter(func(x): return x != cid))
		if not rest.is_empty():
			return [String(cid)] + rest
	return []


## 이 일행에서 이 기술을 함께 쓰는 사람들. 조건이 안 맞으면 []
static func members(row: Dictionary, party: Array) -> Array:
	var need: Array = row.get("joint", {}).get("need", [])
	var out := _seat(need, party)
	if not out.is_empty() and row.has("trio"):
		for cid in party:
			if not (String(cid) in out) and need.any(func(t): return tag_ok(String(cid), String(t))):
				out.append(String(cid))
				break
	return out


## 셋이 맞았을 때의 값으로 바꾼 기술 한 줄
static func resolved(row: Dictionary, trio: bool) -> Dictionary:
	if not trio or not row.has("trio"):
		return row
	var out := row.duplicate(true)
	for k in row["trio"].keys():
		if k == "effects":
			out["effects"].merge(row["trio"]["effects"], true)
		else:
			out[k] = row["trio"][k]
	return out


static func is_trio(row: Dictionary, cids: Array) -> bool:
	return row.has("trio") and cids.size() > row.get("joint", {}).get("need", []).size()


## 지금 일행이 쓸 수 있는 협동 기술: sid -> {cids, trio, row}
static func for_party(party: Array) -> Dictionary:
	var out := {}
	if party.size() < 2:
		return out
	for r in rows():
		var who := members(r, party)
		if not who.is_empty():
			var trio := is_trio(r, who)
			out[String(r["id"])] = {"cids": who, "trio": trio, "row": resolved(r, trio)}
	return out


static func names(cids: Array) -> String:
	return " · ".join(PackedStringArray(cids.map(func(c): return DataDB.display_name(String(c)))))


static func known(sid: String) -> bool:
	return bool(GameState.flags.get(FLAG + sid, false))


## 처음 조건이 맞은 기술을 도감에 적고 알린다
static func discover() -> void:
	var got := for_party(GameState.party)
	for sid in got.keys():
		if known(sid):
			continue
		GameState.flags[FLAG + sid] = true
		var r: Dictionary = got[sid]["row"]
		GameState.note("【협동 기술】 %s — 「%s」 %s" % [names(got[sid]["cids"]), r["name"], r["joint"].get("line", "")])


static func bg_path(sid: String) -> String:
	return "res://assets/battle/joint/%s.png" % sid.trim_prefix("sk_")
