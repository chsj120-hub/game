class_name SkillSlotService
extends RefCounted
## 주인공 액티브·패시브 스킬 슬롯 편성 및 습득 관리 (GameState 에서 분리).


static func active_skill_slots() -> int:
	return 4 if GameState.rank >= 4 else 3


static func passive_skill_slots() -> int:
	return 3


static func hero_basic_skill() -> String:
	var c := DataDB.class_row(GameState.class_id)
	var sks: Array = c.get("skills", [])
	return String(sks[0]) if not sks.is_empty() else "sk_basic_strike"


static func equip_passive_row(pid: String) -> Dictionary:
	for ep in DataDB.classes_doc.get("equip_passives", []):
		if String(ep.get("id", "")) == pid:
			return ep
	return {}


static func learn_skill(sid: String) -> bool:
	var gs := GameState
	var sk := DataDB.skill(sid)
	if sid == "" or sk.is_empty() or (sid in gs.learned_skills):
		return false
	gs.learned_skills.append(sid)
	if sid.begins_with("sk_art_"):
		learn_passive("pas_eq_art_resonance", false)
	if gs.equipped_active_skills.size() < active_skill_slots() and not (sid in gs.equipped_active_skills):
		gs.equipped_active_skills.append(sid)
		gs.note("새 기예 습득 및 자동 장착: 「%s」" % String(sk.get("name", sid)))
	else:
		gs.note("새 기예 습득: 「%s」 ([지식/기예 → 전투 편성]에서 교체 장착)" % String(sk.get("name", sid)))
	gs.stats_changed.emit()
	return true


static func available_active_skills() -> Array:
	var gs := GameState
	var out := []
	var c := DataDB.class_row(gs.class_id)
	var basic := hero_basic_skill()
	for sid in c.get("skills", []):
		var s := String(sid)
		if s != basic and not (s in out):
			out.append(s)
	for sid in gs.learned_skills:
		var s := String(sid)
		if s != basic and not (s in out):
			out.append(s)
	var wp := DataDB.get_row(String(gs.equipped.get("weapon", "")))
	var gsk := String(wp.get("granted_skills", {}).get("active", ""))
	if gsk != "" and gsk != basic and not (gsk in out):
		out.append(gsk)
	return out


static func equip_active_skill(sid: String, slot_idx: int = -1) -> String:
	var gs := GameState
	if not (sid in available_active_skills()):
		return "습득하지 않은 기술입니다."
	if sid in gs.equipped_active_skills:
		return ""
	var mx := active_skill_slots()
	if slot_idx >= 0 and slot_idx < gs.equipped_active_skills.size():
		gs.equipped_active_skills[slot_idx] = sid
	elif gs.equipped_active_skills.size() < mx:
		gs.equipped_active_skills.append(sid)
	else:
		return "전투 기술 슬롯(%d칸)이 가득 찼습니다." % mx
	gs.stats_changed.emit()
	return ""


static func unequip_active_skill(sid: String) -> void:
	var gs := GameState
	if gs.equipped_active_skills.has(sid):
		gs.equipped_active_skills.erase(sid)
		gs.stats_changed.emit()


static func learn_passive(pid: String, notify: bool = true) -> bool:
	var gs := GameState
	var row := equip_passive_row(pid)
	if pid == "" or row.is_empty() or (pid in gs.learned_passives):
		return false
	gs.learned_passives.append(pid)
	if gs.equipped_passive_skills.size() < passive_skill_slots() and not (pid in gs.equipped_passive_skills):
		gs.equipped_passive_skills.append(pid)
		if notify:
			gs.note("새 패시브 습득 및 장착: 「%s」" % String(row.get("name", pid)))
	elif notify:
		gs.note("새 패시브 습득: 「%s」 ([지식/기예 → 전투 편성]에서 장착)" % String(row.get("name", pid)))
	gs.stats_changed.emit()
	return true


static func equip_passive_skill(pid: String, slot_idx: int = -1) -> String:
	var gs := GameState
	if not (pid in gs.learned_passives):
		return "습득하지 않은 패시브입니다."
	if pid in gs.equipped_passive_skills:
		return ""
	var mx := passive_skill_slots()
	if slot_idx >= 0 and slot_idx < gs.equipped_passive_skills.size():
		gs.equipped_passive_skills[slot_idx] = pid
	elif gs.equipped_passive_skills.size() < mx:
		gs.equipped_passive_skills.append(pid)
	else:
		return "패시브 슬롯(%d칸)이 가득 찼습니다." % mx
	gs.stats_changed.emit()
	return ""


static func unequip_passive_skill(pid: String) -> void:
	var gs := GameState
	if gs.equipped_passive_skills.has(pid):
		gs.equipped_passive_skills.erase(pid)
		gs.stats_changed.emit()
