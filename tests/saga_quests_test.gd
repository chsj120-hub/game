extends SceneTree
## 사극 오마주 퀘스트 12편(q_new_*): 항목·서사·동선·선택지 후속 줄(req flag)·말투 변형·화자 형식 점검

const IDS := ["q_new_hyangyak_clinic", "q_new_taste_of_relief", "q_new_water_and_scale", "q_new_royal_blueprint",
	"q_new_spring_of_loyalty", "q_new_mirror_of_justice", "q_new_ferryman_of_yeouinaru", "q_new_sound_of_jade",
	"q_new_loom_of_dawn", "q_new_lantern_of_janggok", "q_new_echo_of_the_bell", "q_new_letter_from_seohae"]

var main: Control
var db
var fail := false
var n_ok := 0


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok:
		n_ok += 1
	else:
		fail = true
		print("[SAGA] ✗ ", what)


func _scenes(n: Dictionary) -> Array:
	var out: Array = [n.get("intro", {})]
	out.append_array(n.get("steps", []))
	out.append(n.get("outro", {}))
	return out


func _run() -> void:
	for i in 5:
		await process_frame
	db = root.get_node("/root/DataDB")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	var by_id := {}
	for q in db.story_quests():
		by_id[String(q["id"])] = q
	for qid in IDS:
		check(by_id.has(qid), "%s: 퀘스트 항목" % qid)
		if not by_id.has(qid):
			continue
		var q: Dictionary = by_id[qid]
		var route: Array = q["route"]
		check(RQ.validate(route, int(q["tier"]), String(q.get("rules", "route_rules"))) == "", "%s: 동선 규칙 %s" % [qid, RQ.validate(route, int(q["tier"]), String(q.get("rules", "route_rules")))])
		check(String(q.get("avail", {}).get("region", "")) == "MAP_" + String(route[0]).split("_")[1], "%s: avail.region = 첫 노드 권역" % qid)
		var n: Dictionary = DS.narrative(qid)
		check(not n.is_empty(), "%s: 서사" % qid)
		if n.is_empty():
			continue
		var steps: Array = n.get("steps", [])
		check(steps.size() == route.size(), "%s: 단계 수(%d) = 노드 수(%d)" % [qid, steps.size(), route.size()])
		for i in mini(steps.size(), route.size()):
			check(String(steps[i].get("bg", "")) == String(route[i]), "%s: 단계 %d 배경 = 노드" % [qid, i])
		var flags := {}   # 선택지가 세우는 플래그 → 후속 줄이 있는지
		var gated := {}
		var n_choice := 0
		for sc in _scenes(n):
			check(DB_node_ok(String(sc.get("bg", ""))), "%s: 장면 배경 노드 %s" % [qid, sc.get("bg", "")])
			for ln in sc.get("lines", []):
				var who := String(ln.get("who", "")).get_slice("@", 0)   # hero@joy 처럼 붙은 표정은 떼고 본다
				check(who == "hero" or who == "narration" or who.begins_with("npc:") or who.begins_with("cp_"), "%s: 화자 %s" % [qid, who])
				if who == "hero":
					var hv: Dictionary = ln.get("hero_variants", {})
					check(hv.has("merchant") and hv.has("eosa") and hv.has("dosa"), "%s: 주인공 말투 변형 3종 (%s)" % [qid, String(ln.get("text", "")).left(16)])
				var rf = ln.get("req", {}).get("flag", "")
				if String(rf) != "":
					gated[String(rf)] = true
			for c in sc.get("choices", []):
				n_choice += 1
				var fl := String(c.get("effects", {}).get("flag", ""))
				check(fl != "", "%s: 선택지 %s 플래그" % [qid, c.get("id", "")])
				flags[fl] = true
				check(String(c.get("result", "")) != "", "%s: 선택지 %s 즉시 반응" % [qid, c.get("id", "")])
		check(n_choice == 3, "%s: 선택지 3개" % qid)
		for fl in flags.keys():
			check(gated.has(fl), "%s: 플래그 %s 후속 줄" % [qid, fl])
		check(Array(n["outro"].get("lines", [])).size() >= 2, "%s: 여운·보상 줄" % qid)
	print("[SAGA] 통과 %d건 · %s" % [n_ok, "실패 있음" if fail else "모두 통과"])
	quit(1 if fail else 0)


func DB_node_ok(id: String) -> bool:
	return id != "" and db.region_of_node(id) != ""
