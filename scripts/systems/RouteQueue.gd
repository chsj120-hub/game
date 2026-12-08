class_name RouteQueue
extends RefCounted
## 동선 큐 압축 규칙 (2~5 노드): 1~2등급 동일 권역 2노드 / 3~4등급 인접 2~3권역 3노드 / 5등급 전국 3~5권역 4~5노드.
## 국가유산 답사·탈것·장비 전용 퀘스트·동료 영입·탐색 인스턴스·이벤트 단계에 일괄 적용. 보상은 economy quest 공식.
## 전설 퀘스트(24_story type=lore)는 rules="lore_quest_rules"(같은 권역·마지막 노드=유산)를 쓴다.
## 서사: 수락 → narratives intro, 동선 i번째 도착 → steps[i], 완료 → outro (DialogueSystem.play_quest)


static func rule_for(tier: int, rules_key: String = "route_rules") -> Dictionary:
	return DataDB.overview.get(rules_key, {}).get(str(clampi(tier, 1, 5)), {})


static func validate(route: Array, tier: int, rules_key: String = "route_rules") -> String:
	var rule := rule_for(tier, rules_key)
	var n: Array = rule.get("nodes", [2, 5])
	if route.size() < int(n[0]) or route.size() > int(n[1]):
		return "노드 수 %d (허용 %d~%d)" % [route.size(), int(n[0]), int(n[1])]
	var regions := []
	for node in route:
		var r := DataDB.region_of_node(String(node))
		if r == "":
			return "알 수 없는 노드: %s" % node
		if not (r in regions):
			regions.append(r)
	match String(rule.get("scope", "")):
		"same_region":
			if regions.size() != 1:
				return "동일 권역이어야 함 (현재 %d개 권역)" % regions.size()
		"adjacent", "nationwide":
			var rr: Array = rule.get("regions", [1, 17])
			if regions.size() < int(rr[0]) or regions.size() > int(rr[1]):
				return "권역 수 %d (허용 %d~%d)" % [regions.size(), int(rr[0]), int(rr[1])]
			if String(rule["scope"]) == "adjacent" and not _connected(regions):
				return "권역들이 서로 인접하지 않음"
	return ""


static func _connected(regions: Array) -> bool:
	if regions.size() <= 1:
		return true
	var seen := [regions[0]]
	var queue := [regions[0]]
	while queue.size() > 0:
		var cur = queue.pop_front()
		for nb in DataDB.adjacent(String(cur)) + DataDB.sea_adjacent(String(cur)):
			if nb in regions and not (nb in seen):
				seen.append(nb)
				queue.append(nb)
	return seen.size() == regions.size()


static func describe(route: Array) -> String:
	var names := PackedStringArray()
	for n in route:
		names.append(DataDB.display_name(String(n)))
	return " → ".join(names)


const SAMGUK_TREASURES := {
	"goguryeo_gangseo_crown": {"items": ["eq_her_136"], "hers": ["her_136", "her_n288"], "label": "고구려 강서 금동관·사신도"},
	"baekje_muryeong_crown": {"items": ["eq_her_n123", "eq_her_n125"], "hers": ["her_n123", "her_n125"], "label": "백제 무령왕릉 금제관식·금동대향로"},
	"silla_geumgwanchong_crown": {"items": ["eq_her_n084", "eq_her_127"], "hers": ["her_n084", "her_127"], "label": "신라 금관총 금관"},
}


static func unlock_req_reason(q: Dictionary) -> String:
	var ur: Dictionary = q.get("unlock_requirements", {}) if typeof(q.get("unlock_requirements")) == TYPE_DICTIONARY else {}
	if ur.is_empty():
		return ""
	var gs := GameState
	if ur.has("rank") and gs.rank < int(ur["rank"]):
		return "신분 Rank %d 필요" % int(ur["rank"])
	if ur.has("req_flag") and not bool(gs.flags.get(String(ur["req_flag"]), false)):
		return "선행 이야기 진행 필요"
	if ur.has("req_flags"):
		for rf in ur["req_flags"]:
			if not bool(gs.flags.get(String(rf), false)):
				return "선행 조건 미충족"
	var lm_err := LandmarkSystem.check_req(ur)
	if lm_err != "":
		return lm_err
	if bool(ur.get("main_ending_completed", false)) and not gs.ending_seen:
		return "메인 시나리오 엔딩 완료 필요"
	if ur.has("all_17_regions_city_dev_tier_min"):
		var need_lv := int(ur["all_17_regions_city_dev_tier_min"])
		var regs := DataDB.regions()
		var ok_cnt := 0
		for r in regs:
			var rid := String(r["id"])
			var mx := 0
			for n in DataDB.nodes_in(rid):
				mx = maxi(mx, int(gs.town_dev.get(String(n["id"]), 0)))
			if mx >= need_lv:
				ok_cnt += 1
		if ok_cnt < regs.size():
			return "전 17권역 도시 발전 %d단계 이상 필요 (%d/%d)" % [need_lv, ok_cnt, regs.size()]
	if ur.has("unexplored_hidden_nodes_per_region_max"):
		var mx_unexp := int(ur["unexplored_hidden_nodes_per_region_max"])
		for r in DataDB.regions():
			var rid := String(r["id"])
			var unexp := 0
			for n in DataDB.nodes_in(rid):
				if bool(n.get("hidden", false)) and not gs.discovered.has(String(n["id"])):
					unexp += 1
			if unexp > mx_unexp:
				return "%s 미발견 은닉지 %d곳 이하 필요 (남은 %d곳)" % [String(r.get("name", rid)), mx_unexp, unexp]
	if ur.has("map_unlock_rate_min"):
		var all_nodes := DataDB.nodes()
		var explored := 0
		for n in all_nodes:
			var nid := String(n["id"])
			if gs.visited_nodes.has(nid) or gs.discovered.has(nid):
				explored += 1
		var rate := float(explored) / float(maxi(1, all_nodes.size()))
		var req_rate := float(ur["map_unlock_rate_min"])
		if rate < req_rate:
			return "전국 답사율 %d%% 이상 필요 (현재 %d%%)" % [int(round(req_rate * 100.0)), int(round(rate * 100.0))]
	if ur.has("samguk_treasures"):
		var missing := PackedStringArray()
		for tk in ur["samguk_treasures"]:
			var spec: Dictionary = SAMGUK_TREASURES.get(String(tk), {})
			var ok := false
			for iid in spec.get("items", []):
				if gs.has_item(String(iid)):
					ok = true
					break
			if not ok:
				for hid in spec.get("hers", []):
					if gs.heritage_state.get(String(hid), "") != "":
						ok = true
						break
			if not ok:
				missing.append(String(spec.get("label", tk)))
		if not missing.is_empty():
			return "삼국 보물 필요: %s" % ", ".join(missing)
	return ""


## 수락 잠금 사유(빈 문자열 = 수락 가능). 승급 퀘스트는 신분·동행·지식·시작 장소까지 검사
static func quest_limits() -> Dictionary:
	return DataDB.overview.get("quest_limits", {"per_region": 3, "global": 6, "exempt_types": ["hero_mandatory", "post_ending", "intro"], "rumor_chance_inn": 0.65, "rumor_chance_field": 0.35, "rumor_per_knowledge": 0.05})


static func is_limit_exempt(qtype: String) -> bool:
	return qtype in quest_limits().get("exempt_types", ["hero_mandatory", "post_ending", "intro"])


static func active_counts(region_id: String = "") -> Dictionary:
	var lim := quest_limits()
	var g_cnt := 0
	var r_cnt := 0
	for qid in GameState.active_quests.keys():
		var aq: Dictionary = GameState.active_quests[qid]
		if is_limit_exempt(String(aq.get("type", ""))):
			continue
		g_cnt += 1
		var r: Array = aq.get("route", [])
		var qreg := DataDB.region_of_node(String(r[0])) if not r.is_empty() else ""
		if region_id != "" and qreg == region_id:
			r_cnt += 1
	return {
		"global": g_cnt,
		"region": r_cnt,
		"max_global": int(lim.get("global", 6)),
		"max_region": int(lim.get("per_region", 3)),
	}


static func lock_reason(q: Dictionary) -> String:
	if q.has("companion"):
		return CompanionSystem.promotion_lock(String(q["companion"]), q)
	if q.has("bond_companion"):
		return CompanionSystem.bond_quest_lock(String(q["bond_companion"]), q)
	var av: Dictionary = q.get("avail", {})
	if av.has("heritage_resolved") and not (String(GameState.heritage_state.get(String(av["heritage_resolved"]), "")) in ["donate", "sell", "sell_black"]):
		return "%s 답사 후 비전서를 기증·매각했을 때만" % DataDB.display_name(String(av["heritage_resolved"]))
	if av.has("prereq_quest") and not (String(av["prereq_quest"]) in GameState.completed_quests):
		return "선행 퀘스트 완료 필요: %s" % DataDB.display_name(String(av["prereq_quest"]))
	if av.has("min_knowledge") and typeof(av["min_knowledge"]) == TYPE_DICTIONARY:
		var pk := GameState.party_knowledge()
		var knames: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("names", {})
		for k in av["min_knowledge"].keys():
			var need := int(av["min_knowledge"][k])
			if int(pk.get(k, 0)) < need:
				return "%s %d랭크 필요" % [String(knames.get(k, k)), need]
	var ur_lock := unlock_req_reason(q)
	if ur_lock != "":
		return ur_lock
	if GameState.rank < int(q.get("min_rank", 1)):
		return "Rank %d 필요" % int(q.get("min_rank", 1))
	var qtype := String(q.get("type", ""))
	if not is_limit_exempt(qtype) and not GameState.active_quests.has(q.get("id", "")):
		var qreg := String(av.get("region", ""))
		if qreg == "" and q.get("route", []).size() > 0:
			qreg = DataDB.region_of_node(String(q["route"][0]))
		var cnt := active_counts(qreg)
		if int(cnt["global"]) >= int(cnt["max_global"]):
			return "전국 동시 진행 한도 (%d/%d) 도달" % [int(cnt["global"]), int(cnt["max_global"])]
		if qreg != "" and int(cnt["region"]) >= int(cnt["max_region"]):
			return "권역 동시 진행 한도 (%d/%d) 도달" % [int(cnt["region"]), int(cnt["max_region"])]
	return ""


static func start_quest(q: Dictionary) -> bool:
	var gs := GameState
	var lock := lock_reason(q)
	if lock != "":
		gs.note("[수락 불가] %s: %s" % [q["name"], lock])
		return false
	var err := validate(q["route"], int(q["tier"]), String(q.get("rules", "route_rules")))
	if err != "":
		gs.note("[동선 큐 규칙 위반] %s: %s" % [q["name"], err])
		return false
	if gs.active_quests.has(q["id"]) or q["id"] in gs.completed_quests:
		gs.note("이미 진행 중이거나 완료한 퀘스트입니다.")
		return false
	gs.unlock_quest(String(q["id"]))
	var entry := {"name": q["name"], "tier": int(q["tier"]), "type": q["type"], "route": q["route"].duplicate(), "index": 0, "reward": q["reward"]}
	if q.has("hidden_boss") and typeof(q["hidden_boss"]) == TYPE_DICTIONARY and not Dictionary(q["hidden_boss"]).is_empty():
		entry["hidden_boss"] = Dictionary(q["hidden_boss"]).duplicate(true)
	gs.active_quests[q["id"]] = entry
	gs.note("퀘스트 수락: %s — 동선 %s" % [q["name"], describe(q["route"])])
	DialogueSystem.play_quest(String(q["id"]), "intro")
	_reveal_target(String(q["id"]))
	on_node_visited(gs.current_node)
	gs.stats_changed.emit()
	return true


static func current_target(qid: String) -> String:
	var q: Dictionary = GameState.active_quests.get(qid, {})
	if q.is_empty():
		return ""
	return String(q["route"][mini(int(q["index"]), q["route"].size() - 1)])


## 노드(또는 유산) 방문 시 진행. 유산 목표는 그 유산 노드 도착으로도 인정.
static func on_node_visited(node_id: String) -> Array:
	var gs := GameState
	var finished := []
	for qid in gs.active_quests.keys():
		var q: Dictionary = gs.active_quests[qid]
		if q.get("ready", false):
			continue
		var target := String(q["route"][int(q["index"])])
		if target != node_id and DataDB.node_of(target) != node_id:
			continue
		DialogueSystem.play_quest(String(qid), "step", int(q["index"]))
		q["index"] = int(q["index"]) + 1
		if int(q["index"]) >= q["route"].size():
			finished.append(qid)
		else:
			gs.note("[%s] %d/%d — 다음: %s" % [q["name"], q["index"], q["route"].size(), DataDB.display_name(String(q["route"][q["index"]]))])
			_reveal_target(String(qid))
	for qid in finished:
		_complete(qid)
	return finished


## 다음 목표가 은닉 노드면 서사 단서로 자동 발견(지도에 표시)
static func _reveal_target(qid: String) -> void:
	var gs := GameState
	var nid := DataDB.node_of(current_target(qid))
	var n := DataDB.get_row(nid)
	if n.get("hidden", false) and not gs.discovered.has(nid):
		gs.discovered[nid] = true
		gs.note("[단서] 숨은 장소 %s 이(가) 지도에 드러났습니다." % DataDB.display_name(nid))


static func _complete(qid: String) -> void:
	var gs := GameState
	var q: Dictionary = gs.active_quests[qid]
	if q["reward"].has("instance"):
		q["index"] = q["route"].size() - 1
		q["ready"] = true
		gs.note("[%s] 결전지 도착! 연속전투를 시작하세요." % q["name"])
		return
	if q.has("hidden_boss") and typeof(q["hidden_boss"]) == TYPE_DICTIONARY and not Dictionary(q["hidden_boss"]).is_empty():
		q["index"] = q["route"].size() - 1
		q["ready"] = true
		gs.note("【%s】 결전지 도착! [퀘스트 장부]에서 숨은 보스 결전을 시작하세요." % q["name"])
		return
	complete_external(qid)


static func complete_external(qid: String) -> void:
	var gs := GameState
	if not gs.active_quests.has(qid):
		return
	var q: Dictionary = gs.active_quests[qid]
	gs.active_quests.erase(qid)
	gs.completed_quests.append(qid)
	DialogueSystem.play_quest(String(qid), "outro")
	grant(q["reward"], int(q["tier"]), String(q["type"]), DataDB.region_of_node(String(q["route"][-1])))
	gs.note("퀘스트 완료: %s" % q["name"])
	EventSystem.check_true_ending()


static func fail_quest(qid: String, from_battle: bool = false) -> void:
	var gs := GameState
	var q: Dictionary = gs.active_quests.get(qid, {})
	if q.is_empty():
		return
	var prog := int(q.get("index", 0))
	gs.active_quests.erase(qid)
	var cons := String(q["reward"].get("fail_consolation", ""))
	if cons != "" and (prog >= 1 or from_battle) and not (cons in gs.mojak_unlocked):
		gs.mojak_unlocked.append(cons)
		gs.note("퀘스트 포기… 패자부활: %s 단조법 해금" % DataDB.display_name(cons))
	else:
		gs.note("퀘스트 포기 — 처음부터 다시 시작할 수 있습니다.")
	gs.stats_changed.emit()


static func grant(reward: Dictionary, tier: int, qtype: String, region: String = "") -> void:
	var gs := GameState
	if reward.has("item"):
		var it_id := String(reward["item"])
		if qtype == "recipe" and gs.has_item(it_id) and (reward.has("fallback_item") or reward.has("fallback_knowledge_xp")):
			if reward.has("fallback_item"):
				var fb_id := String(reward["fallback_item"])
				gs.add_item(fb_id)
				gs.note("이미 보유한 비전서 — 대체 보상 획득: %s" % DataDB.display_name(fb_id))
			if reward.has("fallback_knowledge_xp") and typeof(reward["fallback_knowledge_xp"]) == TYPE_DICTIONARY:
				for k in reward["fallback_knowledge_xp"].keys():
					gs.add_knowledge_xp(String(k), int(reward["fallback_knowledge_xp"][k]))
		else:
			gs.add_item(it_id)
			gs.note("획득: %s" % DataDB.display_name(it_id))
	if reward.has("mount"):
		gs.add_item(String(reward["mount"]))
		gs.equip(String(reward["mount"]), "mount")
	if reward.has("companion"):
		gs.recruit(String(reward["companion"]))
	if reward.has("companion_tier"):
		CompanionSystem.promote(String(reward["companion_tier"]["id"]), int(reward["companion_tier"]["tier"]))
	if reward.has("heritage_unlock"):
		gs.note("【전설 해금】 %s — 이제 답사할 수 있습니다." % DataDB.display_name(String(reward["heritage_unlock"])))
	if reward.has("secondary_unlock"):
		var sec = reward["secondary_unlock"]
		var sec_list: Array = sec if typeof(sec) == TYPE_ARRAY else [sec]
		for sh in sec_list:
			if String(sh) != "":
				gs.note("【연계 유산 해금】 %s" % DataDB.display_name(String(sh)))
	if reward.has("knowledge_xp") and typeof(reward["knowledge_xp"]) == TYPE_DICTIONARY:
		for k in reward["knowledge_xp"].keys():
			gs.add_knowledge_xp(String(k), int(reward["knowledge_xp"][k]))
	if reward.has("learn_skill") and String(reward["learn_skill"]) != "":
		gs.learn_skill(String(reward["learn_skill"]))
	if reward.has("bond_awaken") and String(reward["bond_awaken"]) != "":
		CompanionSystem.awaken_companion(String(reward["bond_awaken"]), int(reward.get("bond_gain", 25)))
	if reward.has("title") and String(reward["title"]) != "":
		var tt := String(reward["title"])
		gs.flags["title:" + tt] = true
		gs.flags["hero_title"] = tt
		gs.note("칭호 획득: 【%s】" % tt)
	var rep := Balance.quest_reward(tier, qtype, "rep")
	var mon := Balance.quest_reward(tier, qtype, "money") + int(reward.get("money", 0))
	if rep > 0:
		gs.note("명성 +%d" % gs.add_reputation(rep, region, qtype in ["gwana_doc", "bounty"]))
	if mon > 0:
		gs.add_money(mon)
		gs.note("엽전 +%d냥" % mon)


## 데이터에서 퀘스트형 획득 경로 수집
static func available_quests() -> Array:
	var gs := GameState
	var out := []
	for it in DataDB.table("02_equipment.json", "items"):
		var a: Dictionary = it.get("acquire", {})
		if a.get("type", "") == "quest":
			var r0: Array = a.get("route", [])
			if not r0.is_empty() and DataDB.region_of_node(String(r0[0])) != gs.current_region:
				continue
			out.append({"id": "q_" + it["id"], "name": String(a.get("quest_name", it["name"])), "tier": int(it["tier"]), "type": "gear",
				"min_rank": int(a.get("min_rank", it["tier"])), "route": a["route"],
				"reward": {"item": it["id"], "fail_consolation": a.get("fail_consolation", "")}})
	for m in DataDB.table("07_mounts.json", "mounts"):
		var a2: Dictionary = m.get("acquire", {})
		if a2.get("type", "") == "quest":
			var rm: Array = a2.get("route", [])
			if not rm.is_empty() and DataDB.region_of_node(String(rm[0])) != gs.current_region:
				continue
			out.append({"id": "q_" + m["id"], "name": String(a2["quest_name"]), "tier": int(m["tier"]), "type": "mount",
				"min_rank": int(m.get("min_rank", 1)), "route": a2["route"], "reward": {"mount": m["id"]}})
	for c in DataDB.table("13_companions.json", "companions"):
		var r: Dictionary = c.get("recruit", {})
		if r.has("route"):
			var rc: Array = r.get("route", [])
			if not rc.is_empty() and DataDB.region_of_node(String(rc[0])) != gs.current_region:
				continue
			out.append({"id": "q_" + c["id"], "name": "동료 영입: " + String(c["name"]), "tier": int(c["tier"]), "type": "companion",
				"min_rank": int(r.get("min_rank", 1)), "route": r["route"], "reward": {"companion": c["id"]}})
	for cid in gs.companions.keys():  # 보유 동료의 다음 승급 퀘스트(서사 맞춤, 시작 장소 트리거)
		var pq := CompanionSystem.next_promotion(String(cid))
		if not pq.is_empty():
			out.append({"id": String(pq["id"]), "name": String(pq["name"]), "tier": int(pq["tier"]), "type": String(DataDB.overview.get("companion_promotion", {}).get("quest_type", "companion_promo")),
				"min_rank": int(pq["min_rank"]), "route": pq["route"], "companion": String(cid), "lore": String(pq.get("lore", "")),
				"reward": {"companion_tier": {"id": String(cid), "tier": int(pq["tier"])}}})
		var cs := String(cid)
		if not CompanionSystem.is_awakened(cs) and CompanionSystem.bond_of(cs) >= 50:
			var bq := CompanionSystem.bond_quest_of(cs)
			if not bq.is_empty():
				var bq_copy := bq.duplicate(true)
				bq_copy["bond_companion"] = cs
				out.append(bq_copy)
	for sq in DataDB.story_quests():  # 24 시트: 레시피 비전 전수·전설(현재 권역에서만 목록에 표시)
		if story_available(sq):
			out.append(sq)
	for inst in DataDB.instances():
		var ri: Array = inst.get("route", [])
		if not ri.is_empty() and DataDB.region_of_node(String(ri[0])) != gs.current_region:
			continue
		out.append({"id": "q_" + inst["id"], "name": "[탐색] " + String(inst["name"]), "tier": int(inst["tier"]), "type": "instance",
			"min_rank": maxi(1, int(inst["tier"]) - 1), "route": inst["route"], "reward": {"instance": inst["id"]}})
	return out


## 24 시트 퀘스트 노출 조건 avail: region(현재 권역) · not_has(보유 시 숨김) · heritage_unvisited(답사 전) · heritage_resolved(잠금 사유로 표시)
## · scenario(그 시나리오로 시작했을 때만 — 영웅 필수 퀘스트) · ending_done(메인 엔딩을 본 뒤에만 — 엔딩 후 퀘스트) · rumor_required(소문 해금 필요)
static func story_available(q: Dictionary) -> bool:
	var gs := GameState
	var av: Dictionary = q.get("avail", {})
	if av.has("region") and String(av["region"]) != gs.current_region:
		return false
	if av.has("scenario") and String(av["scenario"]) != gs.scenario_id:
		return false
	if bool(av.get("ending_done", false)) and not gs.ending_seen:
		return false
	if av.has("not_has") and gs.has_item(String(av["not_has"])):
		return false
	if av.has("heritage_unvisited") and gs.heritage_state.has(String(av["heritage_unvisited"])):
		return false
	if av.has("heritage_resolved") and not gs.heritage_state.has(String(av["heritage_resolved"])):
		return false  # 아직 답사하지 않은 유산의 비전은 목록에 띄우지 않음(유산 답사가 첫 번째 길)
	if bool(av.get("rumor_required", false)) and not gs.unlocked_quests.has(String(q["id"])):
		return false
	return true


## 주막 소문 듣기 / 필드 탐색으로 현재 권역 소문 필요(rumor_required) 퀘스트 1건 영구 해금
static func try_rumor_quest(source: String = "inn") -> String:
	var gs := GameState
	var pool := []
	for sq in DataDB.story_quests():
		var qid := String(sq["id"])
		var av: Dictionary = sq.get("avail", {})
		if not bool(av.get("rumor_required", false)):
			continue
		if gs.unlocked_quests.has(qid) or gs.active_quests.has(qid) or (qid in gs.completed_quests):
			continue
		if av.has("region") and String(av["region"]) != gs.current_region:
			continue
		if av.has("scenario") and String(av["scenario"]) != gs.scenario_id:
			continue
		if bool(av.get("ending_done", false)) and not gs.ending_seen:
			continue
		pool.append(sq)
	if pool.is_empty():
		return ""
	var lim := quest_limits()
	var base := float(lim.get("rumor_chance_inn", 0.65)) if source == "inn" else float(lim.get("rumor_chance_field", 0.35))
	var pk := gs.party_knowledge()
	var k_lv := maxi(int(pk.get("sa", 0)), int(pk.get("sang", 0)))
	var chance := minf(0.95, base + float(lim.get("rumor_per_knowledge", 0.05)) * float(k_lv))
	if gs.rng.randf() >= chance:
		return ""
	var picked: Dictionary = pool[gs.rng.randi_range(0, pool.size() - 1)]
	var pid := String(picked["id"])
	gs.unlock_quest(pid)
	var start_nm := DataDB.display_name(String(picked["route"][0])) if not picked.get("route", []).is_empty() else "이 권역"
	gs.note("【소문 해금】 '%s' 의뢰 단서를 들었습니다! (%s 출발 · 장부에서 확인)" % [String(picked["name"]), start_nm])
	return pid
