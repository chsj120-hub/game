class_name BuffAggregator
extends RefCounted
## 파티 지식 합산 · 전역 버프 집계 · 장비 부여 스킬 추려내기 (GameState 에서 분리).


static func party_knowledge(gs) -> Dictionary:
	var xp_sum := {}
	for k in gs.KNOWLEDGE_KEYS:
		xp_sum[k] = Balance.knowledge_cum_xp(int(gs.knowledge.get(k, 0))) + int(gs.knowledge_xp.get(k, 0))
	for ps in gear_skill_ids(gs, "passive"):
		for k in DataDB.skill(String(ps)).get("effects", {}).get("passive", {}).get("knowledge", {}).keys():
			var v := int(DataDB.skill(String(ps))["effects"]["passive"]["knowledge"][k])
			if v > 0:
				xp_sum[k] = int(xp_sum.get(k, 0)) + Balance.knowledge_cum_xp(v)
	for cid in gs.party:
		var add := CompanionSystem.knowledge_of(String(cid))
		for k in add.keys():
			var v := int(add[k])
			if v > 0:
				xp_sum[k] = int(xp_sum.get(k, 0)) + Balance.knowledge_cum_xp(v)
	var out := {}
	for k in gs.KNOWLEDGE_KEYS:
		out[k] = Balance.knowledge_rank_from_xp(int(xp_sum.get(k, 0)))
	for k in xp_sum.keys():
		if not out.has(k):
			out[k] = Balance.knowledge_rank_from_xp(int(xp_sum[k]))
	return out


static func buff_totals(gs) -> Dictionary:
	var total := {}
	for id in gs.life_gear.values():
		if int(gs.gear_durability.get(id, 1)) <= 0:
			continue
		merge(total, DataDB.get_row(id).get("buffs", {}))
	for ps in gear_skill_ids(gs, "passive"):
		var eff: Dictionary = DataDB.skill(String(ps)).get("effects", {})
		merge(total, eff.get("passive", {}))
		if eff.has("field_reputation_gain"):
			merge(total, {"reputation_gain": eff["field_reputation_gain"]})
	if not gs.food_buff.is_empty():
		merge(total, gs.food_buff.get("buff", {}))
	for sid in gs.field_statuses.keys():
		var r: Dictionary = DataDB.field_buffs.get(sid, DataDB.status_field.get(sid, {}))
		merge(total, r)
	merge(total, CodexSystem.bonus_totals())
	var pk: Dictionary = gs.party_knowledge()
	for p in DataDB.classes_doc.get("four_passives", []):
		var ok := true
		for k in p.get("req", {}).keys():
			if int(pk.get(k, 0)) < int(p["req"][k]):
				ok = false
				break
		if ok:
			merge(total, p.get("effects", {}))
	for pid in gs.equipped_passive_skills:
		var ep: Dictionary = gs._equip_passive_row(String(pid))
		if not ep.is_empty():
			merge(total, ep.get("effects", {}))
	for cid in gs.party:
		if gs.awakened_companions.has(String(cid)):
			merge(total, DataDB.get_row(String(cid)).get("signature_bonus", {}))
	for stat in CompanionSystem.job_effects().keys():  # 동료 직능 패시브(같은 직능은 가장 센 하나만)
		var jv := float(CompanionSystem.job_effects()[stat])
		merge(total, {stat: (1.0 + jv) if String(stat).ends_with("_mult") else jv})
	return total


## 장비(고정 부여 + 제작 특성)가 주는 스킬 id. kind = "passive" | "active".
## 같은 group 은 grade(등급)가 가장 높은 하나만 켜진다.
static func gear_skill_ids(gs, kind: String) -> Array:
	var out := []
	var best := {}
	for slot in gs.EQUIP_SLOTS:
		var id := String(gs.equipped.get(slot, ""))
		if id == "" or slot == "mount":
			continue
		var it := DataDB.get_row(id)
		var mods: Dictionary = gs.item_mods.get(id, {})
		var cand := []
		if kind == "passive":
			cand.append(String(it.get("passive_skill", "")))
			cand.append(String(it.get("granted_skills", {}).get("passive", "")))
			cand.append_array(mods.get("passive", []))
		else:
			cand.append(String(it.get("granted_skills", {}).get("active", "")))
			cand.append(String(mods.get("active", "")))
		for c in cand:
			var sid := String(c)
			if sid == "" or sid in out:
				continue
			var row := DataDB.skill(sid)
			if row.is_empty():
				continue
			var g := String(row.get("group", ""))
			if g == "":
				out.append(sid)
			elif not best.has(g):
				best[g] = [int(row.get("grade", 0)), sid]
			elif int(row.get("grade", 0)) > int(best[g][0]):
				best[g] = [int(row.get("grade", 0)), sid]
	for g in best.keys():
		out.append(String(best[g][1]))
	return out


static func merge(total: Dictionary, add: Dictionary) -> void:
	for k in add.keys():
		if typeof(add[k]) in [TYPE_INT, TYPE_FLOAT] and not (k in ["duration_battles", "days"]):
			if k.ends_with("_mult"):
				total[k] = float(total.get(k, 1.0)) * float(add[k])
			else:
				total[k] = float(total.get(k, 0.0)) + float(add[k])
