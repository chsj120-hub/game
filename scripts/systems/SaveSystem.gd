class_name SaveSystem
extends RefCounted
## 저장·불러오기 (GameState 에서 분리). 상태는 GameState 가 가진다.


static func can_save_here() -> String:
	var n := DataDB.get_row(GameState.current_node)
	if not GameState.inside_node or not ("jumak" in n.get("facilities", [])):
		return "여정 기록은 주막(온돌방)에서만 가능합니다."
	return ""


static func serialize_state(checkpoint := false) -> Dictionary:
	GameState.last_checkpoint = GameState.current_node
	var d := {}
	for k in GameState.SAVE_FIELDS:
		d[k] = GameState.get(k)
	d["save_version"] = GameState.SAVE_VERSION
	GameState.counters["save"] = int(GameState.counters.get("save", 0)) + 1
	d["counters"] = GameState.counters
	d["seasonal_buff"] = DataDB.field_buffs.get("BUFF_SEASONAL", {})  # [H7] 세시풍속 버프 정의도 저장
	return d


static func deserialize_state(d: Dictionary) -> bool:
	GameState._reset_transient()
	GameState.sighted = {}
	GameState.bestiary = {}
	GameState.rumors = {}
	GameState.price_ledger = {}
	GameState.market_booms = []
	GameState.rival_state = {}
	GameState.expedition_posts = {}
	GameState.banter_seen = {}
	GameState.road_event_cd = 0
	GameState.unlocked_landmarks = {}
	GameState.visited_landmarks = {}
	GameState.landmark_cooldowns = {}
	GameState.item_quality = {}
	GameState.item_mods = {}
	GameState.item_upgrades = {}
	GameState.unlocked_quests = {}
	GameState.daily_limits = {}
	GameState.learned_skills = []
	GameState.completed_lessons = {}
	GameState.awakened_companions = {}
	GameState.equipped_active_skills = []
	GameState.learned_passives = []
	GameState.equipped_passive_skills = []
	GameState.companion_active_skill = {}
	GameState.tracked_quest_id = ""
	GameState.caravan_level = 0
	GameState.home_node = ""
	GameState.outpost_lv = 0
	GameState.dev_aid = {}
	GameState.branches = {}
	GameState.ng_cycle = 1
	GameState.ng_perks = []
	GameState.legacy_items = {}
	GameState.visited_trade_hubs = {}
	GameState.board_commissions = []
	GameState.board_refresh_day = 0
	for k in d.keys():
		if k in GameState.INT_FIELDS:
			GameState.set(k, int(d[k]))
		elif k in GameState.SAVE_FIELDS:
			GameState.set(k, d[k])
	for cid in GameState.companions.keys():
		if typeof(GameState.companions[cid]) == TYPE_DICTIONARY and not GameState.companions[cid].has("bond"):
			GameState.companions[cid]["bond"] = 0
	if GameState.equipped_active_skills.is_empty():
		var cls_s: Array = DataDB.class_row(GameState.class_id).get("skills", [])
		for i in range(1, cls_s.size()):
			if GameState.equipped_active_skills.size() < GameState.active_skill_slots():
				GameState.equipped_active_skills.append(String(cls_s[i]))
	if GameState.learned_passives.is_empty():
		for ep in DataDB.classes_doc.get("equip_passives", []):
			if bool(ep.get("default", false)):
				var pid := String(ep["id"])
				GameState.learned_passives.append(pid)
				if GameState.equipped_passive_skills.size() < GameState.passive_skill_slots():
					GameState.equipped_passive_skills.append(pid)
	# JSON 은 정수를 float 로 복원하므로 수량 정규화 + 옛 세이브 id 이전
	var inv := {}
	for id in GameState.inventory.keys():
		var nid := String(GameState.ID_MIGRATION.get(id, id))
		if DataDB.has(nid):
			inv[nid] = int(inv.get(nid, 0)) + int(GameState.inventory[id])
		else:
			GameState.note("세이브 호환: 사라진 아이템 %s ×%d 을(를) 정리했습니다." % [id, int(GameState.inventory[id])])
	GameState.inventory = inv
	for k in GameState.counters.keys():
		GameState.counters[k] = int(GameState.counters[k])
	if int(d.get("save_version", 1)) < GameState.SAVE_VERSION:
		GameState.note("이전 버전 세이브를 불러왔습니다(v%d → v%d)." % [int(d.get("save_version", 1)), GameState.SAVE_VERSION])
	GameState.current_node = GameState.last_checkpoint if GameState.last_checkpoint != "" else GameState.current_node
	GameState.current_region = DataDB.region_of_node(GameState.current_node)
	GameState.inside_node = true
	GameState.visited_trade_hubs[GameState.current_node] = true
	GameState.field_pos = Vector2.INF
	var sb: Dictionary = d.get("seasonal_buff", {})  # [H7] 세시풍속 버프 정의 복원(만료는 field_statuses 가 들고 있음)
	if not sb.is_empty() and GameState.field_statuses.has("BUFF_SEASONAL"):
		DataDB.field_buffs["BUFF_SEASONAL"] = sb
	EventSystem.rebuild_runtime_links()  # [H7] 진행 중 봉쇄 이벤트의 우회로 다시 놓기
	GameState.stats_changed.emit()
	GameState.node_changed.emit(GameState.current_node)
	GameState.note("여정을 불러왔습니다 — %s 주막" % DataDB.display_name(GameState.current_node))
	return true


static func save_game(checkpoint := false) -> bool:
	var err := GameState.can_save_here()
	if err != "":
		GameState.note(err)
		return false
	var d := GameState.serialize_state(checkpoint)
	var f := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
	if f == null:  # [H6] 쓰기 실패(권한·디스크) 시 크래시 대신 안내
		push_error("save_game failed: %s" % error_string(FileAccess.get_open_error()))
		GameState.note("저장에 실패했습니다.")
		return false
	f.store_string(JSON.stringify(d, "\t"))
	GameState.note("여정 기록 완료%s" % (" (자동 체크포인트)" if checkpoint else ""))
	return true


static func has_save() -> bool:
	return FileAccess.file_exists(GameState.SAVE_PATH)


static func load_game() -> bool:
	if not GameState.has_save():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(GameState.SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	return GameState.deserialize_state(d)
