extends Node
## 플레이어 진행 상태 + 생존(피로/포만/신선도)·시간·날씨·지식·장비·동료·발견·도감·저장.
## 규칙 수치는 전부 DataDB.overview / 19 시트에서 읽는다.

signal stats_changed
signal rank_up(new_rank: int)
signal log_message(text: String)
signal node_changed(node_id: String)
signal day_passed(day: int)
signal dialogue_requested

const EQUIP_SLOTS := ["weapon", "armor", "shoes", "mount", "acc1", "acc2", "acc3"]
const ACC_SLOTS := ["acc1", "acc2", "acc3"]
const LIFE_SLOTS := ["nav", "carry", "camp", "record"]
const KNOWLEDGE_KEYS := ["yu", "bul", "seon", "sa", "nong", "gong", "sang", "ye"]
const MAX_PARTY := 3
const SAVE_PATH := "user://save.json"
const WEATHER_KO := {"clear": "맑음", "rain": "비", "storm": "폭풍우", "snow": "눈", "fog": "안개"}
const SOLAR_TERMS := ["입춘", "우수", "경칩", "춘분", "청명", "곡우", "입하", "소만", "망종", "하지", "소서", "대서",
	"입추", "처서", "백로", "추분", "한로", "상강", "입동", "소설", "대설", "동지", "소한", "대한"]

var class_id: String = "cls_eosa"
var reputation: int = 0
var money: int = 0
var rank: int = 1
var hp: float = 100.0
var fatigue: float = 0.0
var satiety: float = 80.0
var permanent_hp: int = 0
var current_region: String = "MAP_02"
var current_node: String = ""
var inside_node: bool = true        ## 거점 진입 상태(외곽 통과 시 false)
var field_pos: Vector2 = Vector2.INF ## 자유 이동으로 들판에 서 있을 때의 지도 좌표(거점에 있으면 INF)
var minutes: int = 0                ## 누적 게임 시간(분)
var weather: String = "clear"
var inventory: Dictionary = {}      ## id -> qty
var freshness: Dictionary = {}      ## id -> 0~100 (perishable)
var equipped: Dictionary = {}       ## EQUIP_SLOTS -> id
var life_gear: Dictionary = {}      ## LIFE_SLOTS -> id
var gear_durability: Dictionary = {}
var mount_stamina: float = 100.0
var knowledge: Dictionary = {}      ## 본인 지식 랭크
var knowledge_xp: Dictionary = {}
var companions: Dictionary = {}     ## id -> {star, dupes, captured, hp}
var party: Array = []
var barracks: Array = []            ## 막사 대기 동료 id
var dispatch: Dictionary = {}       ## id -> {type, node, since}
var field_statuses: Dictionary = {} ## field status/buff id -> 만료 분
var discovered: Dictionary = {}     ## 은닉 노드 id -> true
var sighted: Dictionary = {}        ## 위치만 아는 은닉지(지도 '?') id -> true
var rumors: Dictionary = {}         ## 은닉지 id -> 모은 소문 수
var visited_nodes: Dictionary = {}
var lit_beacons: Dictionary = {}    ## deprecated (구 세이브 호환용, v3에서 삭제)
var heritage_state: Dictionary = {} ## her id -> pending|use|donate|sell
var investigate_retry: Dictionary = {} ## heritage id -> 재시도 가능 분
var town_dev: Dictionary = {}
var active_quests: Dictionary = {}
var completed_quests: Array = []
var mojak_unlocked: Array = []
var trade_cargo: Dictionary = {}
var events_state: Dictionary = {}   ## event id -> {stage, started, status, chapter?}
var bounties: Array = []
var bounty_refresh_day: int = 0
var hwacheop: Dictionary = {}       ## scene id -> day
var takbon: Dictionary = {}         ## "첩번호" -> true
var seasonal_done: Dictionary = {}  ## "year:term" -> true
var codex: Dictionary = {}          ## entry id -> {cat, day}
var market_cycle: Dictionary = {}   ## node -> 갱신 주기 번호
var food_buff: Dictionary = {}
var walked_edges: Dictionary = {}  ## 지나 본 간선("a|b") — 익숙한 길 배율
var province_rep: Dictionary = {}  ## 도(道) id -> 도 명성(반복 원천 제외, 도시 발전 요건)
var ending_seen: bool = false
var auto_eat: bool = true
var scenario_id: String = ""            ## 23 시나리오(예: sc_jeju_mandeok). "" = 클래스 기본 시작(한양)
var hero_name: String = ""              ## 시나리오 주인공 이름(대시보드 표시)
var tutorial_id: String = ""            ## 23 튜토리얼 묶음
var tutorial_step: int = 0
var counters: Dictionary = {}           ## 행동 횟수(튜토리얼 조건·플레이 기록): buy·craft·battle_win·save …
var substitute_mode: String = "confirm"  ## 상위 재료 대체: off | confirm | auto (00_overview.crafting.substitute_default)
var last_checkpoint: String = ""
var flags: Dictionary = {}              ## 대화 선택·서사 분기 플래그(24_story req.flag / effects.flag)
var price_ledger: Dictionary = {}       ## v3 무역 장부(방문 거점 특산물 시세 기록)
var market_booms: Array = []            ## v3 시세 변동 이벤트 목록
var rival_state: Dictionary = {}        ## v3 라이벌 상단 상태
var expedition_posts: Dictionary = {}   ## v3 행단 5직책 배치
var banter_seen: Dictionary = {}        ## v3 동료 명소/야영 한마디 기록
var road_event_cd: int = 0              ## v3 노상 돌발 이벤트 쿨다운(분)
var unlocked_landmarks: Dictionary = {} ## Phase D 해금된 도시 특별 건물/명소 id -> true
var visited_landmarks: Dictionary = {}  ## Phase D 최초 방문 완료 명소 id -> true
var landmark_cooldowns: Dictionary = {} ## Phase D "lm_id:action" -> 마지막 사용 일수
var item_quality: Dictionary = {}       ## Phase A 요리·탕약·소모품 품질 보너스(0.0~0.55)
var item_mods: Dictionary = {}          ## Phase A 제작 장비 수식어/부가스탯 {prefix, stats}
var item_upgrades: Dictionary = {}      ## Phase A 대장간/공방 장비 개량 등급(0..3)
var unlocked_quests: Dictionary = {}    ## Phase Q 소문/발견으로 영구 해금된 퀘스트 id -> true
var daily_limits: Dictionary = {}       ## Phase Q 일일 1회 제한 키 -> 마지막 사용 일수
var learned_skills: Array = []          ## Phase R 무형유산·전수 퀘스트로 영구 습득한 주인공 스킬 id 목록
var completed_lessons: Dictionary = {}  ## Phase S "MAP_XX:track" -> 수료 단계(1 기초, 2 심화)
var awakened_companions: Dictionary = {} ## Phase S 인연 퀘스트 완료로 전용 유물 각성한 동료 id -> true
var equipped_active_skills: Array = []  ## Phase S 주인공 장착 액티브 스킬(3~4슬롯, 기본기 제외)
var learned_passives: Array = []        ## Phase S 습득한 장착형 패시브 id 목록
var equipped_passive_skills: Array = [] ## Phase S 장착 패시브(3슬롯)
var companion_active_skill: Dictionary = {} ## Phase S 동료별 선택 협공 스킬 id
var dialogue_queue: Array = []          ## 재생 대기 대화 [{dialogue, cb}] (저장하지 않음)
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	new_game("cls_eosa")


## 행동 횟수 +1 (튜토리얼 조건·플레이 기록) → stats_changed 로 튜토리얼 재확인
func bump(key: String, n := 1) -> void:
	counters[key] = int(counters.get(key, 0)) + n
	stats_changed.emit()


func note(text: String) -> void:
	log_message.emit(text)


## 대화 장면 재생 요청 — Main 이 전투·미니게임·다른 대화가 끝난 뒤 차례로 보여 준다.
## cb(choice_id: String) 는 대화가 끝난 뒤 호출(선택지 효과는 DialogueSystem 이 먼저 적용)
func request_dialogue(d: Dictionary, cb: Callable = Callable()) -> void:
	dialogue_queue.append({"dialogue": d, "cb": cb})
	dialogue_requested.emit()


# ================================================================ 새 게임
func new_game(cls: String, scenario := "") -> void:
	var c := DataDB.class_row(cls)
	var sc: Dictionary = DataDB.get_row(scenario) if scenario != "" else {}
	if not sc.is_empty():
		cls = String(sc["class"])
		c = DataDB.class_row(cls)
	class_id = cls
	scenario_id = scenario if not sc.is_empty() else ""
	hero_name = String(sc.get("hero_name", ""))
	tutorial_id = String(sc.get("tutorial", ""))
	tutorial_step = 0
	counters = {}
	var t: Dictionary = DataDB.overview.get("time", {})
	minutes = (int(t.get("start_day", 1)) - 1) * 1440 + int(t.get("start_hour", 7)) * 60
	reputation = 0
	rank = 1
	money = int(c.get("start", {}).get("money", 300))
	inventory = c.get("start", {}).get("items", {}).duplicate()
	freshness = {}
	for id in inventory.keys():
		_init_fresh(id)
	knowledge = {}
	knowledge_xp = {}
	for k in KNOWLEDGE_KEYS:
		knowledge[k] = int(c.get("knowledge", {}).get(k, 0))
		knowledge_xp[k] = 0
	equipped = {"weapon": "eq_w1_mokgeom", "armor": "eq_a1_cheollik", "shoes": "eq_s1_jipsin", "acc1": "eq_c1_hopae"}
	life_gear = {"nav": "lg_yundo", "carry": "lg_botjim"}
	gear_durability = {}
	for id in life_gear.values():
		gear_durability[id] = int(DataDB.get_row(id).get("durability", 100))
	mount_stamina = 100.0
	permanent_hp = 0
	hp = hp_max()
	fatigue = 0.0
	satiety = 80.0
	companions = {}
	party = []
	barracks = []
	dispatch = {}
	field_statuses = {}
	discovered = {}
	sighted = {}
	rumors = {}
	visited_nodes = {}
	lit_beacons = {}
	heritage_state = {}
	investigate_retry = {}
	town_dev = {}
	active_quests = {}
	completed_quests = []
	mojak_unlocked = []
	trade_cargo = {}
	events_state = {}
	bounties = []
	bounty_refresh_day = 0
	hwacheop = {}
	takbon = {}
	seasonal_done = {}
	codex = {}
	substitute_mode = String(Settings.get_value("confirm_substitute"))
	auto_eat = bool(Settings.get_value("auto_eat"))
	market_cycle = {}
	food_buff = {}
	province_rep = {}
	walked_edges = {}
	ending_seen = false
	flags = {}
	price_ledger = {}
	market_booms = []
	rival_state = {}
	expedition_posts = {}
	banter_seen = {}
	road_event_cd = 0
	unlocked_landmarks = {}
	visited_landmarks = {}
	landmark_cooldowns = {}
	item_quality = {}
	item_mods = {}
	item_upgrades = {}
	unlocked_quests = {}
	daily_limits = {}
	learned_skills = []
	completed_lessons = {}
	awakened_companions = {}
	companion_active_skill = {}
	var cls_skills: Array = c.get("skills", [])
	equipped_active_skills = []
	for i in range(1, cls_skills.size()):
		if equipped_active_skills.size() < active_skill_slots():
			equipped_active_skills.append(String(cls_skills[i]))
	learned_passives = []
	equipped_passive_skills = []
	for ep in DataDB.classes_doc.get("equip_passives", []):
		if bool(ep.get("default", false)):
			var pid := String(ep["id"])
			learned_passives.append(pid)
			if equipped_passive_skills.size() < passive_skill_slots():
				equipped_passive_skills.append(pid)
	dialogue_queue = []
	_reset_transient()
	current_region = "MAP_02"
	current_node = String(DataDB.get_row("MAP_02").get("hub", ""))
	if not sc.is_empty():  # 시나리오 시작 노드·엽전·추가 아이템
		current_node = String(sc["start_node"])
		current_region = DataDB.region_of_node(current_node)
		money = int(sc.get("money", money))
		for it in sc.get("items", {}).keys():
			add_item(String(it), int(sc["items"][it]))
		visited_nodes[current_node] = true
	inside_node = true
	visited_nodes[current_node] = true
	last_checkpoint = current_node
	_roll_weather()
	stats_changed.emit()


# ================================================================ 인벤토리 · 무게 · 신선도
func count(id: String) -> int:
	return int(inventory.get(id, 0))


func has_item(id: String, qty: int = 1) -> bool:
	return id != "" and count(id) >= qty


func _perishable(id: String) -> bool:
	return DataDB.get_row(id).get("perishable", false)


func _init_fresh(id: String) -> void:
	if _perishable(id) and not freshness.has(id):
		freshness[id] = 100.0


func add_item(id: String, qty: int = 1) -> void:
	if qty <= 0:
		return
	var had := count(id)
	inventory[id] = had + qty
	if _perishable(id):  # 가중 평균 신선도
		freshness[id] = (float(freshness.get(id, 100.0)) * had + 100.0 * qty) / float(had + qty)
	if DataDB.get_row(id).has("real_name"):
		codex_add(id, "물산")
	stats_changed.emit()


func remove_item(id: String, qty: int = 1) -> bool:
	if count(id) < qty:
		return false
	inventory[id] = count(id) - qty
	if inventory[id] <= 0:
		inventory.erase(id)
		freshness.erase(id)
		item_quality.erase(id)
		unequip_if_depleted(id)
	stats_changed.emit()
	return true


func item_display_name(id: String) -> String:
	var base := DataDB.display_name(id)
	var prefix := String(item_mods.get(id, {}).get("prefix", ""))
	var out := (prefix + " " + base) if prefix != "" else base
	var upg := int(item_upgrades.get(id, 0))
	if upg > 0:
		out += " +%d" % upg
	var q := float(item_quality.get(id, 0.0))
	if q >= 0.45:
		out += " ★극상"
	elif q >= 0.30:
		out += " ★특급"
	elif q >= 0.15:
		out += " ★상급"
	return out


## [H3] 매각·기증 등으로 한 개도 남지 않은 아이템이 장착(장비·행장) 칸에 남아 스탯·버프가 유지되지 않게 해제
## [H6/H7] 새 게임·불러오기 때 이전 판의 휘발성 상태가 남지 않게(들판 좌표·대화 대기열·계산 캐시·런타임 우회로·세시풍속 버프)
func _reset_transient() -> void:
	field_pos = Vector2.INF
	dialogue_queue = []
	_memo = {}
	DataDB.clear_runtime_links()
	DataDB.field_buffs.erase("BUFF_SEASONAL")


func unequip_if_depleted(id: String) -> void:
	if count(id) > 0:
		return
	for slot in equipped.keys():
		if String(equipped[slot]) == id:
			equipped.erase(slot)
	for slot in life_gear.keys():
		if String(life_gear[slot]) == id:
			life_gear.erase(slot)
	hp = minf(hp, hp_max())


# ---------------------------------------------------------------- 재료 계획(공용 재료군 · 상위 재료 대체)
func _craft_cfg() -> Dictionary:
	return DataDB.overview.get("crafting", {})


func _tier(id: String) -> int:
	return int(DataDB.get_row(id).get("tier", 1))


func material_label(m: Dictionary) -> String:
	if m.has("group"):
		return String(_craft_cfg().get("lines", {}).get(String(m["group"]), {}).get("name", m["group"]))
	return DataDB.display_name(String(m["id"]))


## 재료 1줄의 소모 후보 [id…] (우선순위 순) 과 기준 등급
func material_candidates(m: Dictionary) -> Dictionary:
	var cfg := _craft_cfg()
	var lines: Dictionary = cfg.get("lines", {})
	var nosub: Array = cfg.get("no_substitute", [])
	var exact := ""
	var pool := []
	var base_tier := 99
	if m.has("group"):
		for x in lines.get(String(m["group"]), {}).get("items", []):
			if not (x in nosub):
				pool.append(String(x))
				base_tier = mini(base_tier, _tier(String(x)))
	else:
		exact = String(m["id"])
		base_tier = _tier(exact)
		if substitute_mode != "off":
			for ln in lines.values():
				if exact in ln.get("items", []):
					for x in ln["items"]:
						var sx := String(x)
						if sx != exact and not (sx in nosub) and not (sx in pool) and _tier(sx) >= base_tier:
							pool.append(sx)
	pool.sort_custom(_candidate_before)
	if exact != "":
		pool.push_front(exact)
	return {"items": pool, "exact": exact, "base_tier": base_tier if base_tier < 99 else 1}


## 낮은 등급 먼저, 같은 등급이면 곧 상할 것(신선도 낮음) 먼저
func _candidate_before(a: String, b: String) -> bool:
	if _tier(a) != _tier(b):
		return _tier(a) < _tier(b)
	return float(freshness.get(a, 100.0)) < float(freshness.get(b, 100.0))


## mats [{id|group, qty}] → {ok, take{id:qty}, subs[{need, used, qty, gap}], missing[{label, have, need}]}
func material_plan(mats: Array, mult: float = 1.0) -> Dictionary:
	var take := {}
	var subs := []
	var missing := []
	for m in mats:
		var need := maxi(1, int(ceil(int(m["qty"]) * mult)))
		var c := material_candidates(m)
		var left := need
		for xv in c["items"]:
			var x := String(xv)
			if left <= 0:
				break
			var use := mini(count(x) - int(take.get(x, 0)), left)
			if use <= 0:
				continue
			take[x] = int(take.get(x, 0)) + use
			left -= use
			var gap := _tier(x) - int(c["base_tier"])
			if (c["exact"] != "" and x != c["exact"]) or (c["exact"] == "" and gap > 0):
				subs.append({"need": material_label(m), "used": x, "qty": use, "gap": gap})
		if left > 0:
			missing.append({"label": material_label(m), "have": need - left, "need": need})
	return {"ok": missing.is_empty(), "take": take, "subs": subs, "missing": missing}


## '확인' 모드에서 요구보다 confirm_tier_gap 등급 이상 높은 재료가 쓰이면 true
func needs_substitute_confirm(plan: Dictionary) -> bool:
	if substitute_mode != "confirm":
		return false
	var gap_min := int(_craft_cfg().get("confirm_tier_gap", 2))
	for s in plan.get("subs", []):
		if int(s["gap"]) >= gap_min:
			return true
	return false


func has_materials(mats: Array, mult: float = 1.0) -> bool:
	return material_plan(mats, mult)["ok"]


func consume_materials(mats: Array, mult: float = 1.0) -> bool:
	var plan := material_plan(mats, mult)
	if not plan["ok"]:
		return false
	for id in plan["take"].keys():
		remove_item(String(id), int(plan["take"][id]))
	return true


func item_weight(id: String) -> float:
	return float(DataDB.get_row(id).get("weight", 0.5))


func carry_weight() -> float:
	var sig := hash([inventory, equipped, life_gear, trade_cargo])
	var hit = _memo_get("cw", sig)
	if hit != null:
		return float(hit)
	var w := _carry_weight_calc()
	_memo_put("cw", sig, w)
	return w


func _carry_weight_calc() -> float:
	var w := 0.0
	for q in DataDB.consign_quests:  # 보부상 위탁 짐
		if String(trade_cargo.get(q["id"], "")) == "accepted":
			w += item_weight(String(q["item"])) * int(q["qty"])
	var worn := equipped.values() + life_gear.values()
	for id in inventory.keys():
		var q := count(id) - (1 if id in worn else 0)
		w += item_weight(id) * maxi(0, q)
	return w


func carry_capacity() -> float:
	var cap := float(DataDB.overview.get("movement", {}).get("carry_base", 30.0))
	cap += float(buff_totals().get("carry_capacity", 0.0))
	cap += companion_carry()
	cap += CompanionSystem.post_bonus("carry_bonus")
	var m := String(equipped.get("mount", ""))
	if m != "" and mount_stamina > 0:
		var mrow := DataDB.get_row(m)
		cap += float(mrow.get("carry_capacity", 0))
		cap += float(DataDB.skill(String(mrow.get("skill", ""))).get("effects", {}).get("field_carry", 0.0))
	return cap


func weight_ratio() -> float:
	return carry_weight() / maxf(1.0, carry_capacity())


## 노드 이동 1회: 부패성 물품 신선도 −5%(농 지식 감쇠), 0% 폐기
func decay_freshness() -> void:
	var loss := float(DataDB.overview.get("survival", {}).get("freshness_loss_per_node", 5.0))
	loss *= 1.0 + life_effect("nong", "freshness_decay") + float(buff_totals().get("food_decay", 0.0))
	for id in freshness.keys():
		freshness[id] = float(freshness[id]) - maxf(0.5, loss)
		if float(freshness[id]) <= 0.0:
			note("%s 이(가) 상해 버렸습니다(신선도 0%%)." % DataDB.display_name(id))
			inventory.erase(id)
			freshness.erase(id)


func owned_books() -> Array:
	var out := []
	for id in inventory.keys():
		var sh := DataDB.sheet_of(id)
		if sh == "15_recipe_books.json:books" or sh == "03_specialties.json:specialty_recipes":
			out.append(id)
	return out


# ================================================================ 엽전 · 명성 · 신분
func add_money(amount: int) -> void:
	money += amount
	stats_changed.emit()


func spend_money(amount: int) -> bool:
	if money < amount:
		note("엽전이 부족합니다 (필요 %d냥 / 보유 %d냥)" % [amount, money])
		return false
	money -= amount
	stats_changed.emit()
	return true


## region: 명성이 발생한 권역(도 명성 적립). repeatable=true 인 원천(수배·공문·세시·일반 처치·투자)은 전국 명성만.
func add_reputation(amount: int, region: String = "", repeatable: bool = false) -> int:
	var palace_bonus := 0.10 if int(flags.get("buff_palace_rep_until", 0)) >= day() else 0.0
	var gained := int(round(amount * (1.0 + float(buff_totals().get("reputation_gain", 0.0)) + palace_bonus))) if amount > 0 else amount
	reputation = maxi(0, reputation + gained)
	if not repeatable and region != "" and gained > 0:
		var pv := Balance.province_of_region(region)
		if not pv.is_empty():
			var pg := int(round(gained * Balance.province_rep_mult(region)))
			province_rep[pv["id"]] = int(province_rep.get(pv["id"], 0)) + pg
	if promotion_available():
		note("명성이 신분 Rank %d 심사 기준에 도달했습니다 — 관아에서 승급 심사를 받으세요." % (rank + 1))
	stats_changed.emit()
	return gained


func promotion_available() -> bool:
	return rank < Balance.max_rank() and reputation >= Balance.rank_threshold(rank + 1)


## 관아 '신분 승급 심사' (완전판 5장)
func promote() -> bool:
	if not promotion_available():
		return false
	if not DataDB.node_has(current_node, String(DataDB.overview.get("rank", {}).get("promotion", {}).get("requires_facility", "gwana"))):
		note("승급 심사는 관아에서만 받을 수 있습니다.")
		return false
	rank += 1
	var gift := Balance.rank_gift_money(rank)
	money += gift
	hp = minf(hp + float(DataDB.classes_doc.get("rank_growth", {}).get("hp", 15)), hp_max())
	note("신분 승급! Rank %d — %s (하사품 %d냥)" % [rank, Balance.rank_title(rank, class_id), gift])
	AudioManager.play_sfx("rank_up")
	rank_up.emit(rank)
	EventSystem.check_triggers()
	if rank == 2:
		note("【팔도 풍문】 제주 서남부 대정현·산방산 일대에 호종단 용맥과 황당선 소문이 돕니다. 다시 제주를 찾아볼 때입니다.")
	elif rank == 3:
		note("【팔도 풍문】 제주 한라산 백록담과 차귀도 해역에 용두암 옥구슬·침몰선 유물 소문이 퍼지고 있습니다.")
	stats_changed.emit()
	return true


func next_rank_progress() -> Vector2i:
	if rank >= Balance.max_rank():
		return Vector2i(reputation, reputation)
	return Vector2i(reputation, Balance.rank_threshold(rank + 1))


# ================================================================ 지식
func add_knowledge_xp(k: String, xp: int, max_rank_cap: int = 10) -> bool:
	if not (k in KNOWLEDGE_KEYS) or xp <= 0:
		return false
	var mx := mini(int(DataDB.classes_doc.get("knowledge", {}).get("max", 10)), max_rank_cap)
	var cur := int(knowledge.get(k, 0))
	if cur >= mx:
		return false
	var xp_mult := 1.0 + CompanionSystem.post_bonus("knowledge_xp") + float(buff_totals().get("knowledge_xp", 0.0))
	knowledge_xp[k] = int(knowledge_xp.get(k, 0)) + int(round(float(xp) * xp_mult))
	while int(knowledge.get(k, 0)) < mx and int(knowledge_xp[k]) >= Balance.knowledge_xp_to_next(maxi(1, int(knowledge.get(k, 0)))):
		knowledge_xp[k] = int(knowledge_xp[k]) - Balance.knowledge_xp_to_next(maxi(1, int(knowledge.get(k, 0))))
		knowledge[k] = int(knowledge.get(k, 0)) + 1
		note("지식 상승: %s %d랭크" % [DataDB.classes_doc.get("knowledge", {}).get("names", {}).get(k, k), knowledge[k]])
	if int(knowledge.get(k, 0)) >= mx:
		knowledge_xp[k] = 0
	stats_changed.emit()
	return true


func unlock_quest(qid: String) -> bool:
	if qid == "" or unlocked_quests.has(qid):
		return false
	unlocked_quests[qid] = true
	return true


func learn_skill(sid: String) -> bool:
	var sk := DataDB.skill(sid)
	if sid == "" or sk.is_empty() or (sid in learned_skills):
		return false
	learned_skills.append(sid)
	if sid.begins_with("sk_art_"):
		learn_passive("pas_eq_art_resonance", false)
	if equipped_active_skills.size() < active_skill_slots() and not (sid in equipped_active_skills):
		equipped_active_skills.append(sid)
		note("새 기예 습득 및 자동 장착: 「%s」" % String(sk.get("name", sid)))
	else:
		note("새 기예 습득: 「%s」 ([지식/기예 → 전투 편성]에서 교체 장착)" % String(sk.get("name", sid)))
	stats_changed.emit()
	return true


func active_skill_slots() -> int:
	return 4 if rank >= 4 else 3


func passive_skill_slots() -> int:
	return 3


func hero_basic_skill() -> String:
	var c := DataDB.class_row(class_id)
	var sks: Array = c.get("skills", [])
	return String(sks[0]) if not sks.is_empty() else "sk_basic_strike"


func available_active_skills() -> Array:
	var out := []
	var c := DataDB.class_row(class_id)
	var basic := hero_basic_skill()
	for sid in c.get("skills", []):
		var s := String(sid)
		if s != basic and not (s in out):
			out.append(s)
	for sid in learned_skills:
		var s := String(sid)
		if s != basic and not (s in out):
			out.append(s)
	var wp := DataDB.get_row(String(equipped.get("weapon", "")))
	var gsk := String(wp.get("granted_skills", {}).get("active", ""))
	if gsk != "" and gsk != basic and not (gsk in out):
		out.append(gsk)
	return out


func equip_active_skill(sid: String, slot_idx: int = -1) -> String:
	if not (sid in available_active_skills()):
		return "습득하지 않은 기술입니다."
	if sid in equipped_active_skills:
		return ""
	var mx := active_skill_slots()
	if slot_idx >= 0 and slot_idx < equipped_active_skills.size():
		equipped_active_skills[slot_idx] = sid
	elif equipped_active_skills.size() < mx:
		equipped_active_skills.append(sid)
	else:
		return "전투 기술 슬롯(%d칸)이 가득 찼습니다." % mx
	stats_changed.emit()
	return ""


func unequip_active_skill(sid: String) -> void:
	if equipped_active_skills.has(sid):
		equipped_active_skills.erase(sid)
		stats_changed.emit()


func learn_passive(pid: String, notify: bool = true) -> bool:
	var row := _equip_passive_row(pid)
	if pid == "" or row.is_empty() or (pid in learned_passives):
		return false
	learned_passives.append(pid)
	if equipped_passive_skills.size() < passive_skill_slots() and not (pid in equipped_passive_skills):
		equipped_passive_skills.append(pid)
		if notify:
			note("새 패시브 습득 및 장착: 「%s」" % String(row.get("name", pid)))
	elif notify:
		note("새 패시브 습득: 「%s」 ([지식/기예 → 전투 편성]에서 장착)" % String(row.get("name", pid)))
	stats_changed.emit()
	return true


func equip_passive_skill(pid: String, slot_idx: int = -1) -> String:
	if not (pid in learned_passives):
		return "습득하지 않은 패시브입니다."
	if pid in equipped_passive_skills:
		return ""
	var mx := passive_skill_slots()
	if slot_idx >= 0 and slot_idx < equipped_passive_skills.size():
		equipped_passive_skills[slot_idx] = pid
	elif equipped_passive_skills.size() < mx:
		equipped_passive_skills.append(pid)
	else:
		return "패시브 슬롯(%d칸)이 가득 찼습니다." % mx
	stats_changed.emit()
	return ""


func unequip_passive_skill(pid: String) -> void:
	if equipped_passive_skills.has(pid):
		equipped_passive_skills.erase(pid)
		stats_changed.emit()


func _equip_passive_row(pid: String) -> Dictionary:
	for ep in DataDB.classes_doc.get("equip_passives", []):
		if String(ep.get("id", "")) == pid:
			return ep
	return {}


## 파티 지식 = (본인 누적XP + 현재XP + 서책 누적XP + 동행 동료 누적XP) → 랭크 환산 (상한 10)
## 자주 불리는 합산값(매 프레임 이동 속도·메뉴마다) 메모 — 입력 상태의 해시가 같으면 이전 결과 재사용.
## 해시는 엔진 내부(C++)에서 계산되어 GDScript 반복보다 훨씬 싸다. 상태가 바뀌면 해시가 달라져 자동으로 다시 계산.
var _memo: Dictionary = {}


func _memo_get(key: String, sig: int):
	var m = _memo.get(key)
	if m != null and int(m[0]) == sig:
		return m[1]
	return null


func _memo_put(key: String, sig: int, v) -> void:
	_memo[key] = [sig, v]


func party_knowledge() -> Dictionary:
	var sig := hash([knowledge, knowledge_xp, party, equipped, companions])
	var hit = _memo_get("pk", sig)
	if hit != null:
		return hit.duplicate()  # 호출한 쪽이 고쳐도 메모가 오염되지 않도록 얕은 복사
	var res := _party_knowledge_calc()
	_memo_put("pk", sig, res)
	return res.duplicate()


func _party_knowledge_calc() -> Dictionary:
	var xp_sum := {}
	for k in KNOWLEDGE_KEYS:
		xp_sum[k] = Balance.knowledge_cum_xp(int(knowledge.get(k, 0))) + int(knowledge_xp.get(k, 0))
	for slot in ACC_SLOTS:
		var ps := String(DataDB.get_row(String(equipped.get(slot, ""))).get("passive_skill", ""))
		for k in DataDB.skill(ps).get("effects", {}).get("passive", {}).get("knowledge", {}).keys():
			var v := int(DataDB.skill(ps)["effects"]["passive"]["knowledge"][k])
			if v > 0:
				xp_sum[k] = int(xp_sum.get(k, 0)) + Balance.knowledge_cum_xp(v)
	for cid in party:
		var add := CompanionSystem.knowledge_of(String(cid))  # 승급할수록 대표 지식 +1
		for k in add.keys():
			var v := int(add[k])
			if v > 0:
				xp_sum[k] = int(xp_sum.get(k, 0)) + Balance.knowledge_cum_xp(v)
	var out := {}
	for k in KNOWLEDGE_KEYS:
		out[k] = Balance.knowledge_rank_from_xp(int(xp_sum.get(k, 0)))
	for k in xp_sum.keys():
		if not out.has(k):
			out[k] = Balance.knowledge_rank_from_xp(int(xp_sum[k]))
	return out


func life_effect(k: String, key: String) -> float:
	return float(DataDB.classes_doc.get("life_effects", {}).get(k, {}).get(key, 0.0)) * int(party_knowledge().get(k, 0))


func has_life_passive(pid: String) -> bool:
	for p in DataDB.classes_doc.get("four_passives", []):
		if p["id"] == pid:
			for k in p["req"].keys():
				if int(party_knowledge().get(k, 0)) < int(p["req"][k]):
					return false
			return true
	return false


func class_passive() -> Dictionary:
	return DataDB.class_row(class_id).get("passive", {}).get("effects", {})


# ================================================================ 장비 · 행장 · 탈것
func can_equip(id: String, slot: String = "") -> String:
	var row := DataDB.get_row(id)
	if row.is_empty():
		return "알 수 없는 아이템"
	if not has_item(id):
		return "보유하지 않음"
	var need := int(row.get("min_rank", row.get("acquire", {}).get("min_rank", 1)))
	if DataDB.sheet_of(id) == "02_equipment.json:items" and int(row.get("tier", 1)) >= 4:
		need = maxi(need, int(row.get("tier", 1)) - 1)
	if rank < need:
		return "신분 Rank %d 이상 필요" % need
	var cr: Array = row.get("class_restriction", [])
	if not cr.is_empty() and not (class_id in cr):
		return "%s 전용" % "/".join(PackedStringArray(cr.map(func(c): return DataDB.display_name(String(c)))))
	var rk: Dictionary = row.get("req_knowledge", {})
	for k in rk.keys():
		if int(party_knowledge().get(k, 0)) < int(rk[k]):
			return "지식 %s %d 필요" % [k, int(rk[k])]
	return ""


func slot_for(id: String) -> String:
	var row := DataDB.get_row(id)
	if DataDB.sheet_of(id) == "07_mounts.json:mounts":
		return "mount"
	var s := String(row.get("slot", ""))
	if s in ["accessory", "book"]:
		for a in ACC_SLOTS:
			if String(equipped.get(a, "")) == "":
				return a
		return "acc1"
	return s


func equip(id: String, slot: String = "") -> bool:
	if slot == "":
		slot = slot_for(id)
	var err := can_equip(id, slot)
	if err == "" and not (slot in EQUIP_SLOTS or slot in LIFE_SLOTS):
		err = "장착 불가 아이템"
	if err != "":
		note("장착 실패: " + err)
		return false
	for s in equipped.keys():  # 같은 아이템 중복 장착 방지
		if equipped[s] == id:
			equipped.erase(s)
	if slot in EQUIP_SLOTS:
		equipped[slot] = id
	else:
		life_gear[slot] = id
		if not gear_durability.has(id):
			gear_durability[id] = int(DataDB.get_row(id).get("durability", 999))
	note("%s 장착" % DataDB.display_name(id))
	hp = minf(hp, hp_max())
	stats_changed.emit()
	return true


func unequip(slot: String) -> void:
	equipped.erase(slot)
	life_gear.erase(slot)
	hp = minf(hp, hp_max())
	stats_changed.emit()


## 동행 동료의 짐 무게 가산 (동료는 스킬·지식·무게만 기여, 스탯은 합산하지 않음)
func companion_carry() -> float:
	var t := 0.0
	for cid in party:
		var row := DataDB.get_row(String(cid))
		if companions.get(cid, {}).get("captured", false):
			t += float(row.get("capture_profile", {}).get("companion_bonuses", {}).get("carry", 0))
		else:
			t += float(row.get("carry_bonus", 0))
		if awakened_companions.has(String(cid)):
			t += float(row.get("signature_bonus", {}).get("carry_bonus", 0.0))
	return t


func mounted() -> bool:
	return String(equipped.get("mount", "")) != "" and mount_stamina > 0.0


## 수계 통과 허가: 수상/비행 탈것 보유
func has_water_mount() -> bool:
	for id in inventory.keys():
		if DataDB.sheet_of(id) == "07_mounts.json:mounts" and String(DataDB.get_row(id).get("terrain", "")) in ["water", "air"]:
			return true
	return false


## 행장·서책 패시브·음식·필드 버프 전역 합산
func buff_totals() -> Dictionary:
	var sig := hash([life_gear, gear_durability, equipped, food_buff, field_statuses, knowledge, knowledge_xp, party, companions, heritage_state.size(), codex.size(), item_upgrades, item_mods, item_quality, equipped_passive_skills, awakened_companions])
	var hit = _memo_get("bt", sig)
	if hit != null:
		return hit.duplicate()
	var res := _buff_totals_calc()
	_memo_put("bt", sig, res)
	return res.duplicate()


func _buff_totals_calc() -> Dictionary:
	var total := {}
	for id in life_gear.values():
		if int(gear_durability.get(id, 1)) <= 0:
			continue
		_merge(total, DataDB.get_row(id).get("buffs", {}))
	for slot in ACC_SLOTS:
		var ps := String(DataDB.get_row(String(equipped.get(slot, ""))).get("passive_skill", ""))
		var eff: Dictionary = DataDB.skill(ps).get("effects", {})
		_merge(total, eff.get("passive", {}))
		if eff.has("field_reputation_gain"):
			_merge(total, {"reputation_gain": eff["field_reputation_gain"]})
	if not food_buff.is_empty():
		_merge(total, food_buff.get("buff", {}))
	for sid in field_statuses.keys():
		var r: Dictionary = DataDB.field_buffs.get(sid, DataDB.status_field.get(sid, {}))
		_merge(total, r)
	_merge(total, CodexSystem.bonus_totals())
	var pk := party_knowledge()
	for p in DataDB.classes_doc.get("four_passives", []):
		var ok := true
		for k in p.get("req", {}).keys():
			if int(pk.get(k, 0)) < int(p["req"][k]):
				ok = false
				break
		if ok:
			_merge(total, p.get("effects", {}))
	for pid in equipped_passive_skills:
		var ep := _equip_passive_row(String(pid))
		if not ep.is_empty():
			_merge(total, ep.get("effects", {}))
	for cid in party:
		if awakened_companions.has(String(cid)):
			_merge(total, DataDB.get_row(String(cid)).get("signature_bonus", {}))
	return total


func _merge(total: Dictionary, add: Dictionary) -> void:
	for k in add.keys():
		if typeof(add[k]) in [TYPE_INT, TYPE_FLOAT] and not (k in ["duration_battles", "days"]):
			if k.ends_with("_mult"):
				total[k] = float(total.get(k, 1.0)) * float(add[k])
			else:
				total[k] = float(total.get(k, 0.0)) + float(add[k])


# ================================================================ HP · 전투 스탯 (balance_sim.py hero_stats 미러)
func hp_max() -> float:
	var cd := DataDB.classes_doc
	var c := DataDB.class_row(class_id)
	var v := float(c.get("base", {}).get("hp", 100)) + (rank - 1) * float(cd.get("rank_growth", {}).get("hp", 15)) + permanent_hp
	for slot in EQUIP_SLOTS:
		var eid := String(equipped.get(slot, ""))
		if eid == "":
			continue
		var upg_mult := 1.0 + 0.10 * float(item_upgrades.get(eid, 0))
		v += float(DataDB.get_row(eid).get("stats", {}).get("hp", 0)) * upg_mult
		v += float(item_mods.get(eid, {}).get("stats", {}).get("hp", 0))
	var bt := buff_totals()
	v += float(bt.get("codex_flat_hp", 0.0))
	v *= 1.0 + float(bt.get("hp_pct", 0.0))
	return minf(v, float(cd.get("hp_cap", 250)))


func is_night() -> bool:
	var h := hour()
	var dh: Array = DataDB.overview.get("time", {}).get("day_hours", [5, 19])
	return h < int(dh[0]) or h >= int(dh[1])


func fatigue_stage() -> Dictionary:
	for s in DataDB.overview.get("survival", {}).get("fatigue_stages", []):
		if fatigue >= float(s["min"]) and fatigue <= float(s["max"]):
			return s
	return {}


func hero_combat_stats() -> Dictionary:
	var cd := DataDB.classes_doc
	var c := DataDB.class_row(class_id)
	var g: Dictionary = cd.get("rank_growth", {})
	var lv := rank - 1
	var s := {"id": "hero", "name": String(c.get("name", "주인공")), "kind": "human",
		"hp": hp_max(), "hp_now": hp, "atk": float(c["base"]["atk"]) + lv * float(g.get("atk", 3)),
		"def": float(c["base"]["def"]) + lv * float(g.get("def", 2)), "res": 0.0, "element": "none",
		"aff": String(c.get("affinity", "none")), "skills": [hero_basic_skill()],
		"crit": float(DataDB.overview.get("battle", {}).get("crit", {}).get("base_rate", 0.05)), "def_ignore": 0.0, "flat_red": 0.0,
		"damage_vs": class_passive().get("damage_vs", {}).duplicate(), "affinity_bonus": {}}
	var max_slots := active_skill_slots()
	for sid in equipped_active_skills:
		var asid := String(sid)
		if asid != "" and not (asid in s["skills"]) and s["skills"].size() < 1 + max_slots:
			s["skills"].append(asid)
	var shoe_v := 0.0
	for slot in EQUIP_SLOTS:
		var id := String(equipped.get(slot, ""))
		if id == "" or slot == "mount":
			continue
		var it := DataDB.get_row(id)
		var st: Dictionary = it.get("stats", {})
		var upg_mult := 1.0 + 0.10 * float(item_upgrades.get(id, 0))
		var mod_st: Dictionary = item_mods.get(id, {}).get("stats", {})
		for k in ["atk", "def", "res", "crit", "def_ignore", "flat_red"]:
			var base_v := float(st.get(k, 0.0))
			if k in ["atk", "def", "res"]:
				base_v *= upg_mult
			s[k] = float(s.get(k, 0.0)) + base_v + float(mod_st.get(k, 0.0))
		if slot == "shoes":
			shoe_v = float(st.get("spd", 0)) * upg_mult + float(mod_st.get("spd", 0.0))
		if slot == "weapon":
			s["element"] = String(it.get("element", "none"))
			if String(it.get("affinity", "none")) != "none":
				s["aff"] = String(it["affinity"])
			for k in it.get("affinity_bonus", {}).keys():
				s["affinity_bonus"][k] = float(s["affinity_bonus"].get(k, 0.0)) + float(it["affinity_bonus"][k])
			var gsk: Dictionary = it.get("granted_skills", {})
			if gsk.has("active"):
				var gs_act := String(gsk["active"])
				if (gs_act in equipped_active_skills) and not (gs_act in s["skills"]):
					s["skills"].append(gs_act)
		var ps := String(it.get("passive_skill", it.get("granted_skills", {}).get("passive", "")))
		for k in DataDB.skill(ps).get("effects", {}).get("passive", {}).get("damage_vs", {}).keys():
			s["damage_vs"][k] = float(s["damage_vs"].get(k, 0.0)) + float(DataDB.skill(ps)["effects"]["passive"]["damage_vs"][k])
	var b := buff_totals()
	s["crit"] = float(s["crit"]) + float(b.get("crit", 0.0))
	s["def_ignore"] = float(s["def_ignore"]) + float(b.get("def_ignore", 0.0))
	for pid in equipped_passive_skills:
		var dvp: Dictionary = _equip_passive_row(String(pid)).get("effects", {}).get("damage_vs", {})
		for k in dvp.keys():
			s["damage_vs"][k] = float(s["damage_vs"].get(k, 0.0)) + float(dvp[k])
	for p in DataDB.classes_doc.get("four_passives", []):
		if has_life_passive(String(p.get("id", ""))):
			var dv: Dictionary = p.get("effects", {}).get("damage_vs", {})
			for k in dv.keys():
				s["damage_vs"][k] = float(s["damage_vs"].get(k, 0.0)) + float(dv[k])
	var mid := String(equipped.get("mount", ""))
	var v_mount := float(DataDB.get_row(mid).get("v_mount", 0)) if mounted() else shoe_v
	var fs := fatigue_stage()
	var env := Balance.combat_env(weather, is_night())
	var mv := (float(DataDB.overview.get("movement", {}).get("v_base", 80.0)) + v_mount) * env
	var scale := float(DataDB.overview.get("battle", {}).get("hero_combat_scale", 1.25))
	s["move_speed"] = mv
	s["combat_speed"] = mv * scale
	s["shoe_combat_speed"] = 0.0 if mounted() else shoe_v * env * scale
	s["speed_bonus"] = (float(DataDB.get_row(mid).get("spd_bonus", 0.0)) if mounted() else 0.0) + float(b.get("spd_bonus", 0.0))
	s["gauge_rate_mod"] = float(fs.get("gauge_rate", 0.0))
	s["ap_penalty"] = -int(fs.get("start_ap", 0))
	s["knowledge"] = party_knowledge()
	s["atk"] = float(s["atk"]) * (1.0 + float(b.get("atk_pct", 0.0))) * (float(DataDB.overview.get("survival", {}).get("starve_atk_mult", 0.5)) if satiety <= 0.0 else 1.0)
	s["def"] = float(s["def"]) * (1.0 + float(b.get("def_pct", 0.0)) + float(fs.get("def_pct", 0.0)))
	s["res"] = float(s["res"]) + float(b.get("res_all", 0.0))
	return s


## (구) 동료 개별 전투원 스탯 — 동료 통합 전투 전환 후 사용하지 않음. 도감·정보 표시용으로만 유지
func companion_combat_stats(cid: String) -> Dictionary:
	var info: Dictionary = companions.get(cid, {})
	var row := DataDB.get_row(cid)
	var star := int(info.get("star", 1))
	var sm := 1.0 + float(DataDB.overview.get("barracks", {}).get("star_stat_per_level", 0.08)) * (star - 1)
	var env := Balance.combat_env(weather, is_night())
	var s: Dictionary
	if info.get("captured", false):  # 포획 몬스터 동료
		var e := Combatant.enemy_stats(row)
		var ratio := float(DataDB.overview.get("capture", {}).get("captured_stat_ratio", 0.8))
		s = {"id": cid, "name": String(row.get("name", cid)), "kind": e["kind"], "aff": e["aff"], "element": e["element"],
			"hp": float(e["hp"]) * ratio * sm, "atk": float(e["atk"]) * ratio * sm, "def": float(e["def"]) * ratio * sm, "res": 0.0,
			"skills": e["skills"], "knowledge": {}, "move_speed": float(row.get("speed", 90)) * env,
			"combat_speed": float(row.get("speed", 90)) * env * float(DataDB.overview.get("battle", {}).get("companion_combat_scale", 1.2))}
	else:
		s = {"id": cid, "name": String(row.get("name", cid)), "kind": "human", "aff": String(row.get("yu_bul_seon_type", "none")),
			"element": String(row.get("element", "none")), "hp": float(row.get("hp", 100)) * sm, "atk": float(row.get("atk", 15)) * sm,
			"def": float(row.get("def", 10)) * sm, "res": float(row.get("res", 0.0)), "skills": row.get("skills", []),
			"knowledge": row.get("knowledge", {}).duplicate(), "move_speed": float(row.get("speed", 88)) * env,
			"combat_speed": float(row.get("speed", 88)) * env * float(DataDB.overview.get("battle", {}).get("companion_combat_scale", 1.2))}
	var b := buff_totals()
	s["crit"] = float(s["crit"]) + float(b.get("crit", 0.0))
	s["def_ignore"] = float(s["def_ignore"]) + float(b.get("def_ignore", 0.0))
	for pid in equipped_passive_skills:
		var dvp: Dictionary = _equip_passive_row(String(pid)).get("effects", {}).get("damage_vs", {})
		for k in dvp.keys():
			s["damage_vs"][k] = float(s["damage_vs"].get(k, 0.0)) + float(dvp[k])
	for p in DataDB.classes_doc.get("four_passives", []):
		if has_life_passive(String(p.get("id", ""))):
			var dv: Dictionary = p.get("effects", {}).get("damage_vs", {})
			for k in dv.keys():
				s["damage_vs"][k] = float(s["damage_vs"].get(k, 0.0)) + float(dv[k])
	s["hp"] = float(s["hp"]) * (1.0 + float(b.get("hp_pct", 0.0)))
	if info.has("hp"):
		s["hp_now"] = minf(float(info["hp"]), float(s["hp"]))
	s["atk"] = float(s["atk"]) * (1.0 + float(b.get("atk_pct", 0.0)))
	s["def"] = float(s["def"]) * (1.0 + float(b.get("def_pct", 0.0)))
	s["res"] = float(s["res"]) + float(b.get("res_all", 0.0))
	return s


## 동료 통합 전투: 전장에는 주인공 1명. 동행 동료의 스킬을 주인공 목록에 합치고(숙련 보정), 동료 수만큼 AP 상한·충전 가산.
## 동료가 기여하는 것은 ①스킬 ②지식(party_knowledge) ③짐 무게(companion_carry) 뿐이며 스탯은 합산하지 않는다.
func party_combat_stats() -> Array:
	var s := hero_combat_stats()
	var pm := Balance.party_merge()
	var excl: Array = pm.get("exclude_companion_skills", ["sk_basic_strike"])
	var comp := {}
	for cid in party:
		var c := String(cid)
		var row := DataDB.get_row(c)
		var info: Dictionary = companions.get(c, {})
		var mult := Balance.companion_skill_mult(CompanionSystem.tier_of(c), int(info.get("star", 1)))  # 현재(승급) 등급
		var sk := CompanionSystem.selected_skill(c)
		if sk != "" and not (sk in excl) and not (sk in s["skills"]):
			s["skills"].append(sk)
			comp[sk] = {"cid": c, "name": String(row.get("name", c)), "mult": mult}
	s["comp_skills"] = comp
	s["n_companions"] = party.size()
	return [s]


## 전투 종료 후 HP 반영
func sync_after_battle(engine: CTBEngine) -> void:
	for c in engine.allies:
		if c.id == "hero":
			hp = maxf(1.0, c.hp)
	for id in engine.items.keys():
		var used := count(id) - int(engine.items[id])
		if used > 0:
			remove_item(id, used)
	if engine.money_spent > 0:
		money = maxi(0, money - engine.money_spent)
	stats_changed.emit()


# ================================================================ 음식 도핑
func apply_food_buff(buff: Dictionary) -> void:
	food_buff = {"buff": buff.duplicate(), "battles": int(buff.get("duration_battles", 1))}
	stats_changed.emit()


func tick_battle_buffs() -> void:
	if food_buff.is_empty():
		return
	food_buff["battles"] = int(food_buff["battles"]) - 1
	if int(food_buff["battles"]) <= 0:
		food_buff = {}
		note("음식 도핑 효과가 사라졌습니다.")
	stats_changed.emit()


# ================================================================ 시간 · 날씨 · 절기
func day() -> int:
	return int(minutes / 1440) + 1


func hour() -> int:
	return int((minutes % 1440) / 60)


func clock_text() -> String:
	return "%d일차 %02d:%02d" % [day(), hour(), minutes % 60]


func solar_term_index() -> int:
	var per := int(DataDB.overview.get("time", {}).get("days_per_term", 15))
	return int((day() - 1) / per) % 24


func solar_term() -> String:
	return SOLAR_TERMS[solar_term_index()]


func season() -> int:  ## 0 봄 1 여름 2 가을 3 겨울 (입춘 시작)
	return int(solar_term_index() / 6)


func year() -> int:
	var per := int(DataDB.overview.get("time", {}).get("days_per_term", 15))
	return int((day() - 1) / (per * 24)) + 1


## 시간 경과 — 날이 바뀌면 일일 처리(날씨·일급·파견·상태 만료·이벤트 기한 등)
func advance_minutes(m: int) -> void:
	var d0 := day()
	minutes += maxi(0, m)
	for sid in field_statuses.keys():
		if int(field_statuses[sid]) <= minutes:
			field_statuses.erase(sid)
			note("%s 상태가 풀렸습니다." % DataDB.field_buffs.get(sid, DataDB.status_field.get(sid, {})).get("name", sid))
	for d in range(d0 + 1, day() + 1):
		_on_new_day(d)
	stats_changed.emit()


func _on_new_day(d: int) -> void:
	_roll_weather()
	CompanionSystem.daily(d)
	EventSystem.daily(d)
	SideSystems.daily(d)
	MarketEventSystem.daily(d)
	day_passed.emit(d)


func _roll_weather() -> void:
	var clim := String(DataDB.get_row(current_region).get("climate", "temperate"))
	var table: Array = DataDB.overview.get("weather_table", {}).get(clim, [])
	if table.is_empty():
		weather = "clear"
		return
	var probs: Dictionary = table[season()]
	var r := rng.randf()
	var acc := 0.0
	weather = "clear"
	for k in probs.keys():
		acc += float(probs[k])
		if r <= acc:
			weather = String(k)
			break


func add_field_status(sid: String, days: float) -> void:
	field_statuses[sid] = minutes + int(days * 1440)
	var r: Dictionary = DataDB.field_buffs.get(sid, DataDB.status_field.get(sid, {}))
	note("%s 상태 (%.0f일)" % [r.get("name", sid), days])
	stats_changed.emit()


func cure_field(ids: Array) -> void:
	for sid in ids:
		if field_statuses.has(sid) and DataDB.status_field.has(sid):
			field_statuses.erase(sid)
			note("%s 완치" % DataDB.status_field[sid].get("name", sid))
	stats_changed.emit()


func diseases() -> Array:
	return field_statuses.keys().filter(func(k): return DataDB.status_field.has(k))


# ================================================================ 발견 · 도감
func node_visible(node_id: String) -> bool:
	var n := DataDB.get_row(node_id)
	# v3: 지도 안개 없음(산·강·길은 처음부터 다 보임). 거점은 공개 거점만 바로 보이고 은닉지는 '?' → 발견(HiddenSystem)
	return not n.get("hidden", false) or discovered.has(node_id)


## 지금 서 있는 지도 좌표: 들판이면 field_pos, 아니면 현재 거점 위치
func here_pos() -> Vector2:
	return field_pos if field_pos != Vector2.INF else DataDB.node_pos(current_node)


func in_field() -> bool:
	return field_pos != Vector2.INF


func discover(node_id: String) -> void:
	if discovered.has(node_id):
		return
	discovered[node_id] = true
	note("숨은 장소 발견: %s" % DataDB.display_name(node_id))
	stats_changed.emit()


func is_landmark_unlocked(lm_id: String) -> bool:
	return unlocked_landmarks.has(lm_id)


func is_landmark_visited(lm_id: String) -> bool:
	return visited_landmarks.has(lm_id)


func unlock_landmark(lm_id: String, reason: String = "") -> bool:
	if lm_id == "" or unlocked_landmarks.has(lm_id):
		return false
	unlocked_landmarks[lm_id] = true
	flags["lm_unlocked:" + lm_id] = true
	var lm := DataDB.landmark(lm_id)
	var nm := String(lm.get("name", lm_id))
	if reason != "":
		note("【명소 해금】 %s — %s" % [nm, reason])
	else:
		note("【새 명소 발견】 %s" % nm)
	stats_changed.emit()
	return true


func visit_landmark(lm_id: String) -> bool:
	if lm_id == "":
		return false
	var first := not visited_landmarks.has(lm_id)
	unlocked_landmarks[lm_id] = true
	visited_landmarks[lm_id] = true
	flags["lm_unlocked:" + lm_id] = true
	flags["lm_visited:" + lm_id] = true
	if first:
		stats_changed.emit()
	return first


## 도감 3중 분류 [역사]/[설화]/[창작]
func codex_add(entry_id: String, lore: String) -> void:
	if codex.has(entry_id):
		return
	var cat := "역사"
	if lore == "물산":
		cat = "물산"
	elif "설화" in lore:
		cat = "설화"
	elif "창작" in lore:
		cat = "창작"
	codex[entry_id] = {"cat": cat, "day": day()}
	note("도감 등록 [%s] %s" % [cat, DataDB.display_name(entry_id)])


# ================================================================ 동료 편성(세부는 CompanionSystem)
func recruit(cid: String, captured := false) -> void:
	CompanionSystem.add_companion(cid, captured)


# ================================================================ 저장/불러오기 (주막 전용)
func can_save_here() -> String:
	var n := DataDB.get_row(current_node)
	var city_only: bool = bool(DataDB.overview.get("save", {}).get("city_inn_only", false))
	if not inside_node or not ("jumak" in n.get("facilities", [])):
		return "여정 기록은 주막(온돌방)에서만 가능합니다."
	if city_only and String(n.get("type", "")) != "city":
		return "여정 기록은 대도시 주막(온돌방)에서만 가능합니다."
	return ""


const SAVE_FIELDS := ["class_id", "reputation", "money", "rank", "hp", "fatigue", "satiety", "permanent_hp", "current_region",
	"current_node", "inside_node", "minutes", "weather", "inventory", "freshness", "equipped", "life_gear", "gear_durability",
	"mount_stamina", "knowledge", "knowledge_xp", "companions", "party", "barracks", "dispatch", "field_statuses", "discovered", "sighted", "rumors",
	"visited_nodes", "heritage_state", "investigate_retry", "town_dev", "active_quests", "completed_quests",
	"mojak_unlocked", "trade_cargo", "events_state", "bounties", "bounty_refresh_day", "hwacheop", "takbon", "seasonal_done",
	"codex", "market_cycle", "food_buff", "auto_eat", "substitute_mode", "scenario_id", "hero_name", "tutorial_id", "tutorial_step", "counters", "last_checkpoint", "province_rep", "ending_seen", "walked_edges", "flags",
	"price_ledger", "market_booms", "rival_state", "expedition_posts", "banter_seen", "road_event_cd",
	"unlocked_landmarks", "visited_landmarks", "landmark_cooldowns", "item_quality", "item_mods", "item_upgrades",
	"unlocked_quests", "daily_limits", "learned_skills",
	"completed_lessons", "awakened_companions", "equipped_active_skills", "learned_passives", "equipped_passive_skills", "companion_active_skill"]
const INT_FIELDS := ["reputation", "money", "rank", "permanent_hp", "minutes", "bounty_refresh_day", "tutorial_step", "road_event_cd"]
const SAVE_VERSION := 3
## 세이브 호환: 데이터 개편으로 바뀐 id (옛 세이브 → 새 id)
const ID_MIGRATION := {"sp_inje_hwangtae": "sp_chuncheon_jat"}


func serialize_state(checkpoint := false) -> Dictionary:
	last_checkpoint = current_node
	var d := {}
	for k in SAVE_FIELDS:
		d[k] = get(k)
	d["save_version"] = SAVE_VERSION
	counters["save"] = int(counters.get("save", 0)) + 1
	d["counters"] = counters
	d["seasonal_buff"] = DataDB.field_buffs.get("BUFF_SEASONAL", {})  # [H7] 세시풍속 버프 정의도 저장
	return d


func deserialize_state(d: Dictionary) -> bool:
	_reset_transient()
	sighted = {}
	rumors = {}
	price_ledger = {}
	market_booms = []
	rival_state = {}
	expedition_posts = {}
	banter_seen = {}
	road_event_cd = 0
	unlocked_landmarks = {}
	visited_landmarks = {}
	landmark_cooldowns = {}
	item_quality = {}
	item_mods = {}
	item_upgrades = {}
	unlocked_quests = {}
	daily_limits = {}
	learned_skills = []
	completed_lessons = {}
	awakened_companions = {}
	equipped_active_skills = []
	learned_passives = []
	equipped_passive_skills = []
	companion_active_skill = {}
	for k in d.keys():
		if k in INT_FIELDS:
			set(k, int(d[k]))
		elif k in SAVE_FIELDS:
			set(k, d[k])
	for cid in companions.keys():
		if typeof(companions[cid]) == TYPE_DICTIONARY and not companions[cid].has("bond"):
			companions[cid]["bond"] = 0
	if equipped_active_skills.is_empty():
		var cls_s: Array = DataDB.class_row(class_id).get("skills", [])
		for i in range(1, cls_s.size()):
			if equipped_active_skills.size() < active_skill_slots():
				equipped_active_skills.append(String(cls_s[i]))
	if learned_passives.is_empty():
		for ep in DataDB.classes_doc.get("equip_passives", []):
			if bool(ep.get("default", false)):
				var pid := String(ep["id"])
				learned_passives.append(pid)
				if equipped_passive_skills.size() < passive_skill_slots():
					equipped_passive_skills.append(pid)
	# JSON 은 정수를 float 로 복원하므로 수량 정규화 + 옛 세이브 id 이전
	var inv := {}
	for id in inventory.keys():
		var nid := String(ID_MIGRATION.get(id, id))
		if DataDB.has(nid):
			inv[nid] = int(inv.get(nid, 0)) + int(inventory[id])
		else:
			note("세이브 호환: 사라진 아이템 %s ×%d 을(를) 정리했습니다." % [id, int(inventory[id])])
	inventory = inv
	for k in counters.keys():
		counters[k] = int(counters[k])
	if int(d.get("save_version", 1)) < SAVE_VERSION:
		note("이전 버전 세이브를 불러왔습니다(v%d → v%d)." % [int(d.get("save_version", 1)), SAVE_VERSION])
	current_node = last_checkpoint if last_checkpoint != "" else current_node
	current_region = DataDB.region_of_node(current_node)
	inside_node = true
	field_pos = Vector2.INF
	var sb: Dictionary = d.get("seasonal_buff", {})  # [H7] 세시풍속 버프 정의 복원(만료는 field_statuses 가 들고 있음)
	if not sb.is_empty() and field_statuses.has("BUFF_SEASONAL"):
		DataDB.field_buffs["BUFF_SEASONAL"] = sb
	EventSystem.rebuild_runtime_links()  # [H7] 진행 중 봉쇄 이벤트의 우회로 다시 놓기
	stats_changed.emit()
	node_changed.emit(current_node)
	note("여정을 불러왔습니다 — %s 주막" % DataDB.display_name(current_node))
	return true


func save_game(checkpoint := false) -> bool:
	var err := can_save_here()
	if err != "":
		note(err)
		return false
	var d := serialize_state(checkpoint)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:  # [H6] 쓰기 실패(권한·디스크) 시 크래시 대신 안내
		push_error("save_game failed: %s" % error_string(FileAccess.get_open_error()))
		note("저장에 실패했습니다.")
		return false
	f.store_string(JSON.stringify(d, "\t"))
	note("여정 기록 완료%s" % (" (자동 체크포인트)" if checkpoint else ""))
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_game() -> bool:
	if not has_save():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	return deserialize_state(d)
