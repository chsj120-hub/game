class_name SaveSystem
extends RefCounted
## 저장·불러오기 (GameState 에서 분리). 상태는 GameState 가 가진다.


static func can_save_here() -> String:
	var n := DataDB.get_row(GameState.current_node)
	if not GameState.inside_node or not ("jumak" in n.get("facilities", [])):
		return "여정 기록은 주막(온돌방)에서만 가능합니다."
	return ""


static func serialize_state(checkpoint := false) -> Dictionary:
	var prev_cp := GameState.last_checkpoint
	var next_saves := int(GameState.counters.get("save", 0)) + 1
	var d := {}
	for k in GameState.SAVE_FIELDS:
		d[k] = GameState.get(k)
	d["last_checkpoint"] = GameState.current_node
	d["save_version"] = GameState.SAVE_VERSION
	var c_copy: Dictionary = GameState.counters.duplicate(true)
	c_copy["save"] = next_saves
	d["counters"] = c_copy
	d["seasonal_buff"] = DataDB.field_buffs.get("BUFF_SEASONAL", {})  # [H7] 세시풍속 버프 정의도 저장
	if checkpoint:
		d["_checkpoint"] = true
	return d


static func _type_ok(cur: Variant, val: Variant) -> bool:
	var ct := typeof(cur)
	var vt := typeof(val)
	if ct == vt:
		return true
	if ct == TYPE_FLOAT and vt == TYPE_INT:
		return true
	if ct == TYPE_INT and vt == TYPE_FLOAT:
		return true
	return false


static func deserialize_state(d: Dictionary) -> bool:
	if typeof(d) != TYPE_DICTIONARY:
		return false
	var raw_cls := String(d.get("class_id", "cls_eosa"))
	if DataDB.class_row(raw_cls).is_empty():
		raw_cls = "cls_eosa"
	var raw_scen := String(d.get("scenario_id", ""))
	if raw_scen != "" and DataDB.get_row(raw_scen).is_empty():
		raw_scen = ""
	# 92개 SAVE_FIELDS 전체를 먼저 깨끗한 기본값으로 초기화(이전 세션 상태 누수 차단)
	NewGameSetup.new_game(raw_cls, raw_scen)
	GameState.last_checkpoint = ""
	for k in d.keys():
		if not (k in GameState.SAVE_FIELDS):
			continue
		var val = d[k]
		if k in GameState.INT_FIELDS:
			if typeof(val) in [TYPE_INT, TYPE_FLOAT]:
				GameState.set(k, int(val))
		else:
			var cur = GameState.get(k)
			if not _type_ok(cur, val):
				continue
			if typeof(cur) == TYPE_FLOAT:
				GameState.set(k, float(val))
			elif typeof(val) in [TYPE_DICTIONARY, TYPE_ARRAY]:
				GameState.set(k, val.duplicate(true))
			else:
				GameState.set(k, val)
	if DataDB.class_row(GameState.class_id).is_empty():
		GameState.class_id = raw_cls
	# legacy_items 스키마·경로 화이트리스트 정제 (임의 리소스 로드 차단)
	var safe_legacy := {}
	if typeof(GameState.legacy_items) == TYPE_DICTIONARY:
		for lk in GameState.legacy_items.keys():
			var clean_h := NewGamePlusSystem.sanitize_heirloom(GameState.legacy_items[lk])
			if not clean_h.is_empty():
				safe_legacy[String(clean_h["id"])] = clean_h
	GameState.legacy_items = safe_legacy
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
	var target_node := GameState.last_checkpoint if GameState.last_checkpoint != "" else GameState.current_node
	if not DataDB.has(target_node):
		target_node = String(DataDB.get_row("MAP_02").get("hub", "ND_02_CITY_HANYANGGYEONGJO"))
	GameState.current_node = target_node
	GameState.last_checkpoint = target_node
	GameState.current_region = DataDB.region_of_node(GameState.current_node)
	GameState.inside_node = true
	GameState.visited_trade_hubs[GameState.current_node] = true
	GameState.field_pos = Vector2.INF
	var raw_sb = d.get("seasonal_buff", {})  # [H7] 세시풍속 버프 정의 복원(만료는 field_statuses 가 들고 있음)
	if typeof(raw_sb) == TYPE_DICTIONARY and not (raw_sb as Dictionary).is_empty() and GameState.field_statuses.has("BUFF_SEASONAL"):
		DataDB.field_buffs["BUFF_SEASONAL"] = (raw_sb as Dictionary).duplicate(true)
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
	var tmp_path := GameState.SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:  # [H6] 쓰기 실패(권한·디스크) 시 크래시 대신 안내
		push_error("save_game failed: %s" % error_string(FileAccess.get_open_error()))
		GameState.note("저장에 실패했습니다.")
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	var ren := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(GameState.SAVE_PATH))
	if ren != OK:
		# 폴백 직접 쓰기
		var f2 := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
		if f2 == null:
			GameState.note("저장에 실패했습니다.")
			return false
		f2.store_string(JSON.stringify(d, "\t"))
		f2.close()
	GameState.last_checkpoint = GameState.current_node
	GameState.counters["save"] = int(GameState.counters.get("save", 0)) + 1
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
