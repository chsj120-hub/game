class_name EventSystem
extends RefCounted
## 20 시트: 역사·설화 이벤트 + 클래스 메인 시나리오. 단계(stage) 노드를 동선 큐로 진행.
## 완전판 9장 Fail-safe: 기한(30일) 경과 시 관군 급파로 자동 정상화(명성 감점 없음), 봉쇄 시 무료 우회로 개방, 포고문으로 도감 등록 보장.

static func _fs() -> Dictionary:
	return DataDB.overview.get("failsafe", {})


## 이벤트 정의를 {id, name, tier, stages, ...} 로 통일 (메인 시나리오는 현재 챕터)
static func definition(eid: String) -> Dictionary:
	var e := DataDB.get_row(eid)
	if e.is_empty():
		return {}
	if String(e.get("type", "")) == "main":
		var st: Dictionary = GameState.events_state.get(eid, {})
		var chi := int(st.get("chapter", 0))
		var chs: Array = e.get("chapters", [])
		if chi >= chs.size():
			return {}
		var ch: Dictionary = chs[chi]
		return {"id": eid, "name": "%s %d장" % [e["name"], int(ch["chapter"])], "tier": int(ch["tier"]), "stages": ch["stages"],
			"lore": e.get("lore", "창작"), "type": "main", "deadline_days": 0, "codex": "", "min_rank": int(ch["tier"]),
			"final": chi == chs.size() - 1}
	return e


static func state(eid: String) -> Dictionary:
	return GameState.events_state.get(eid, {})


static func is_active(eid: String) -> bool:
	return String(state(eid).get("status", "")) == "active"


static func blocked_nodes() -> Array:
	var out := []
	for eid in GameState.events_state.keys():
		if is_active(eid):
			var b: Dictionary = DataDB.get_row(eid).get("blockade", {})
			if b.has("node"):
				out.append(String(b["node"]))
	return out


## 해마다 되풀이되는 세시 이야기(yearly)는 마친 뒤 반년이 지나면 같은 절기에 다시 나온다
static func _yearly_again(e: Dictionary, st: Dictionary) -> bool:
	return bool(e.get("yearly", false)) and String(st.get("status", "")) in ["done", "resolved_by_court"] and GameState.day() - int(st.get("done_day", GameState.day())) > 180


## 트리거 확인 (권역 진입·절기·시간·신분·클래스)
static func check_triggers() -> void:
	if DemoMode.on():
		DemoMode.check_events()
		return
	var gs := GameState
	for e in DataDB.events():
		var eid := String(e["id"])
		if gs.events_state.has(eid) and not _yearly_again(e, gs.events_state[eid]):
			continue
		var t: Dictionary = e.get("trigger", {})
		if ConditionEval.check(t) != "":
			continue
		if offer_mode(eid):
			offer(eid)  # 바로 시작하지 않고 첫 장소에서 수락·거절을 묻는다
		else:
			start(eid)
	for m in DataDB.main_scenarios():  # 시나리오 시작이면 그 시나리오 메인만, 아니면 클래스 기본 메인
		var sc := String(m.get("scenario", ""))
		var hero_sc := NewGameSetup.hero_scenario(gs.class_id)  # 직업만 주고 시작한 경우에도 그 직업의 주인공 메인이 열린다
		var mine := sc == gs.scenario_id if gs.scenario_id != "" else (String(m.get("class", "")) == gs.class_id and (sc == "" or sc == hero_sc))
		if mine and not gs.events_state.has(m["id"]):
			start(String(m["id"]))


## 다음 장소가 숨은 곳이면 어디쯤인지 들은 것으로 친다(지도에는 찍지 않고 글로만 알려 준다)
static func _sight_stage_node(eid: String) -> void:
	HiddenSystem.lead(String(current_stage(eid).get("node", "")), 2)


## 메인 시나리오·영웅 필수는 바로 시작하고, 그 밖의 이벤트는 수락·거절을 묻는다
static func offer_mode(eid: String) -> bool:
	var e := DataDB.get_row(eid)
	return String(e.get("type", "")) != "main" and not bool(e.get("auto_start", false))


static func is_offered(eid: String) -> bool:
	return String(state(eid).get("status", "")) in ["offered", "declined"]


static func offer_node(eid: String) -> String:
	var stages: Array = definition(eid).get("stages", [])
	return String(stages[0].get("node", "")) if not stages.is_empty() else ""


static func offer(eid: String) -> void:
	var gs := GameState
	var d := definition(eid)
	if d.is_empty():
		return
	gs.events_state[eid] = {"status": "offered", "offered": gs.day()}
	HiddenSystem.lead(offer_node(eid), 2)  # 첫 장소가 숨은 곳이면 길부터 알려 주어야 제안을 들으러 갈 수 있다
	gs.note("【새 이야기】 %s [%s] — %s에서 들어 볼 수 있습니다 (수락·거절은 마음대로)" % [d["name"], brief(eid), HiddenSystem.place_text(offer_node(eid))])
	gs.stats_changed.emit()


## 이야기에 싸움이 끼어 있는가
static func has_battle(eid: String) -> bool:
	for s in definition(eid).get("stages", []):
		if String(s.get("action", "")) in ["battle", "instance"]:
			return true
	return false


static func advised_rank(eid: String) -> int:
	var d := definition(eid)  # advised_rank: 싸움이 등급보다 버거운 이야기에 따로 적어 둔 권장 신분
	return clampi(maxi(int(d.get("advised_rank", d.get("tier", 1))), int(d.get("min_rank", 1))), 1, 5)


## 맡기 전에 알려 줄 한 줄: "2등급 · 싸움 있음 · 권장 신분 2단계" (싸움이 없으면 권장 신분을 붙이지 않는다)
static func brief(eid: String) -> String:
	var out := "%d등급" % int(definition(eid).get("tier", 1))
	return out + " · 싸움 있음 · 권장 신분 %d단계" % advised_rank(eid) if has_battle(eid) else out + " · 싸움 없음"


## 지금 신분으로 버거운 싸움이면 경고, 아니면 ""
static func brief_warning(eid: String) -> String:
	if not has_battle(eid) or GameState.rank >= advised_rank(eid):
		return ""
	return "지금 신분(%d단계)으로는 버거운 싸움이 있습니다. 동료와 약을 갖추거나 나중에 다시 들어도 됩니다." % GameState.rank


static func accept(eid: String) -> void:
	if is_offered(eid):
		start(eid)


static func decline(eid: String) -> void:
	var gs := GameState
	if is_offered(eid):
		gs.events_state[eid]["status"] = "declined"
		gs.note("【%s】 지금은 사양했습니다 — %s에서 다시 들을 수 있습니다." % [definition(eid).get("name", eid), DataDB.display_name(offer_node(eid))])
		gs.stats_changed.emit()


## 수락·거절을 묻는 장면 (첫 단계 장소의 이야기꾼이 청한다)
static func offer_scene(eid: String) -> Dictionary:
	var d := definition(eid)
	var s0: Dictionary = (d.get("stages", []) as Array)[0] if not (d.get("stages", []) as Array).is_empty() else {}
	var node := String(s0.get("node", GameState.current_node))
	var who := String(s0.get("who", DialogueSystem.npc_for(node)))
	var lines := [{"who": who, "text": "%s — %s" % [d.get("name", ""), String(s0.get("text", ""))]},
		{"who": "narration", "text": ("【%s】 %s" % [brief(eid), brief_warning(eid)]).strip_edges()},
		{"who": who, "text": "이 일을 맡아 주시겠소?"}]
	return {"bg": node, "lines": lines, "cast": ["hero", who], "title": String(d.get("name", "")), "key": "offer:%s" % eid,
		"choices": [{"id": "accept", "text": "맡는다"}, {"id": "decline", "text": "지금은 사양한다"}]}


static func start(eid: String) -> void:
	var gs := GameState
	var d := definition(eid)
	if d.is_empty():
		return
	var st: Dictionary = gs.events_state.get(eid, {})
	st["status"] = "active"
	st["stage"] = 0
	st["started"] = gs.day()
	st["money_mult"] = 1.0
	gs.events_state[eid] = st
	_sight_stage_node(eid)
	var b: Dictionary = DataDB.get_row(eid).get("blockade", {})
	if b.has("detour"):
		var dt: Dictionary = b["detour"]
		DataDB.add_runtime_link(String(dt["a"]), String(dt["b"]), {"li": 0.0, "terrain": "water", "kind": "ferry", "fare": int(dt.get("fare", 0)), "days": int(dt.get("days", 1)), "wind": false})
		gs.note("[봉쇄] %s 통행 금지 — %s" % [DataDB.display_name(String(b["node"])), dt.get("text", "우회로 개방")])
	gs.note("【%s】 시작 — %s" % [d["name"], stage_text(eid)])
	gs.stats_changed.emit()


static func current_stage(eid: String) -> Dictionary:
	var d := definition(eid)
	var i := int(state(eid).get("stage", 0))
	var stages: Array = d.get("stages", [])
	return stages[i] if i < stages.size() else {}


## 싸움 단계의 적 편성. waves_if [{req, waves}] 가운데 조건이 맞는 첫 편성을 쓰고, 없으면 waves
static func stage_waves(s: Dictionary) -> Array:
	for w in s.get("waves_if", []):
		if DialogueSystem.check_req(w.get("req", {})) == "":
			return w["waves"]
	return s["waves"]


static func stage_text(eid: String) -> String:
	var s := current_stage(eid)
	if s.is_empty():
		return ""
	return "%s — %s" % [HiddenSystem.place_text(String(s["node"])), s.get("text", "")]


static func on_node(node_id: String) -> void:
	LandmarkSystem.check_auto_unlocks_here()
	check_triggers()
	for eid in GameState.events_state.keys():
		if is_active(eid) and String(current_stage(eid).get("node", "")) == node_id:
			GameState.note(("【%s】 이곳에 들어가면 이야기가 이어집니다." if StoryFlow.is_story(eid) else "【%s】 이 장소에서 이야기가 진행됩니다 — [≡ 메뉴 → 이벤트]") % definition(eid).get("name", eid))


## 현재 노드에서 진행 가능한 단계 목록 [{eid, stage}]
## 메인 시나리오 N장은 신분 Rank N 이상 (00_overview.rank.ending)
static func rank_block(eid: String) -> String:
	var need := int(definition(eid).get("min_rank", 0))
	return "" if GameState.rank >= need else "신분 %d단계 필요(관아 승급 심사)" % need


## 하던 이야기를 앞에, 새로 맡을 이야기를 뒤에 놓는다
static func actionable_here() -> Array:
	var out := []
	var offers := []
	for eid in GameState.events_state.keys():
		if is_active(eid) and String(current_stage(eid).get("node", "")) == GameState.current_node:
			out.append({"eid": eid, "stage": current_stage(eid), "block": rank_block(eid)})
		elif is_offered(eid) and offer_node(eid) == GameState.current_node:
			var who: String = _first_who(eid)
			var nm: String = who.split(":")[-1] if who != "" else ""
			offers.append({"eid": eid, "stage": {"who": who, "text": ("%s에게 말을 걸어 새 이야기를 시작한다" % nm) if nm != "" else "말을 걸어 새 이야기를 시작한다"}, "block": rank_block(eid), "offer": true})
	return out + offers


## 이벤트 첫 단계의 말하는 사람(npc:역할:이름). 없으면 ""
static func _first_who(eid: String) -> String:
	for st in definition(eid).get("stages", []):  # definition() 은 메인도 지금 장의 stages 로 펴 준다
		var w := String(st.get("who", "")).get_slice("@", 0)
		if w.begins_with("npc:"):
			return w
	return ""


## 단계 해결. result: {"ok": bool, "choice": id}
static func resolve_stage(eid: String, result: Dictionary) -> void:
	var gs := GameState
	if not result.get("ok", false):
		gs.note("【%s】 실패 — 다시 도전할 수 있습니다(기한 내)." % definition(eid).get("name", eid))
		return
	var s := current_stage(eid)
	if s.has("choices") and result.has("choice"):
		for c in s["choices"]:
			if c["id"] == result["choice"]:
				if DialogueSystem.choice_block(c) != "":
					gs.note("그 선택지는 조건이 맞지 않습니다.")
					return
				gs.flags["choice:%s:%d" % [eid, int(gs.events_state[eid].get("stage", 0))]] = String(c["id"])
				var got := DialogueSystem.apply_effects(c.get("effects", {}))  # 지식·엽전·물품·플래그·명성 (24_story 와 같은 효과 키)
				gs.events_state[eid]["money_mult"] = float(got.get("money_mult", 1.0))
	if s.has("effects"):
		var sgot := DialogueSystem.apply_effects(s.get("effects", {}))
		if sgot.has("money_mult"):
			gs.events_state[eid]["money_mult"] = float(sgot["money_mult"])
	for b in s.get("effects_if", []):  # [{req, effects}] 앞에서 고른 선택이 뒤늦게 돌아오는 보답
		if DialogueSystem.check_req(b.get("req", {})) == "":
			DialogueSystem.apply_effects(b.get("effects", {}))
	gs.events_state[eid]["stage"] = int(gs.events_state[eid]["stage"]) + 1
	gs.bump("event_stage")
	if current_stage(eid).is_empty():
		complete(eid)
	else:
		_sight_stage_node(eid)
		gs.note("【%s】 다음: %s" % [definition(eid).get("name", eid), stage_text(eid)])
	gs.stats_changed.emit()


## 끝난 이야기에서 고른 답의 뒷이야기 한 줄. 단계 later {who, nodes[], days} + 선택지 later "대사".
## 이야기를 마치고 days 일이 지난 뒤 그곳(nodes)에 들어서면 한 번만 나온다. 기한이 지나 고르지 못한 이야기는 나오지 않는다.
## 다른 대화가 기다리거나 이곳에서 할 이야기가 있으면 본 것으로 치지 않고 다음에 들를 때로 미룬다. 띄웠으면 true
static func play_later() -> bool:
	var gs := GameState
	if TutorialSystem.quiet_roads() or not gs.dialogue_queue.is_empty() or actionable_here().any(func(a): return not a.get("offer", false)):
		return false
	for eid in gs.events_state.keys():
		var st: Dictionary = gs.events_state[eid]
		if String(st.get("status", "")) != "done" or not st.has("done_day") or gs.banter_seen.has("later:" + String(eid)):
			continue
		var stages: Array = DataDB.get_row(String(eid)).get("stages", [])
		for i in stages.size():
			var lt: Dictionary = stages[i].get("later", {})
			if lt.is_empty() or not (gs.current_node in lt.get("nodes", [])) or gs.day() - int(st["done_day"]) < int(lt.get("days", 7)):
				continue
			var picked := String(gs.flags.get("choice:%s:%d" % [eid, i], ""))
			for c in stages[i].get("choices", []):
				if String(c["id"]) == picked and c.has("later"):
					gs.banter_seen["later:" + String(eid)] = gs.day()
					gs.request_dialogue({"bg": gs.current_node, "cast": ["hero", lt["who"]], "title": "뒷이야기 · %s" % DataDB.display_name(String(eid)),
						"key": "later:%s" % eid, "lines": [{"who": lt["who"], "text": String(c["later"]), "emotion": "warm"}]})
					return true
	return false


## 기한이 지나 끝난 이야기도 연작의 다음 편은 열려야 한다. 결말이 무엇이든 세워지는 표시(단계 효과, 모든 선택지에 공통인 표시)만 세우고 갈래 표시는 세우지 않는다
static func _grant_chain_flags(d: Dictionary) -> void:
	var out := []
	for s in d.get("stages", []):
		out.append_array(DialogueSystem.as_list(s.get("effects", {}).get("flag", [])))
		var choices: Array = s.get("choices", [])
		if choices.is_empty():
			continue
		var common: Array = DialogueSystem.as_list(choices[0].get("effects", {}).get("flag", [])).duplicate()
		for c in choices:
			var fl: Array = DialogueSystem.as_list(c.get("effects", {}).get("flag", []))
			common = common.filter(func(f): return f in fl)
		out.append_array(common)
	if not out.is_empty():
		DialogueSystem.apply_effects({"flag": out})


## low = true: 기한 안에 마치지 못해 가장 적은 보상(엽전·명성 절반, 물품·지식 보너스 없음)으로 마무리한다(실패해도 이야기와 유산 길은 열린다).
## 맡기만 하고 한 단계도 나아가지 않았으면 엽전도 명성도 없다
static func complete(eid: String, low: bool = false) -> void:
	var gs := GameState
	var d := definition(eid)
	var qtype := "main" if String(d.get("type", "")) == "main" else "event"
	var tier := int(d.get("tier", 1))
	var mm := float(gs.events_state[eid].get("money_mult", 1.0))
	var rm := 1.0
	if low:
		rm = 0.5 if int(gs.events_state[eid].get("stage", 0)) > 0 else 0.0
		mm = rm
		gs.events_state[eid]["low"] = true
		_grant_chain_flags(d)
	var stg: Array = d.get("stages", [])
	var reg := DataDB.region_of_node(String(stg[-1]["node"])) if stg.size() > 0 else gs.current_region
	var rep := gs.add_reputation(int(Balance.quest_reward(tier, qtype, "rep") * rm), reg) if rm > 0.0 else 0
	var mon := int(Balance.quest_reward(tier, qtype, "money") * mm)
	gs.add_money(mon)
	var erw: Dictionary = d.get("reward", {}) if typeof(d.get("reward")) == TYPE_DICTIONARY else {}
	if erw.has("item") and not low:
		gs.add_item(String(erw["item"]))
		gs.note("이벤트 보상 획득: %s" % DataDB.display_name(String(erw["item"])))
	if erw.has("knowledge_xp") and typeof(erw["knowledge_xp"]) == TYPE_DICTIONARY and not low:
		for k in erw["knowledge_xp"].keys():
			gs.add_knowledge_xp(String(k), int(erw["knowledge_xp"][k]))
	gs.codex_add(eid, String(d.get("lore", "역사")))
	gs.note(("【%s】 완료 — 명성 +%d, 엽전 +%d냥" % [d["name"], rep, mon]) if rm > 0.0 else "【%s】 맡기만 하고 손대지 못해 받은 보상이 없습니다" % d["name"])
	for q in DataDB.get_row(eid).get("unlocks", []):
		if not DataDB.get_row(String(q)).is_empty():
			gs.note("새로 들을 수 있는 의뢰: %s" % DataDB.display_name(String(q)))
	if qtype == "main":
		gs.events_state[eid]["chapter"] = int(gs.events_state[eid].get("chapter", 0)) + 1
		HomesteadLife.on_chapter_done(eid, int(gs.events_state[eid]["chapter"]))
		gs.events_state[eid]["stage"] = 0
		gs.events_state[eid]["money_mult"] = 1.0
		if definition(eid).is_empty():
			gs.events_state[eid]["status"] = "done"
			if not gs.ending_seen:
				gs.credits_due = "ending"
			gs.ending_seen = true
			gs.note("【엔딩】 %s 완결 — 삼한팔도 유람기의 한 장이 닫혔습니다. 남은 유산과 도시 발전은 계속 이어서 즐길 수 있습니다." % DataDB.display_name(eid))
			var hcfg := hero_6ch_config()
			if not hcfg.is_empty():
				if not bool(gs.flags.get("ch6_unlocked", false)):
					gs.flags["ch6_unlocked"] = true
					gs.note("【제6장 진엔딩 해금】 %s — 퀘스트 장부에서 6장 목표를 확인하세요!" % String(hcfg["title"]))
				var lnk := String(hcfg.get("linked_scenario", ""))
				if lnk != "" and lnk != eid and not gs.events_state.has(lnk):
					start(lnk)
			check_true_ending()
		else:
			gs.events_state[eid]["started"] = gs.day()
			_sight_stage_node(eid)
			gs.note("다음 장: %s — %s" % [definition(eid)["name"], stage_text(eid)])
	else:
		gs.events_state[eid]["status"] = "done"
		gs.events_state[eid]["done_day"] = gs.day()
		if DataDB.get_row(eid).has("blockade"):
			DataDB.clear_runtime_links()
			rebuild_runtime_links()


const HERO_6CH := {
	"sc_jeju_mandeok": {
		"title": "탐라 거상 김만덕 6장 — 삼남 조운선과 제주 대번영",
		"money": 15000,
		"regions": 5,
		"jeju_dev": 3,
		"quests": ["q_nat_jangbogo_cheonghaejin", "q_nat_silk_cotton_road"],
		"linked_scenario": "ev_main_nation_joun_sea_loop",
	},
	"sc_nation_tongsinsa": {
		"title": "어사 박문수 6장 — 팔도 유산 복원과 평화 사절단",
		"donations": 45,
		"provinces_lv5": 4,
		"knowledge": {"yu": 5, "sa": 5},
		"quests": ["q_nat_1861_peasant_voices", "q_nat_gyujanggak_books"],
		"linked_scenario": "ev_main_nation_tongsinsa",
	},
	"sc_nation_baekdu_halla": {
		"title": "도사 전우치 6장 — 백두·한라 지맥과 6대 보스 토벌",
		"boss_wins": 6,
		"discovered_hidden": 15,
		"t5_gear": 4,
		"quests": ["q_nat_three_battles", "q_nat_five_peaks_shrine"],
		"linked_scenario": "ev_main_nation_baekdu_halla",
	},
}


static func hero_6ch_config() -> Dictionary:
	var sid := GameState.scenario_id
	if HERO_6CH.has(sid):
		return HERO_6CH[sid]
	if sid == "sc_nation_joun_sea_loop" or sid == "sc_uiju_imsangok":
		return HERO_6CH["sc_jeju_mandeok"]
	if sid == "sc_main_eosa":
		return HERO_6CH["sc_nation_tongsinsa"]
	if sid == "sc_main_dosa":
		return HERO_6CH["sc_nation_baekdu_halla"]
	if sid == "":
		match GameState.class_id:
			"cls_merchant":
				return HERO_6CH["sc_jeju_mandeok"]
			"cls_eosa":
				return HERO_6CH["sc_nation_tongsinsa"]
			"cls_dosa":
				return HERO_6CH["sc_nation_baekdu_halla"]
	return {}


static func hero_6ch_status() -> Dictionary:
	var cfg := hero_6ch_config()
	if cfg.is_empty():
		return {}
	var gs := GameState
	var items := []
	var all_ok := gs.ending_seen
	items.append({"label": "5장 본편 완결", "done": gs.ending_seen})
	if cfg.has("money"):
		var ok := gs.money >= int(cfg["money"])
		all_ok = all_ok and ok
		items.append({"label": "자금 %d / %d냥" % [gs.money, int(cfg["money"])], "done": ok})
	if cfg.has("regions"):
		var regs := {}
		for nid in gs.visited_nodes.keys():
			var r := DataDB.region_of_node(String(nid))
			if r != "":
				regs[r] = true
		for nid in gs.price_ledger.keys():
			var r2 := DataDB.region_of_node(String(nid))
			if r2 != "":
				regs[r2] = true
		var ok := regs.size() >= int(cfg["regions"])
		all_ok = all_ok and ok
		items.append({"label": "팔도 권역 교역·답사 %d / %d권역" % [regs.size(), int(cfg["regions"])], "done": ok})
	if cfg.has("jeju_dev"):
		var lv := int(gs.town_dev.get("ND_17_CITY_JEJUMOKJEJUEUPSEONG", 0))
		var ok := lv >= int(cfg["jeju_dev"])
		all_ok = all_ok and ok
		items.append({"label": "제주목 발전 %d / %d단계" % [lv, int(cfg["jeju_dev"])], "done": ok})
	if cfg.has("donations"):
		var don := 0
		for v in gs.heritage_state.values():
			if String(v) == "donate":
				don += 1
		var ok := don >= int(cfg["donations"])
		all_ok = all_ok and ok
		items.append({"label": "국가유산 기증 %d / %d종" % [don, int(cfg["donations"])], "done": ok})
	if cfg.has("provinces_lv5"):
		var cnt := 0
		for p in DataDB.overview.get("provinces", []):
			var pid := String(p.get("id", ""))
			var cap := String(p.get("capital", ""))
			if int(gs.town_dev.get(cap, 0)) >= 5 or int(gs.province_rep.get(pid, 0)) >= Balance.standing_required(p, 5):
				cnt += 1
		var ok := cnt >= int(cfg["provinces_lv5"])
		all_ok = all_ok and ok
		items.append({"label": "도 명성 5단계 달성 %d / %d개 도" % [cnt, int(cfg["provinces_lv5"])], "done": ok})
	if cfg.has("knowledge"):
		var kn: Dictionary = cfg["knowledge"]
		for k in kn.keys():
			var cur := int(gs.knowledge.get(String(k), 0))
			var need := int(kn[k])
			var ok := cur >= need
			all_ok = all_ok and ok
			var kn_names: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("names", {})
			var klabel := String(kn_names.get(String(k), String(k)))
			items.append({"label": "%s 지식 %d / %d" % [klabel, cur, need], "done": ok})
	if cfg.has("boss_wins"):
		var bw := int(gs.counters.get("boss_win", 0))
		var ok := bw >= int(cfg["boss_wins"])
		all_ok = all_ok and ok
		items.append({"label": "보스 토벌 %d / %d회" % [bw, int(cfg["boss_wins"])], "done": ok})
	if cfg.has("discovered_hidden"):
		var dh := gs.discovered.size()
		var ok := dh >= int(cfg["discovered_hidden"])
		all_ok = all_ok and ok
		items.append({"label": "지맥·은닉지 개방 %d / %d곳" % [dh, int(cfg["discovered_hidden"])], "done": ok})
	if cfg.has("t5_gear"):
		var gears := {}
		for gid in gs.inventory.keys():
			var sg := String(gid)
			if int(gs.inventory[gid]) > 0 and DataDB.sheet_of(sg) == "02_equipment.json:items" and int(DataDB.get_row(sg).get("tier", 0)) >= 5:
				gears[DataDB.base_id(sg)] = true  # '종'을 센다: 번호만 다른 같은 장비는 하나
		for gid in gs.equipped.values():
			var sg2 := String(gid)
			if sg2 != "" and DataDB.sheet_of(sg2) == "02_equipment.json:items" and int(DataDB.get_row(sg2).get("tier", 0)) >= 5:
				gears[DataDB.base_id(sg2)] = true
		var ok := gears.size() >= int(cfg["t5_gear"])
		all_ok = all_ok and ok
		items.append({"label": "5등급 전설 장비 %d / %d종" % [gears.size(), int(cfg["t5_gear"])], "done": ok})
	for qid in cfg.get("quests", []):
		var ok := String(qid) in gs.completed_quests
		all_ok = all_ok and ok
		items.append({"label": "필수 전국 퀘스트: %s" % DataDB.display_name(String(qid)), "done": ok})
	var lnk := String(cfg.get("linked_scenario", ""))
	if lnk != "":
		var ok := String(gs.events_state.get(lnk, {}).get("status", "")) == "done"
		all_ok = all_ok and ok
		items.append({"label": "연결 대장정 완주: %s" % DataDB.display_name(lnk), "done": ok})
	return {"title": String(cfg["title"]), "items": items, "completed": all_ok}


static func check_true_ending() -> bool:
	var gs := GameState
	if bool(gs.flags.get("ch6_completed", false)):
		return true
	var st := hero_6ch_status()
	if st.is_empty() or not bool(st.get("completed", false)):
		return false
	gs.flags["ch6_unlocked"] = true
	gs.flags["ch6_completed"] = true
	gs.ending_seen = true
	gs.credits_due = "true"
	var t := String(st["title"])
	gs.flags["title:진엔딩 달성"] = true
	gs.note("【제6장 진엔딩 완결】 %s — 모든 영웅 목표를 완수했습니다! (거점 건물에서 여정을 마감하고 다음 회차로 이어 갈 수 있습니다)" % t)
	gs.stats_changed.emit()
	return true


## 일일: 기한 경과 이벤트 자동 정상화 (Time Decay Fail-safe)
static func daily(d: int) -> void:
	var gs := GameState
	for eid in gs.events_state.keys():
		if not is_active(eid):
			continue
		var dd := definition(eid)
		var dl := int(dd.get("deadline_days", _fs().get("deadline_days", 30)))
		if dl <= 0:
			continue
		if d - int(gs.events_state[eid].get("started", d)) >= dl:
			var fs: Dictionary = dd.get("fail_safe", {})
			if bool(fs.get("low_reward", false)):  # 물품을 못 구하거나 전투에 못 이겨 기한을 넘기면 가장 적은 보상으로 고정해 마무리
				gs.note("【%s】 기한이 지나 간소하게 마무리되었습니다 — %s" % [dd.get("name", eid), fs.get("text", "")])
				complete(String(eid), true)
				continue
			gs.events_state[eid]["status"] = "resolved_by_court"
			gs.events_state[eid]["done_day"] = d  # 해마다 되풀이되는 세시 설화는 여기서부터 반년 뒤에 다시 나온다(_yearly_again)
			_grant_chain_flags(dd)
			gs.note(("[포고문] %s %s" % [fs.get("text", _fs().get("time_decay_text", "")), RivalSystem.court_line(String(eid))]).strip_edges())
			if _fs().get("codex_via_proclamation", true):
				gs.codex_add(eid, String(dd.get("lore", "역사")))
			if DataDB.get_row(eid).has("blockade"):
				DataDB.clear_runtime_links()
				rebuild_runtime_links()


## [H7] 진행 중인 봉쇄 이벤트의 우회로를 다시 놓는다(불러오기 직후). 메시지 없이
static func rebuild_runtime_links() -> void:
	StoryPaths.lay()
	for eid in GameState.events_state.keys():
		if not is_active(String(eid)):
			continue
		var b: Dictionary = DataDB.get_row(String(eid)).get("blockade", {})
		if b.has("detour"):
			var dt: Dictionary = b["detour"]
			DataDB.add_runtime_link(String(dt["a"]), String(dt["b"]), {"li": 0.0, "terrain": "water", "kind": "ferry", "fare": int(dt.get("fare", 0)), "days": int(dt.get("days", 1)), "wind": false})
