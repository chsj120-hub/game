class_name NewGameSetup
extends RefCounted
## 새 게임 초기 상태 (GameState 에서 분리).


## 본편 주인공 (직업 → 인물). 시작 마을은 START_NODES, 거점 마을은 OutpostSystem.START_HOMES
const HERO_NAMES := {"cls_merchant": "김만덕", "cls_eosa": "박문수", "cls_dosa": "전우치"}
## 본편 시작 소도시 (소도시에서 오프닝·기초 기능을 익힌 뒤 인근 대도시로 올라가는 2단 1장 흐름)
## 박문수: 진위현 치소(수원화성 남쪽 20리 직결 소읍) → 수원화성 → 용주사 → 한양
## 전우치: 영천(경주부 북서쪽 13.7리 직결 소읍) → 경주부 → 불국사 → 석굴암
const START_NODES := {"cls_merchant": "ND_17_TOWN_JOCHEON", "cls_eosa": "ND_02_TOWN_JINWIHYEONCHISOPYEONGTAEK", "cls_dosa": "ND_09_TOWN_YEONGCHEON"}


## 시작하기에서 고른 주인공의 본편 시나리오(튜토리얼·메인 이야기·시작 도시를 묶은 것).
## 직업만 주고 시작하는 옛 경로(테스트·NG+)는 그대로 두고, 타이틀 화면이 이 값을 시나리오로 넘긴다.
const HERO_SCENARIOS := {"cls_merchant": "sc_jeju_mandeok", "cls_eosa": "sc_main_eosa", "cls_dosa": "sc_main_dosa"}


static func hero_scenario(cls: String) -> String:
	return String(HERO_SCENARIOS.get(cls, ""))


static func new_game(cls: String, scenario := "") -> void:
	var c := DataDB.class_row(cls)
	var sc: Dictionary = DataDB.get_row(scenario) if scenario != "" else {}
	if not sc.is_empty():
		cls = String(sc["class"])
		c = DataDB.class_row(cls)
	_reset_hero(c, cls, scenario, sc)
	_reset_world(cls)
	_equip_start_skills(c)
	GameState.dialogue_queue = []
	GameState._reset_transient()
	_place_start(sc)
	GameState._roll_weather()
	GameState.stats_changed.emit()


## 주인공 신분·시간·소지품·장비·몸 상태
static func _reset_hero(c: Dictionary, cls: String, scenario: String, sc: Dictionary) -> void:
	GameState.class_id = cls
	GameState.scenario_id = scenario if not sc.is_empty() else ""
	GameState.hero_name = String(sc.get("hero_name", HERO_NAMES.get(cls, "")))  # 본편 주인공도 직업마다 인물 고정
	GameState.tutorial_id = String(sc.get("tutorial", ""))
	GameState.tutorial_step = 0
	GameState.counters = {}
	var t: Dictionary = DataDB.overview.get("time", {})
	GameState.minutes = (int(t.get("start_day", 1)) - 1) * 1440 + int(t.get("start_hour", 7)) * 60
	GameState.reputation = 0
	GameState.rank = 1
	GameState.money = int(c.get("start", {}).get("money", 300))
	GameState.inventory = c.get("start", {}).get("items", {}).duplicate()
	GameState.freshness = {}
	for id in GameState.inventory.keys():
		GameState._init_fresh(id)
	GameState.knowledge = {}
	GameState.knowledge_xp = {}
	for k in GameState.KNOWLEDGE_KEYS:
		GameState.knowledge[k] = int(c.get("knowledge", {}).get(k, 0))
		GameState.knowledge_xp[k] = 0
	GameState.equipped = {}  # 행장은 길 떠나기 전 직접 갖춘다(튜토리얼 [행장 차리기]). 호패는 신분을 얻으면 받는다
	for gear_id in ["eq_w1_mokgeom", "eq_a1_cheollik", "eq_s1_jipsin"]:
		GameState.add_item(gear_id, 1)
	GameState.life_gear = {"nav": "lg_yundo", "carry": "lg_botjim"}
	GameState.gear_durability = {}
	for id in GameState.life_gear.values():
		GameState.add_item(id, 1)  # 찬 물건도 배낭 수량에 있어야 풀었을 때 사라지지 않는다(찬 것은 무게로 안 친다)
		GameState.gear_durability[id] = int(DataDB.get_row(id).get("durability", 100))
	GameState.mount_stamina = 100.0
	GameState.permanent_hp = 0
	GameState.hp = GameState.hp_max()
	GameState.fatigue = 0.0
	GameState.satiety = 80.0


## 동료·발견·퀘스트·장사 등 진행 기록 비우기
static func _reset_world(cls: String) -> void:
	GameState.companions = {}
	GameState.party = []
	GameState.barracks = []
	GameState.dispatch = {}
	GameState.field_statuses = {}
	GameState.discovered = {}
	GameState.sighted = {}
	GameState.spotted = {}
	GameState.rumors = {}
	GameState.visited_nodes = {}
	GameState.heritage_state = {}
	GameState.investigate_retry = {}
	GameState.town_dev = {}
	GameState.active_quests = {}
	GameState.completed_quests = []
	GameState.mojak_unlocked = []
	GameState.trade_cargo = {}
	GameState.events_state = {}
	GameState.bounties = []
	GameState.bounty_refresh_day = 0
	GameState.hwacheop = {}
	GameState.takbon = {}
	GameState.seasonal_done = {}
	GameState.bestiary = {}
	GameState.enemy_lore = {}
	GameState.codex = {}
	GameState.substitute_mode = String(Settings.get_value("confirm_substitute"))
	GameState.auto_eat = bool(Settings.get_value("auto_eat"))
	GameState.market_cycle = {}
	GameState.food_buff = {}
	GameState.province_rep = {}
	GameState.walked_edges = {}
	GameState.ending_seen = false
	GameState.flags = {}
	GameState.price_ledger = {}
	GameState.market_booms = []
	GameState.rival_state = {}
	GameState.banter_seen = {}
	GameState.road_event_cd = 0
	GameState.unlocked_landmarks = {}
	GameState.visited_landmarks = {}
	GameState.landmark_cooldowns = {}
	GameState.item_quality = {}
	GameState.item_mods = {}
	GameState.item_upgrades = {}
	GameState.item_serial = 0
	GameState.unlocked_quests = {}
	GameState.daily_limits = {}
	GameState.learned_skills = []
	GameState.completed_lessons = {}
	GameState.awakened_companions = {}
	GameState.companion_active_skill = {}
	GameState.tracked_quest_id = ""
	GameState.caravan_level = 0
	GameState.home_node = ""  # 거점은 1장을 마친 뒤 메인 퀘스트로 세운다(OutpostSystem.open_home)
	GameState.outpost_lv = 0
	GameState.stash = {}
	GameState.stash_fresh = {}
	GameState.stash_meta = {}
	GameState.showcase = []
	GameState.encounter_log = {}
	GameState.dev_aid = {}
	GameState.branches = {}
	GameState.ng_cycle = 1
	GameState.ng_perks = []
	GameState.legacy_items = {}
	GameState.visited_trade_hubs = {}
	GameState.board_commissions = []
	GameState.board_refresh_day = 0


static func _equip_start_skills(c: Dictionary) -> void:
	var cls_skills: Array = c.get("skills", [])
	GameState.equipped_active_skills = []
	for i in range(1, cls_skills.size()):
		if GameState.equipped_active_skills.size() < GameState.active_skill_slots():
			GameState.equipped_active_skills.append(String(cls_skills[i]))
	GameState.learned_passives = []
	GameState.equipped_passive_skills = []
	for ep in DataDB.classes_doc.get("equip_passives", []):
		if bool(ep.get("default", false)):
			var pid := String(ep["id"])
			GameState.learned_passives.append(pid)
			if GameState.equipped_passive_skills.size() < GameState.passive_skill_slots():
				GameState.equipped_passive_skills.append(pid)


## 시작 위치 (시나리오가 있으면 그 노드)
static func _place_start(sc: Dictionary) -> void:
	GameState.current_region = "MAP_02"
	GameState.current_node = String(DataDB.get_row("MAP_02").get("hub", ""))
	var home := String(START_NODES.get(GameState.class_id, ""))
	if sc.is_empty() and home != "" and not DataDB.get_row(home).is_empty():  # 본편: 직업별 시작 도시
		GameState.current_node = home
		GameState.current_region = DataDB.region_of_node(home)
	if not sc.is_empty():  # 시나리오 시작 노드·엽전·추가 아이템
		GameState.current_node = String(sc["start_node"])
		GameState.current_region = DataDB.region_of_node(GameState.current_node)
		GameState.money = int(sc.get("money", GameState.money))
		for it in sc.get("items", {}).keys():
			GameState.add_item(String(it), int(sc["items"][it]))
		GameState.visited_nodes[GameState.current_node] = true
	GameState.inside_node = true
	GameState.visited_nodes[GameState.current_node] = true
	var start_fac: Array = DataDB.get_row(GameState.current_node).get("facilities", [])
	if "market" in start_fac or "market5" in start_fac or "gaekju" in start_fac:
		GameState.visited_trade_hubs[GameState.current_node] = true
	GameState.last_checkpoint = GameState.current_node
