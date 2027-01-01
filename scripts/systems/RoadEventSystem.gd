class_name RoadEventSystem
extends RefCounted
## 27_road_events.json 기반 비전투 노상 돌발 이벤트 & 동료 명소/야영 한마디(Banter).


const RECENT_KEEP := 8  ## 다시 나오지 않게 기억해 두는 최근 길 위 사건 수


static func doc() -> Dictionary:
	return DataDB.docs.get("27_road_events.json", {})


## 장면에 적힌 자리·때가 지금과 맞는가.
## seasons = [0 봄~3 겨울] · night = 밤에만 · day = 낮에만 · weathers = 날씨 · near = 이 곳들에서 near_li(기본 20리) 안을 걸을 때("@port" = 모든 항구)
static func place_ok(ev: Dictionary, pos: Vector2 = Vector2.INF) -> bool:
	var gs := GameState
	var seas: Array = ev.get("seasons", [])
	if not seas.is_empty() and not seas.any(func(s): return int(s) == gs.season()):
		return false
	if bool(ev.get("night", false)) and not gs.is_night():
		return false
	if bool(ev.get("day", false)) and gs.is_night():
		return false
	var wts: Array = ev.get("weathers", [])
	if not wts.is_empty() and not (gs.weather in wts):
		return false
	var near: Array = spots(ev.get("near", []))
	if near.is_empty():
		return true
	if pos == Vector2.INF:
		return false
	var far := float(ev.get("near_li", 20)) * float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0))
	return near.any(func(n): return DataDB.region_of_node(String(n)) == gs.current_region and DataDB.node_pos(String(n)).distance_to(pos) <= far)


## 장소 목록 풀기: "@port" 는 31_sea.json 의 항구 전부
static func spots(ids: Array) -> Array:
	var out := ids.duplicate()
	if "@port" in out:
		out.erase("@port")
		out.append_array(DataDB.docs.get("31_sea.json", {}).get("ports", []))
	return out


## 도착 장면이 이 장소에 어울리는가(종류·시설·정해 둔 곳)
static func node_ok(sc: Dictionary, node_id: String) -> bool:
	var row := DataDB.get_row(node_id)
	var types: Array = sc.get("node_types", [])
	if not types.is_empty() and not (String(row.get("type", "")) in types):
		return false
	var facs: Array = sc.get("facilities", [])
	if not facs.is_empty() and not facs.any(func(f): return f in row.get("facilities", [])):
		return false
	var nds: Array = spots(sc.get("nodes", []))
	return nds.is_empty() or node_id in nds


static func try_road_event(terrain: String, near_node: String, force: bool = false, pos: Vector2 = Vector2.INF) -> Dictionary:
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
	if pos == Vector2.INF:
		pos = DataDB.node_pos(near_node)
	var pool := []
	for ev in d.get("road_events", []):
		var regs: Array = ev.get("regions", ["*"])
		if not ("*" in regs or gs.current_region in regs):
			continue
		var terrs: Array = ev.get("terrains", [])
		if not terrs.is_empty() and not (terrain in terrs):
			continue
		if not place_ok(ev, pos):
			continue
		pool.append(ev)
	for sc in d.get("choice_scenes", []):  # 선택지 장면(노상형)
		if String(sc.get("kind", "")) != "road" or not scene_ok(sc):
			continue
		var regs2: Array = sc.get("regions", ["*"])
		if not ("*" in regs2 or gs.current_region in regs2):
			continue
		var terrs2: Array = sc.get("terrains", [])
		if not terrs2.is_empty() and not (terrain in terrs2):
			continue
		if not place_ok(sc, pos):
			continue
		pool.append(sc)
	if pool.is_empty():
		return {}
	var recent: Array = gs.flags.get("road_recent", [])
	var fresh := pool.filter(func(x): return not (String(x["id"]) in recent))
	if not fresh.is_empty():  # 얼마 전에 본 일은 뒤로 미룬다(모두 본 것뿐이면 그대로 고른다)
		pool = fresh
	var meet := pool.filter(func(x): return x.has("after"))
	if not meet.is_empty():  # 도와준 사람을 다시 만나는 장면이 먼저
		pool = meet
	var picked: Dictionary = pool[gs.rng.randi_range(0, pool.size() - 1)]
	recent.append(String(picked["id"]))
	gs.flags["road_recent"] = recent.slice(maxi(0, recent.size() - RECENT_KEEP))
	gs.road_event_cd = gs.minutes + int(d.get("cooldown_minutes", 360))
	if picked.has("kind"):
		gs.banter_seen["scene:" + String(picked["id"])] = gs.day()
	var dlg: Dictionary = picked.get("dialogue", {}).duplicate(true)
	if String(dlg.get("bg", "")) == "":
		dlg["bg"] = near_node
		dlg["scape"] = "sea" if terrain == "water" else "road"  # 마을 그림 대신 걷던 길의 풍경
	if String(dlg.get("title", "")) == "":
		dlg["title"] = String(picked.get("title", "길 위의 일"))
	if not force:
		dlg["resume_travel"] = true
	gs.request_dialogue(dlg)
	return picked


## 선택지 장면이 지금 나올 수 있는가: 켜짐 · 등급 · 한 번만/쿨다운
static func scene_ok(sc: Dictionary) -> bool:
	var gs := GameState
	if not bool(sc.get("enabled", true)):
		return false
	if gs.rank < int(sc.get("rank_min", 1)) or gs.rank > int(sc.get("rank_max", 99)):
		return false
	if sc.has("req") and DialogueSystem.check_req(sc["req"]) != "":
		return false
	var af: Dictionary = sc.get("after", {})  # 앞 장면을 본 뒤 며칠이 지나야 나오는 이어지는 만남
	if not af.is_empty():
		var first := "scene:" + String(af["scene"])
		if not gs.banter_seen.has(first) or gs.day() - int(gs.banter_seen[first]) < int(af.get("days", 0)):
			return false
	var sid := "scene:" + String(sc.get("id", ""))
	if gs.banter_seen.has(sid):
		if bool(sc.get("once", false)):
			return false
		if gs.day() - int(gs.banter_seen[sid]) < int(sc.get("cooldown_days", 7)):
			return false
	return true


## 장소에 도착했을 때 선택지 장면(node_enter) 한 편을 확률로 띄운다. 띄우면 true
static func try_arrival_scene(node_id: String, force_id: String = "") -> bool:
	var d := doc()
	var gs := GameState
	if d.is_empty():
		return false
	if force_id == "":
		if gs.tutorial_id != "" and gs.tutorial_step < 11:
			return false
		if gs.minutes < gs.road_event_cd or gs.rng.randf() >= float(d.get("arrival_scene_chance", 0.3)):
			return false
	var pool := []
	for sc in d.get("choice_scenes", []):
		if String(sc.get("kind", "")) != "node_enter":
			continue
		if force_id != "" and String(sc.get("id", "")) != force_id:
			continue
		if force_id == "" and not (scene_ok(sc) and place_ok(sc)):
			continue
		var regs: Array = sc.get("regions", ["*"])
		if not ("*" in regs or gs.current_region in regs):
			continue
		if not node_ok(sc, node_id):
			continue
		pool.append(sc)
	if pool.is_empty():
		return false
	var picked: Dictionary = pool[gs.rng.randi_range(0, pool.size() - 1)]
	gs.road_event_cd = gs.minutes + int(d.get("cooldown_minutes", 360))
	gs.banter_seen["scene:" + String(picked["id"])] = gs.day()
	var dlg: Dictionary = picked.get("dialogue", {}).duplicate(true)
	if String(dlg.get("bg", "")) == "":
		dlg["bg"] = node_id
	dlg["title"] = String(picked.get("title", "이야기"))
	gs.request_dialogue(dlg)
	return true


## 물 위의 일: kind = sea(뱃길) | river(나루 도선). regs 가운데 한 곳이라도 맞으면 나온다. resume 이면 대화 뒤 가던 길을 잇는다
static func try_water_scene(kind: String, near_node: String, regs: Array, resume := true) -> bool:
	var dlg := pick_water_scene(kind, near_node, regs, resume)
	if dlg.is_empty():
		return false
	GameState.request_dialogue(dlg)
	return true


## 물 위의 장면 하나를 골라 대화 사본으로 준다(없으면 {}). 띄우는 일은 부른 쪽에서 한다
static func pick_water_scene(kind: String, near_node: String, regs: Array, resume := true) -> Dictionary:
	var gs := GameState
	var pool: Array = doc().get("choice_scenes", []).filter(func(sc):
		if String(sc.get("kind", "")) != kind or not scene_ok(sc) or not place_ok(sc, DataDB.node_pos(near_node)):  # 철·밤낮·날씨가 맞는 것만
			return false
		var want: Array = sc.get("regions", ["*"])
		return "*" in want or regs.any(func(r): return r in want))
	if pool.is_empty():
		return {}
	var picked: Dictionary = pool[gs.rng.randi_range(0, pool.size() - 1)]
	gs.banter_seen["scene:" + String(picked["id"])] = gs.day()
	if kind == "river":
		gs.road_event_cd = gs.minutes + int(doc().get("cooldown_minutes", 360))
	var dlg: Dictionary = picked["dialogue"].duplicate(true)
	if String(dlg.get("bg", "")) == "":
		dlg["bg"] = near_node
		dlg["scape"] = "sea"
	dlg["title"] = String(picked.get("title", "물 위의 일"))
	if resume:
		dlg["resume_travel"] = true
	return dlg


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
		var btxt := String(b.get("text", ""))
		if "{" in btxt:
			var rname := String(DataDB.region_row(gs.current_region).get("name", "이 고장"))
			var pname := DataDB.display_name(node_id) if node_id != "" else rname
			btxt = btxt.replace("{region}", rname).replace("{place}", pname)
		gs.note("【동행 한마디 · %s】 \"%s\"" % [DataDB.display_name(cid), btxt])
		return b
	return {}


## 야영 한마디 3단 우선순위: 1) 승급 퀘스트/랭크업 알림(15일 쿨) → 2) 27_road_events 야영 대사(30일 쿨) → 3) 40% 권역·활동 한마디
static func check_camp_banter(node_id: String, activity: String = "rest") -> String:
	var gs := GameState
	if gs.party.is_empty():
		return ""
	# 1순위: 승급 가능 또는 곧 승급할 동료 알림 (15일 쿨다운)
	for cid in gs.party:
		var c := String(cid)
		var pq := CompanionSystem.next_promotion(c)
		if pq.is_empty():
			continue
		if gs.rank >= int(pq.get("min_rank", pq["tier"])):
			var pid := "camp_promo:%s:%d" % [c, int(pq["tier"])]
			if not gs.banter_seen.has(pid) or gs.day() - int(gs.banter_seen[pid]) >= 15:
				gs.banter_seen[pid] = gs.day()
				var lock := CompanionSystem.promotion_lock(c, pq)
				var msg := ""
				if lock == "":
					msg = "지금이 바로 제 길을 시험할 때입니다. (%s 수락 가능)" % String(pq.get("name", "승급"))
				elif lock.begins_with("친밀도"):
					msg = "함께 더 많은 길을 걷고 마음을 나눈 뒤 승급 의뢰를 청하고 싶습니다. (%s)" % lock
				else:
					msg = "%s 쪽을 들를 일이 있다면 제 옛 인연을 살펴봐 주시겠소? (%s)" % [DataDB.display_name(String(pq.get("trigger_node", ""))), lock]
				CompanionSystem.add_bond(c, 3, "야영 승급 대화")
				gs.note("【동행 한마디 · %s】 \"%s\"" % [DataDB.display_name(c), msg])
				return msg
	# 2순위: 기존 정형 야영 대사 (30일 쿨다운)
	var b := check_banter("camp", node_id)
	if not b.is_empty():
		return String(b.get("text", ""))
	# 3순위: 2트랙 동적 야영 한마디 (camp_banter_any 우선 → 정적 예비 대사)
	if activity == "rest" and gs.rng.randf() >= 0.40:
		return ""
	var cid := String(gs.party[gs.rng.randi_range(0, gs.party.size() - 1)])
	var any_pool: Array = doc().get("camp_banter_any", [])
	if activity == "rest" and not any_pool.is_empty():
		var fam := String(DataDB.get_row(cid).get("family", DataDB.get_row(cid).get("yu_bul_seon_type", "")))
		var role := "scholar" if fam == "yu" else ("spiritual" if fam in ["bul", "seon"] else ("merchant" if "sang" in DataDB.get_row(cid).get("knowledge_add", {}).keys() else "any"))
		var filtered := []
		for row in any_pool:
			var rrole := String(row.get("role", "any"))
			if rrole == "any" or rrole == role:
				filtered.append(row)
		var use_pool := filtered if not filtered.is_empty() else any_pool
		var pick: Dictionary = use_pool[gs.rng.randi_range(0, use_pool.size() - 1)]
		var rname := String(DataDB.region_row(gs.current_region).get("name", "이 고을"))
		var pname := DataDB.display_name(node_id) if node_id != "" else rname
		var msg := String(pick.get("text", "")).replace("{region}", rname).replace("{place}", pname).replace("{name}", gs.hero_name if gs.hero_name != "" else DataDB.display_name(gs.class_id))
		gs.note("【야영 · %s】 \"%s\"" % [DataDB.display_name(cid), msg])
		return msg
	var pool_act := {
		"perform": ["달빛 아래 가락이 흥겹구려. 내일 발걸음이 한결 가볍겠소.", "모닥불과 노랫소리가 있으니 고단함도 잊힙니다."],
		"meditate": ["숨을 고르니 산천의 기운이 손끝까지 맑게 돕니다.", "밤하늘 별자리 아래서 마음이 차분히 가라앉는군요."],
		"guard": ["길목을 어찌 뚫을지 밤새 그려 보았으니, 내일은 허둥대지 않겠지요.", "날을 벼리고 끈을 조여 두었소. 이제 고개가 두렵지 않구려."],
		"tinker": ["불빛 아래 행장을 손봐 두니 험로도 두렵지 않습니다.", "연장 손질을 마쳤으니 내일 짐 꾸리기가 한결 수월하겠지요."],
	}
	var line := ""
	if pool_act.has(activity):
		var arr: Array = pool_act[activity]
		line = String(arr[gs.rng.randi_range(0, arr.size() - 1)])
	else:
		var rname := String(DataDB.region_row(gs.current_region).get("name", "이 고을"))
		var rest_lines := [
			"%s의 밤바람이 제법 서늘합니다. 불씨를 살피고 주무시죠." % rname,
			"긴 여정 끝에 모닥불을 쬐니 한결 살 것 같습니다.",
			"%s 길은 내일도 멀겠으나 일행과 함께라면 든든합니다." % rname,
		]
		line = String(rest_lines[gs.rng.randi_range(0, rest_lines.size() - 1)])
	gs.note("【야영 · %s】 \"%s\"" % [DataDB.display_name(cid), line])
	return line
