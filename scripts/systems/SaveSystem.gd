class_name SaveSystem
extends RefCounted
## 저장·불러오기 (GameState 에서 분리). 상태는 GameState 가 가진다.


static func can_save_here() -> String:
	var n := DataDB.get_row(GameState.current_node)
	if not GameState.inside_node or not ("jumak" in n.get("facilities", [])):
		return "여정 기록은 주막(온돌방)에서만 가능합니다."
	return ""


static func serialize_state(checkpoint := false) -> Dictionary:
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


## 세이브 딕셔너리가 쓸 만한지 미리 본다. 비어 있거나 핵심 칸이 없으면 이유를 돌려주고, 정상이면 "".
## (불러오기 도중 새 게임으로 초기화되기 전에 걸러야 기존 진행을 지키지 않는다)
static func validate(d: Variant) -> String:
	if typeof(d) != TYPE_DICTIONARY:
		return "저장 파일 형식이 올바르지 않습니다."
	var dd: Dictionary = d
	if dd.is_empty():
		return "저장 파일이 비어 있습니다."
	if typeof(dd.get("class_id", null)) != TYPE_STRING or String(dd["class_id"]) == "":
		return "저장 파일에 주인공 정보가 없습니다."
	if typeof(dd.get("save_version", null)) not in [TYPE_INT, TYPE_FLOAT]:
		return "저장 파일 버전 정보가 없습니다."
	for k in ["inventory", "equipped", "companions", "flags"]:
		if dd.has(k) and typeof(dd[k]) != TYPE_DICTIONARY:
			return "저장 파일의 %s 항목이 손상되었습니다." % k
	for k in ["party"]:
		if dd.has(k) and typeof(dd[k]) != TYPE_ARRAY:
			return "저장 파일의 %s 항목이 손상되었습니다." % k
	return ""


static func deserialize_state(d: Dictionary) -> bool:
	if validate(d) != "":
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
	SeaSystem.unequip_boats()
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
	for id in GameState.stash.keys():  # 거점 보관함도 정수로 되돌리고, 사라진 물건은 치운다
		if DataDB.has(String(id)):
			GameState.stash[id] = int(GameState.stash[id])
		else:
			GameState.stash.erase(id)
			GameState.stash_fresh.erase(id)
			GameState.stash_meta.erase(id)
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
	var err_w := _write_safely(JSON.stringify(d, "\t"))
	if err_w != "":
		push_error("save_game failed: " + err_w)
		GameState.note("저장에 실패했습니다 — 기존 기록은 그대로 두었습니다. (%s)" % err_w)
		return false
	GameState.last_checkpoint = GameState.current_node
	GameState.bump("save")  # 저장 횟수를 보는 화면(튜토리얼 등)에 알린다
	GameState.note("여정 기록 완료%s" % (" (자동 체크포인트)" if checkpoint else ""))
	return true


const QUICK_PATH := "user://save_test.json"
const DEMO_PATH := "user://save_demo.json"


## 빠른 테스트 중에는 실제 여정을 덮지 않도록 다른 파일에 쓴다
static func save_path() -> String:
	if DemoMode.on():
		return DEMO_PATH
	return QUICK_PATH if QuickStart.on() else GameState.SAVE_PATH


static func backup_path() -> String:
	return save_path() + ".bak"


## 임시 파일에 쓰고 → 다시 읽어 검증하고 → 기존 저장을 .bak 으로 남긴 뒤 교체한다. 어느 단계든 실패하면 기존 저장은 건드리지 않고 이유를 돌려준다(성공은 "").
static func _write_safely(text: String) -> String:
	var tmp_path := save_path() + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return error_string(FileAccess.get_open_error())
	var wrote := f.store_string(text)
	f.flush()
	f.close()
	if not wrote:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return "쓰기 실패(디스크 공간 확인)"
	if validate(_parse_file(tmp_path)) != "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return "저장 내용 검증 실패"
	var real := ProjectSettings.globalize_path(save_path())
	var bak := ProjectSettings.globalize_path(backup_path())
	if FileAccess.file_exists(save_path()):
		# 지금 저장이 온전할 때만 백업으로 올린다(손상본으로 좋은 백업을 덮지 않는다)
		if validate(_parse_file(save_path())) == "":
			DirAccess.copy_absolute(real, bak)
	var tmp_real := ProjectSettings.globalize_path(tmp_path)
	if DirAccess.rename_absolute(tmp_real, real) != OK:
		if DirAccess.copy_absolute(tmp_real, real) != OK:
			return "저장 파일 교체 실패"
		DirAccess.remove_absolute(tmp_real)
	return ""


## 파일을 읽어 JSON 으로 푼다. 깨진 파일이어도 오류 로그 없이 null
static func _parse_file(path: String) -> Variant:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return j.data


static func has_save() -> bool:
	return FileAccess.file_exists(save_path()) or FileAccess.file_exists(backup_path())


static func _read_valid(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = _parse_file(path)
	if validate(d) != "":
		return {}
	return d


## 불러오기: 본 파일이 손상됐으면 .bak 으로 복구를 시도한다. 둘 다 안 되면 아무 상태도 바꾸지 않고 false.
static func load_game() -> bool:
	if not GameState.has_save():
		return false
	var d := _read_valid(save_path())
	if d.is_empty():
		d = _read_valid(backup_path())
		if d.is_empty():
			GameState.note("저장 파일을 읽을 수 없습니다. 파일이 손상되었을 수 있습니다.")
			return false
		GameState.note("저장 파일이 손상되어 직전 백업에서 불러옵니다.")
	return GameState.deserialize_state(d)
