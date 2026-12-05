class_name RoadEventSystem
extends RefCounted
## 27_road_events.json 기반 비전투 노상 돌발 이벤트 & 동료 명소/야영 한마디(Banter).


static func doc() -> Dictionary:
	return DataDB.docs.get("27_road_events.json", {})


static func try_road_event(terrain: String, near_node: String, force: bool = false) -> Dictionary:
	var d := doc()
	if d.is_empty():
		return {}
	var gs := GameState
	if not force:
		if gs.tutorial_id != "" and gs.tutorial_step < 11:
			return {}
		if gs.minutes < gs.road_event_cd:
			return {}
		if gs.rng.randf() >= float(d.get("chance_per_tick", 0.14)):
			return {}
	var pool := []
	for ev in d.get("road_events", []):
		var regs: Array = ev.get("regions", ["*"])
		if not ("*" in regs or gs.current_region in regs):
			continue
		var terrs: Array = ev.get("terrains", [])
		if not terrs.is_empty() and not (terrain in terrs):
			continue
		var wts: Array = ev.get("weathers", [])
		if not wts.is_empty() and not (gs.weather in wts):
			continue
		pool.append(ev)
	if pool.is_empty():
		return {}
	var picked: Dictionary = pool[gs.rng.randi_range(0, pool.size() - 1)]
	gs.road_event_cd = gs.minutes + int(d.get("cooldown_minutes", 360))
	var dlg: Dictionary = picked.get("dialogue", {}).duplicate(true)
	if String(dlg.get("bg", "")) == "":
		dlg["bg"] = near_node
	if String(dlg.get("title", "")) == "":
		dlg["title"] = String(picked.get("title", "길 위의 일"))
	if not force:
		dlg["resume_travel"] = true
	gs.request_dialogue(dlg)
	return picked


static func check_banter(trigger: String, node_id: String = "") -> Dictionary:
	var d := doc()
	if d.is_empty():
		return {}
	var gs := GameState
	if gs.party.is_empty():
		return {}
	for b in d.get("banter", []):
		if String(b.get("trigger", "")) != trigger:
			continue
		var cid := String(b.get("companion", ""))
		if not (cid in gs.party):
			continue
		var bid := String(b.get("id", ""))
		if gs.banter_seen.has(bid) and gs.day() - int(gs.banter_seen[bid]) < 30:
			continue
		var regs: Array = b.get("regions", ["*"])
		if not ("*" in regs or gs.current_region in regs):
			continue
		var nds: Array = b.get("nodes", [])
		if not nds.is_empty() and not (node_id in nds):
			continue
		gs.banter_seen[bid] = gs.day()
		CompanionSystem.add_bond(cid, int(b.get("bond", 5)), "여정 한마디")
		gs.note("【동행 한마디 · %s】 \"%s\"" % [DataDB.display_name(cid), String(b.get("text", ""))])
		return b
	return {}
