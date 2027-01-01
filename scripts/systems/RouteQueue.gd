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
	var ce := ConditionEval.check(ur, {"skip_location": true})
	if ce != "":
		return ce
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
				if Inventory.count_matching(String(iid)) > 0:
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


## 동시 진행 한도와 소문 설정(00 시트 quest_limits)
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


## 주인공이 갖춰야 하는 시작 조건(신분·지식·앞 의뢰·보물). 동시 진행 한도는 뺀다 — 소문을 들려줄지 정할 때도 이것만 본다
static func condition_reason(q: Dictionary) -> String:
	var av_err := ConditionEval.check(q.get("avail", {}), {"skip_location": true})
	if av_err != "":
		return av_err
	var ur_lock := unlock_req_reason(q)
	if ur_lock != "":
		return ur_lock
	if GameState.rank < int(q.get("min_rank", 1)):
		return "신분 %d단계 필요" % int(q.get("min_rank", 1))
	return ""


## 수락 잠금 사유(빈 문자열 = 수락 가능). 승급 퀘스트는 신분·동행·지식·시작 장소까지 검사
static func lock_reason(q: Dictionary) -> String:
	if String(q.get("type", "")) == "companion" and q.get("reward", {}).has("companion"):
		var xb := CompanionSystem.exclusive_block(String(q["reward"]["companion"]))
		if xb != "":
			return xb
		for other in DataDB.get_row(String(q["reward"]["companion"])).get("exclusive_with", []):
			if GameState.active_quests.has("q_" + String(other)):  # 같은 일을 맡는 두 사람을 한꺼번에 찾아 나설 수 없다
				return "%s을(를) 찾아 나선 의뢰가 먼저다" % DataDB.display_name(String(other))
	if q.has("companion"):
		return CompanionSystem.promotion_lock(String(q["companion"]), q)
	if q.has("bond_companion"):
		return CompanionSystem.bond_quest_lock(String(q["bond_companion"]), q)
	var cond := condition_reason(q)
	if cond != "":
		return cond
	var qtype := String(q.get("type", ""))
	if not is_limit_exempt(qtype) and not GameState.active_quests.has(q.get("id", "")):
		var qreg := String(q.get("avail", {}).get("region", ""))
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
	var entry := {"name": q["name"], "tier": int(q["tier"]), "type": q["type"], "route": q["route"].duplicate(), "index": 0, "reward": q["reward"], "hero_bias": hero_bias_of(q)}
	if q.has("hidden_boss") and typeof(q["hidden_boss"]) == TYPE_DICTIONARY and not Dictionary(q["hidden_boss"]).is_empty():
		entry["hidden_boss"] = Dictionary(q["hidden_boss"]).duplicate(true)
	if q.has("step_minigame") and typeof(q["step_minigame"]) == TYPE_DICTIONARY and not Dictionary(q["step_minigame"]).is_empty():
		entry["step_minigame"] = Dictionary(q["step_minigame"]).duplicate(true)
	gs.active_quests[q["id"]] = entry
	if gs.tracked_quest_id == "" or not gs.active_quests.has(gs.tracked_quest_id):
		gs.tracked_quest_id = String(q["id"])
	gs.note("퀘스트 수락: %s — 동선 %s" % [q["name"], describe(q["route"])])
	if IntroView.QUEST_CLIPS.has(String(q["id"])):  # 세시풍속 영상(처음 한 번)
		var sclip: String = IntroView.QUEST_CLIPS[String(q["id"])]
		gs.cutscene_requested.emit([sclip], sclip)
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
	TradeSystem.mark_trade_hub_visited(node_id)
	var gs := GameState
	var finished := []
	for qid in gs.active_quests.keys():
		var q: Dictionary = gs.active_quests[qid]
		if q.get("ready", false):
			continue
		var route: Array = q.get("route", [])
		if route.is_empty():
			continue
		var advanced := false
		for _hop in 3:
			var idx := int(q.get("index", 0))
			if idx >= route.size():
				break
			var target := String(route[idx])
			if target != node_id and DataDB.node_of(target) != node_id:
				break
			advanced = true
			DialogueSystem.play_quest(String(qid), "step", idx)
			var sm: Dictionary = q.get("step_minigame", {})
			if not sm.is_empty() and int(sm.get("step_index", -1)) == idx:
				gs.flags["pending_mg:" + String(qid)] = sm.duplicate(true)
				gs.note("【현장 솜씨 겨루기】 %s — 거점 목록에서 도전할 수 있습니다." % String(sm.get("label", "겨루기")))
			q["index"] = idx + 1
		if not advanced:
			continue
		if int(q["index"]) >= route.size():
			finished.append(qid)
		else:
			gs.note("[%s] %d/%d — 다음: %s" % [q["name"], q["index"], route.size(), DataDB.display_name(String(route[q["index"]]))])
			_reveal_target(String(qid))
	for qid in finished:
		_complete(qid)
	return finished


## 다음 목표가 숨은 곳이면 어디쯤인지 글로 알려 준다. 지도에는 찍지 않고, 그 부근으로 걸어가면 눈에 띈다
static func _reveal_target(qid: String) -> void:
	var gs := GameState
	var nid := DataDB.node_of(current_target(qid))
	if HiddenSystem.is_off_map(nid):
		HiddenSystem.lead(nid, 2)
		gs.note("[단서] %s — %s. 그 부근으로 걸어가 찾아보자." % [DataDB.display_name(nid), HiddenSystem.clue_text(nid)])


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


static func _repick_tracked_quest() -> void:
	var gs := GameState
	if gs.tracked_quest_id != "" and gs.active_quests.has(gs.tracked_quest_id):
		return
	gs.tracked_quest_id = ""
	for k in gs.active_quests.keys():
		if String(gs.active_quests[k].get("type", "")) == "hero_mandatory":
			gs.tracked_quest_id = String(k)
			return
	if not gs.active_quests.is_empty():
		gs.tracked_quest_id = String(gs.active_quests.keys()[0])


static func set_tracked_quest(qid: String) -> void:
	var gs := GameState
	if qid == "" or gs.active_quests.has(qid):
		gs.tracked_quest_id = qid
		gs.stats_changed.emit()


static func hero_bias_of(q: Dictionary) -> String:
	var b := String(q.get("hero_bias", ""))
	if b != "":
		return b
	var qtype := String(q.get("type", ""))
	if qtype in ["trade_story", "trade_comedy", "trade", "recipe", "recipe_comedy"]:
		return "cls_merchant"
	if qtype in ["lore", "lore_comedy", "exploration", "yasa", "intangible_art", "gwana_doc"]:
		return "cls_eosa"
	if qtype in ["folktale", "folktale_comedy", "folktale_warm", "folktale_homage", "daily_custom", "idiom_quest", "bounty"]:
		return "cls_dosa"
	return "cls_eosa"


static func is_hero_recommended(q: Dictionary) -> bool:
	return hero_bias_of(q) == GameState.class_id


static func complete_external(qid: String) -> void:
	var gs := GameState
	if not gs.active_quests.has(qid):
		return
	var q: Dictionary = gs.active_quests[qid]
	gs.active_quests.erase(qid)
	if gs.tracked_quest_id == qid:
		_repick_tracked_quest()
	gs.completed_quests.append(qid)
	DialogueSystem.play_quest(String(qid), "outro")
	var bias_mult := 1.0 + (float(quest_limits().get("hero_bias_bonus", 0.15)) if is_hero_recommended(q) else 0.0)
	grant(q["reward"], int(q["tier"]), String(q["type"]), DataDB.region_of_node(String(q["route"][-1])), bias_mult)
	gs.note("퀘스트 완료: %s" % q["name"])
	if String(q.get("board_group", "")) == "gwana" or String(q["type"]) in ["gwana_doc", "bounty"]:
		CallingSystem.on_gwana_work(int(q["tier"]))
	EventSystem.check_true_ending()


static func fail_quest(qid: String, from_battle: bool = false) -> void:
	var gs := GameState
	var q: Dictionary = gs.active_quests.get(qid, {})
	if q.is_empty():
		return
	var prog := int(q.get("index", 0))
	gs.active_quests.erase(qid)
	gs.flags.erase("pending_mg:" + qid)  # 포기 시 대기 중 현장 겨루기 정리(무한 파밍 차단)
	if gs.tracked_quest_id == qid:
		_repick_tracked_quest()
	var cons := String(q["reward"].get("fail_consolation", ""))
	if cons != "" and (prog >= 1 or from_battle) and not (cons in gs.mojak_unlocked):
		gs.mojak_unlocked.append(cons)
		gs.note("퀘스트 포기… 패자부활: %s 단조법 해금" % DataDB.display_name(cons))
	else:
		gs.note("퀘스트 포기 — 처음부터 다시 시작할 수 있습니다.")
	gs.stats_changed.emit()


static func grant(reward: Dictionary, tier: int, qtype: String, region: String = "", reward_mult: float = 1.0) -> void:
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
		if not SeaSystem.is_boat(String(reward["mount"])):
			gs.equip(String(reward["mount"]), "mount")
	if reward.has("companion"):
		gs.recruit(String(reward["companion"]))
	if reward.has("companion_tier"):
		CompanionSystem.promote(String(reward["companion_tier"]["id"]), int(reward["companion_tier"]["tier"]))
	if reward.has("heritage_unlock"):
		# unlock_notice: 동선 끝 유산과 실제 잠금이 풀리는 유산(lore_gate)이 다를 때 안내에 보일 유산
		var shown := String(reward.get("unlock_notice", reward["heritage_unlock"]))
		gs.note("【전설 해금】 %s — 이제 답사할 수 있습니다." % DataDB.display_name(shown))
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
	if reward.has("reveal_hidden_region") and String(reward["reveal_hidden_region"]) != "":
		HiddenSystem.reveal_region_hidden(String(reward["reveal_hidden_region"]), String(reward.get("reveal_hidden_node", "")), "탐험 단서:")
	if reward.has("title") and String(reward["title"]) != "":
		var tt := String(reward["title"])
		gs.flags["title:" + tt] = true
		gs.flags["hero_title"] = tt
		gs.note("칭호 획득: 【%s】" % tt)
	var rep := int(round(float(Balance.quest_reward(tier, qtype, "rep")) * reward_mult))
	var mon := int(round(float(Balance.quest_reward(tier, qtype, "money") + int(reward.get("money", 0))) * reward_mult))
	if reward_mult > 1.01 and (rep > 0 or mon > 0):
		gs.note("★ 주인공 성향 의뢰 보너스 (+%d%%)" % int(round((reward_mult - 1.0) * 100.0)))
	if rep > 0:
		gs.note("명성 +%d" % gs.add_reputation(rep, region, qtype in ["gwana_doc", "bounty"]))
	if mon > 0:
		gs.add_money(mon)
		gs.note("엽전 +%d냥" % mon)


## 현재 대기 중인 현장 세시/탐험 솜씨 겨루기 목록 반환
static func pending_minigames() -> Array:
	var gs := GameState
	var out := []
	for k in gs.flags.keys():
		var ks := String(k)
		if ks.begins_with("pending_mg:"):
			var sm = gs.flags[k]
			if typeof(sm) == TYPE_DICTIONARY and String(sm.get("minigame", "")) != "":
				out.append({"qid": ks.substr(11), "mg": String(sm["minigame"]), "label": String(sm.get("label", "현장 겨루기")),
					"bonus_money": int(sm.get("bonus_money", 80)), "bonus_xp_key": String(sm.get("bonus_xp_key", "sa"))})
	return out


static func claim_step_minigame(qid: String, ok: bool) -> void:
	var gs := GameState
	var fk := "pending_mg:" + qid
	var sm: Dictionary = gs.flags.get(fk, {}) if typeof(gs.flags.get(fk, null)) == TYPE_DICTIONARY else {}
	if ok:
		gs.flags.erase(fk)
		var mon := int(sm.get("bonus_money", 80))
		var xk := String(sm.get("bonus_xp_key", "sa"))
		gs.add_money(mon)
		gs.add_knowledge_xp(xk, 25)
		gs.note("【현장 솜씨 겨루기 성공】 %s — 엽전 +%d냥 · 지식 +25" % [String(sm.get("label", "겨루기")), mon])
	else:
		gs.note("【현장 솜씨 겨루기】 다음 기회에 다시 겨뤄 볼 수 있습니다.")
	gs.stats_changed.emit()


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
		if gs.companions.has(String(c["id"])):
			continue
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
				"trigger_node": String(pq.get("trigger_node", "")),
				"requires": (pq.get("requires", {}) as Dictionary).duplicate(true),
				"req_bond": int(pq.get("req_bond", 0)),
				"reward": {"companion_tier": {"id": String(cid), "tier": int(pq["tier"])}}})
		var cs := String(cid)
		if (cs in gs.party) and not CompanionSystem.is_awakened(cs) and CompanionSystem.bond_of(cs) >= 50:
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
	if av.has("not_has") and Inventory.count_matching(String(av["not_has"])) > 0:
		return false
	if av.has("heritage_unvisited") and gs.heritage_state.has(String(av["heritage_unvisited"])):
		return false
	if av.has("heritage_resolved") and not gs.heritage_state.has(String(av["heritage_resolved"])):
		return false  # 아직 답사하지 않은 유산의 비전은 목록에 띄우지 않음(유산 답사가 첫 번째 길)
	if bool(av.get("rumor_required", false)) and not gs.unlocked_quests.has(String(q["id"])):
		return false
	return true


## 한 번에 품을 수 있는 소문 수. 신분이 오를수록 는다
static func max_rumor_active() -> int:
	var slots: Array = quest_limits().get("rumor_slots_by_rank", [3])
	return int(slots[clampi(GameState.rank, 1, slots.size()) - 1])


static func _is_rumor_dead(sq: Dictionary) -> bool:
	var gs := GameState
	var av: Dictionary = sq.get("avail", {})
	if av.has("heritage_unvisited") and gs.heritage_state.has(String(av["heritage_unvisited"])):
		return true
	if av.has("heritage_resolved"):
		var hr := String(av["heritage_resolved"])
		if gs.heritage_state.has(hr) and String(gs.heritage_state.get(hr, "")) == "use":
			return true
	return false


## 들었지만 아직 끝내지 않은 소문 의뢰(전국). 소문 자리를 차지하는 것과 같다
static func open_rumors() -> Array:
	var gs := GameState
	var out := []
	for sq in DataDB.story_quests():
		var qid := String(sq["id"])
		if not bool(sq.get("avail", {}).get("rumor_required", false)) or not gs.unlocked_quests.has(qid):
			continue
		if qid in gs.completed_quests or _is_rumor_dead(sq):
			continue
		out.append(sq)
	return out


static func active_rumor_count() -> int:
	return open_rumors().size()


## 듣기만 하고 아직 맡지 않은 소문(전국) — 장부·저널에서 내려놓을 수 있다
static func heard_rumors() -> Array:
	return open_rumors().filter(func(q): return not GameState.active_quests.has(String(q["id"])))


## 들은 소문 내려놓기: 자리를 비운다. 며칠 뒤 다시 들을 수 있다. 맡은 의뢰는 먼저 포기해야 한다
static func drop_rumor(qid: String) -> bool:
	for q in heard_rumors():
		if String(q["id"]) != qid:
			continue
		GameState.unlocked_quests.erase(qid)
		GameState.flags["rumor_drop_" + qid] = GameState.day()
		GameState.note("소문을 내려놓았습니다: %s (소문 %d/%d)" % [String(q["name"]), active_rumor_count(), max_rumor_active()])
		GameState.stats_changed.emit()
		return true
	return false


static func _just_dropped(qid: String) -> bool:
	var key := "rumor_drop_" + qid
	return GameState.flags.has(key) and GameState.day() - int(GameState.flags[key]) < int(quest_limits().get("rumor_drop_days", 10))


static var _next_quests: Dictionary = {}  ## 앞 의뢰 id → 뒤에 이어지는 의뢰들


## 연계 의뢰의 마지막 편 등급(여러 갈래면 가장 높은 것). 혼자인 의뢰는 자기 등급
static func chain_end_tier(q: Dictionary, seen: Array = []) -> int:
	if _next_quests.is_empty():
		for sq in DataDB.story_quests():
			var prev := String(sq.get("avail", {}).get("prereq_quest", ""))
			if prev != "":
				_next_quests[prev] = _next_quests.get(prev, []) + [sq]
	var id := String(q.get("id", ""))
	var best := 0
	for nx in _next_quests.get(id, []):
		if not (String(nx["id"]) in seen):
			best = maxi(best, chain_end_tier(nx, seen + [id]))
	return best if best > 0 else int(q.get("tier", 1))


## 신분별 소문 가중치. 연계 의뢰는 마지막 편의 등급으로 잰다
static func rumor_weight(q: Dictionary) -> float:
	var row: Array = quest_limits().get("rumor_tier_weight", {}).get(str(GameState.rank), [])
	return float(row[clampi(chain_end_tier(q), 1, row.size()) - 1]) if not row.is_empty() else 1.0


## 주막·관아·장터 의뢰 게시판 선별 목록 (3~5건 · 주인공 성향 우선 정렬)
## 시작 장소에서 직접 제안받는 퀘스트 종류(게시판에는 올리지 않는다)
const PLACE_OFFER_TYPES := ["companion"]


## 지금 거점이 시작 장소인 제안 퀘스트(동료 영입). 맡을 수 있는 것만
static func place_offers() -> Array:
	var out := []
	for q in available_quests():
		if String(q.get("type", "")) not in PLACE_OFFER_TYPES:
			continue
		var qid := String(q.get("id", ""))
		if GameState.active_quests.has(qid) or qid in GameState.completed_quests:
			continue
		var qr: Array = q.get("route", [])
		if qr.is_empty() or String(qr[0]) != GameState.current_node:
			continue
		out.append(q)
	return out


## 수락·거절을 묻는 장면 (시작 장소의 인물이 청한다)
static func offer_scene(q: Dictionary) -> Dictionary:
	var node := GameState.current_node
	var who := DialogueSystem.npc_for(node)
	var summ := String(q.get("summary", DataDB.get_row(String(q.get("id", ""))).get("summary", "")))
	var lines := [{"who": who, "text": "%s%s" % [String(q.get("name", "")), (" — " + summ) if summ != "" else ""]},
		{"who": who, "text": "동선: %s\n이 일을 맡아 주시겠소?" % describe(q["route"])}]
	return {"bg": node, "lines": lines, "cast": ["hero", who], "title": String(q.get("name", "")), "key": "qoffer:%s" % String(q.get("id", "")),
		"choices": [{"id": "accept", "text": "맡는다"}, {"id": "decline", "text": "지금은 사양한다"}]}


## 이 의뢰가 붙는 게시판 이름(갈래가 없으면 어느 게시판이든)
static func board_name(q: Dictionary) -> String:
	return String({"jumak": "주막", "gwana": "관아", "market": "장터"}.get(String(q.get("board_group", "")), "주막·관아·장터"))


static func board_quests(node_id: String, fac: String = "") -> Array:
	var gs := GameState
	var reg := DataDB.region_of_node(node_id)
	var pool := []
	for q in available_quests():
		var qid := String(q.get("id", ""))
		if String(q.get("type", "")) in PLACE_OFFER_TYPES:
			continue
		if gs.active_quests.has(qid) or (qid in gs.completed_quests):
			continue
		if int(q.get("min_rank", 1)) > gs.rank + 1:
			continue
		if lock_reason(q) != "":
			continue
		var bg := String(q.get("board_group", ""))
		if fac != "" and bg != "" and bg != fac and not (fac == "market5" and bg == "market"):
			continue
		var qr: Array = q.get("route", [])
		var qreg := String(q.get("avail", {}).get("region", DataDB.region_of_node(String(qr[0])) if not qr.is_empty() else ""))
		if qreg == reg or String(q.get("type", "")) in ["daily_custom", "recipe", "recipe_comedy", "trade_story", "trade_comedy"]:
			pool.append(q)
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra := 1 if is_hero_recommended(a) else 0
		var rb := 1 if is_hero_recommended(b) else 0
		if ra != rb:
			return ra > rb
		var ta := int(a.get("tier", 1))
		var tb := int(b.get("tier", 1))
		if ta != tb:
			return ta < tb
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	# 들은 소문은 여기서만 맡을 수 있으므로 다섯 건 제한에 밀리지 않게 언제나 맨 위에 붙인다
	var heard := pool.filter(func(q): return bool(q.get("avail", {}).get("rumor_required", false)))
	var rest := pool.filter(func(q): return not bool(q.get("avail", {}).get("rumor_required", false)))
	return heard + rest.slice(0, 5)


## 주막 소문 듣기 / 필드 탐색으로 현재 권역 소문 필요(rumor_required) 퀘스트 1건 영구 해금
static func try_rumor_quest(source: String = "inn") -> String:
	var gs := GameState
	var cur_r := active_rumor_count()
	var max_r := max_rumor_active()
	if cur_r >= max_r:
		gs.note("미결 소문 의뢰가 %d/%d건입니다. 의뢰를 마치거나, 저널의 '들은 소문'에서 하나를 내려놓으면 새 풍문을 들을 수 있습니다." % [cur_r, max_r])
		return ""
	var pool := []
	var missing := ""  # 이 신분에 들을 만한 소문인데 모자란 것
	for sq in DataDB.story_quests():
		var qid := String(sq["id"])
		var av: Dictionary = sq.get("avail", {})
		if not bool(av.get("rumor_required", false)):
			continue
		if gs.unlocked_quests.has(qid) or gs.active_quests.has(qid) or (qid in gs.completed_quests):
			continue
		if av.has("region") and String(av["region"]) != gs.current_region:
			continue
		if _is_rumor_dead(sq) or _just_dropped(qid):
			continue
		var cond := condition_reason(sq)  # 시작 조건을 다 갖춘 소문만 들려준다(시작도 못 하면서 소문 자리만 차지하지 않게)
		if cond != "":
			if missing == "" and av.has("min_knowledge") and int(sq.get("min_rank", 1)) <= gs.rank and ConditionEval.check({"min_knowledge": av["min_knowledge"]}) == cond:
				missing = cond
			continue
		pool.append(sq)
	if pool.is_empty():
		if missing != "" and source == "inn":
			gs.note("이 고장에는 아직 알아듣기 어려운 소문이 남았습니다 (%s)" % missing)
		return ""
	var lim := quest_limits()
	var base := float(lim.get("rumor_chance_inn", 0.65)) if source == "inn" else float(lim.get("rumor_chance_field", 0.35))
	var pk := gs.party_knowledge()
	var k_lv := maxi(int(pk.get("sa", 0)), int(pk.get("sang", 0)))
	var chance := minf(0.95, base + float(lim.get("rumor_per_knowledge", 0.05)) * float(k_lv))
	if gs.rng.randf() >= chance:
		return ""
	var weights := PackedFloat32Array(pool.map(func(q): return rumor_weight(q)))
	var picked: Dictionary = pool[gs.rng.rand_weighted(weights)]
	var pid := String(picked["id"])
	gs.unlock_quest(pid)
	var start_nm := DataDB.display_name(String(picked["route"][0])) if not picked.get("route", []).is_empty() else "이 권역"
	gs.note("【소문 해금】 '%s' 의뢰 단서를 들었습니다! (%s 출발 · 장부에서 확인)" % [String(picked["name"]), start_nm])
	return pid
