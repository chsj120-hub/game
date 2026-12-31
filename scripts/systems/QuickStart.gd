class_name QuickStart
extends RefCounted
## 빠른 테스트: 자라난 주인공(신분 5·엽전·장비·동료)으로 바로 시작해 본편과 엔딩을 빨리 훑어보는 시험용 시작.
## 시작 화면 [테스트하기]에서 고른다. flags.quick_test 가 켜져 있는 동안 저장은 따로 쓴다(SaveSystem.save_path · NewGamePlusSystem.meta_path).

const FLAG := "quick_test"
const MONEY := 100000
const KNOWLEDGE := 7
const PARTY := ["cp_c15", "cp_heojun", "cp_nadaeyong"]  # 막기 · 치료 · 공격
const SUPPLIES := {"hr_ungdam": 5, "hr_sipjeon": 5, "hr_uhwang": 3, "hr_gongjin": 3, "hr_seondan": 2, "food_geonryang": 10, "item_torch": 5}
const GEAR := {
	"cls_merchant": ["eq_w5_cheonji_singeom", "eq_yu_armor_5", "eq_yu_shoes_5", "eq_yu_accessory_5"],
	"cls_eosa": ["eq_yu_weapon_5", "eq_yu_armor_5", "eq_yu_shoes_5", "eq_yu_accessory_5"],
	"cls_dosa": ["eq_seon_weapon_5", "eq_seon_armor_5", "eq_seon_shoes_5", "eq_seon_accessory_5"],
}
const GEAR_ALL := ["eq_samhan_dragon_seal", "eq_daedong_master_scroll", "mt_cheonma"]
const LIFE := {"nav": "lg_daedong_cheop", "carry": "lg_wagon", "camp": "lg_brazier"}
## 시작 지점: rich = 1장부터 · ending = 5장 마지막 대목 · true = 진엔딩(6장) 마지막 대목
const MODES := [
	{"id": "rich", "name": "1장부터", "hint": "넉넉하게 시작"},
	{"id": "ending", "name": "엔딩 직전", "hint": "5장 마지막 대목"},
	{"id": "true", "name": "진엔딩 직전", "hint": "6장 마지막 대목"},
]


static func on() -> bool:
	return bool(GameState.flags.get(FLAG, false))


static func set_on(v: bool) -> void:
	if v:
		GameState.flags[FLAG] = true
	else:
		GameState.flags.erase(FLAG)


static func begin(cls: String, mode: String) -> void:
	var gs := GameState
	gs.new_game(cls, NewGameSetup.hero_scenario(cls))
	set_on(true)
	gs.tutorial_id = ""  # 기초 안내는 건너뛴다(설정은 건드리지 않는다)
	gs.rank = 5
	gs.reputation = maxi(gs.reputation, Balance.rank_threshold(5))
	var main_id := String(DataDB.get_row(gs.scenario_id).get("main", ""))
	EventSystem.start(main_id)
	if mode != "rich":
		_advance_to_last(main_id)
	if mode == "true":
		skip_stage(main_id)  # 5장 완결 → 6장 연결 이야기가 저절로 열린다
		_fill_true_ending()
		_advance_to_last(String(EventSystem.hero_6ch_config().get("linked_scenario", "")))
	_grow()
	var node := gs.current_node if mode == "rich" else String(EventSystem.current_stage(story_id()).get("node", gs.current_node))
	gs.current_node = node
	gs.current_region = DataDB.region_of_node(node)
	gs.inside_node = true
	gs.visited_nodes[node] = true
	gs.last_checkpoint = node
	gs._reset_transient()  # 건너뛴 장의 대화·발견 창·크레딧 예약을 비운다
	EventSystem.rebuild_runtime_links()
	gs.note("【빠른 테스트】 저장은 따로 남습니다. [메뉴 → 이벤트] 맨 위에서 다음 이야기 장소로 바로 갈 수 있습니다.")
	gs.stats_changed.emit()


## 신분에 걸맞은 돈·지식·장비·동료·약. 건너뛴 장의 보상이 들어온 뒤 마지막에 맞춘다
static func _grow() -> void:
	var gs := GameState
	gs.money = MONEY
	for k in gs.KNOWLEDGE_KEYS:
		gs.knowledge[k] = maxi(int(gs.knowledge.get(k, 0)), KNOWLEDGE)
		gs.knowledge_xp[k] = 0
	gs.caravan_level = maxi(0, TradeSystem.caravan_tiers().size() - 1)
	for cid in gs.party:  # 본편에서 합류한 동료는 막사로 보내고 시험용 일행을 앞세운다
		gs.barracks.append(cid)
	gs.party = []
	for cid in PARTY:
		if gs.companions.has(cid):  # 본편에서 이미 합류했으면 막사에서 불러온다
			gs.barracks.erase(cid)
			gs.party.append(cid)
		else:
			CompanionSystem.add_companion(cid, false)
		gs.companions[cid]["tier"] = 5
		gs.awakened_companions[cid] = true
		gs.companions[cid]["bond"] = 100
	JointSystem.discover()
	for id in GEAR[gs.class_id] + GEAR_ALL:
		gs.add_item(id, 1)
		gs.equip(id)
	for slot in LIFE:
		gs.add_item(LIFE[slot], 1)
		gs.equip(LIFE[slot], slot)
	for id in SUPPLIES:
		gs.add_item(id, SUPPLIES[id])
	for ep in DataDB.classes_doc.get("equip_passives", []):
		gs.learn_passive(String(ep["id"]), false)
	heal()


## 진엔딩 조건을 설정표(HERO_6CH)대로 채운다. 연결 이야기의 마지막 대목만 남긴다
static func _fill_true_ending() -> void:
	var gs := GameState
	var cfg := EventSystem.hero_6ch_config()
	if cfg.has("regions"):
		for m in DataDB.regions():
			if String(m.get("hub", "")) != "":
				gs.visited_nodes[String(m["hub"])] = true
	if cfg.has("jeju_dev"):
		gs.town_dev["ND_17_CITY_JEJUMOKJEJUEUPSEONG"] = int(cfg["jeju_dev"])
	var left := int(cfg.get("donations", 0))
	for h in DataDB.table("01_heritage.json", "heritage"):
		if left <= 0:
			break
		if not gs.heritage_state.has(h["id"]):
			gs.heritage_state[String(h["id"])] = "donate"
			left -= 1
	left = int(cfg.get("provinces_lv5", 0))
	for p in DataDB.overview.get("provinces", []):
		if left <= 0:
			break
		gs.town_dev[String(p["capital"])] = 5
		left -= 1
	if cfg.has("boss_wins"):
		gs.counters["boss_win"] = maxi(int(gs.counters.get("boss_win", 0)), int(cfg["boss_wins"]))
	left = int(cfg.get("discovered_hidden", 0)) - gs.discovered.size()
	for n in DataDB.nodes():
		if left <= 0:
			break
		if bool(n.get("hidden", false)) and not gs.discovered.has(n["id"]):
			gs.discovered[String(n["id"])] = true
			left -= 1
	for q in cfg.get("quests", []):
		if not (String(q) in gs.completed_quests):
			gs.completed_quests.append(String(q))


static func _advance_to_last(eid: String) -> void:
	var chs: Array = DataDB.get_row(eid).get("chapters", [])
	var guard := 200
	while guard > 0 and EventSystem.is_active(eid):
		guard -= 1
		var st := EventSystem.state(eid)
		if int(st.get("chapter", 0)) >= chs.size() - 1 and int(st.get("stage", 0)) >= Array(chs[-1]["stages"]).size() - 1:
			return
		skip_stage(eid)


## 이야기 한 대목을 끝낸 것으로 친다. 선택지는 고를 수 있는 첫 번째를 고르고, 거점·합류·표시 같은 효과는 그대로 받는다
static func skip_stage(eid: String) -> void:
	var s := EventSystem.current_stage(eid)
	if s.is_empty():
		return
	var d := DialogueSystem.from_stage(eid, s)
	var pick := ""
	for c in d.get("choices", []):
		if DialogueSystem.check_req(c.get("req", {})) == "":
			pick = String(c["id"])
			break
	var res := {"ok": true}
	if s.has("choices"):
		res["choice"] = pick
	elif pick != "":
		DialogueSystem.apply_choice(d, pick)
	EventSystem.resolve_stage(eid, res)


## 지금 진행 중인 본편(없으면 이어지는 6장 이야기)
static func story_id() -> String:
	for eid in GameState.events_state.keys():
		if EventSystem.is_active(String(eid)) and String(DataDB.get_row(String(eid)).get("type", "")) == "main":
			return String(eid)
	return ""


## 본편의 다음 장소로 바로 간다. 전할 물건이 모자라면 채워 준다
static func jump() -> void:
	var gs := GameState
	var s := EventSystem.current_stage(story_id())
	if s.is_empty():
		return
	if String(s.get("action", "")) == "deliver":
		var item := String(s["item"])
		var lack := int(s.get("qty", 1)) - gs.count(item)
		if lack > 0:
			gs.add_item(item, lack)
	if gs.current_node != String(s["node"]) or not gs.inside_node:
		TravelSystem.arrive(String(s["node"]), true)


static func heal() -> void:
	var gs := GameState
	gs.hp = gs.hp_max()
	gs.fatigue = 0.0
	gs.satiety = 100.0
	gs.mount_stamina = 100.0
	gs.field_statuses = {}
	gs.stats_changed.emit()


## [메뉴 → 이벤트] 맨 위에 붙는 시험용 항목. 빠른 테스트가 아니면 비어 있다
static func menu_entries(host) -> Array:
	if not on():
		return []
	var out := []
	var eid := story_id()
	if eid != "":
		out.append({"text": "[테스트] 다음 이야기 장소로", "hint": HiddenSystem.place_text(String(EventSystem.current_stage(eid).get("node", ""))), "cb": func():
			jump()
			host._open_events()})
		out.append({"text": "[테스트] 이 대목 건너뛰기", "hint": "끝낸 것으로 치고 다음으로", "cb": func():
			skip_stage(eid)
			host._open_events()})
	out.append({"text": "[테스트] 기운 차리기", "hint": "체력·피로·포만 회복", "cb": heal})
	out.append({"text": "[테스트] 엽전 받기", "hint": "+50,000냥", "cb": func(): GameState.add_money(50000)})
	return out
