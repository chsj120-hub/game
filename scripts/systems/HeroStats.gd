class_name HeroStats
extends RefCounted
## 전투용 주인공·동료 능력치 계산 (GameState 에서 분리).


static func hero_combat_stats() -> Dictionary:
	var cd := DataDB.classes_doc
	var c := DataDB.class_row(GameState.class_id)
	var g: Dictionary = cd.get("rank_growth", {})
	var lv := GameState.rank - 1
	var hero_name := GameState.hero_name if GameState.hero_name != "" else String(c.get("name", "주인공"))
	var s := {"id": "hero", "name": hero_name, "kind": "human",
		"hp": GameState.hp_max(), "hp_now": GameState.hp, "atk": float(c["base"]["atk"]) + lv * float(g.get("atk", 3)),
		"def": float(c["base"]["def"]) + lv * float(g.get("def", 2)), "res": 0.0, "element": "none",
		"aff": String(c.get("affinity", "none")), "skills": [GameState.hero_basic_skill()],
		"crit": float(DataDB.overview.get("battle", {}).get("crit", {}).get("base_rate", 0.05)), "def_ignore": 0.0, "flat_red": 0.0,
		"damage_vs": GameState.class_passive().get("damage_vs", {}).duplicate(), "affinity_bonus": {}}
	var perk := NewGamePlusSystem.perk_values("stats")  # 다회차 특전 [백전의 몸](체력은 hp_max 에서)
	s["atk"] += float(perk.get("atk", 0.0))
	s["def"] += float(perk.get("def", 0.0))
	var max_slots := GameState.active_skill_slots()
	var gear_act := GameState.gear_skill_ids("active")
	for sid in GameState.equipped_active_skills:
		var asid := String(sid)
		if bool(DataDB.skill(asid).get("gear_only", false)) and not (asid in gear_act):
			continue  # 장비를 벗으면 그 장비가 주던 기술도 쓸 수 없다
		if asid != "" and not (asid in s["skills"]) and s["skills"].size() < 1 + max_slots:
			s["skills"].append(asid)
	var shoe_v := 0.0
	for slot in GameState.EQUIP_SLOTS:
		var id := String(GameState.equipped.get(slot, ""))
		if id == "" or slot == "mount":
			continue
		var it := DataDB.get_row(id)
		var st: Dictionary = it.get("stats", {})
		var upg_mult := 1.0 + 0.10 * float(GameState.item_upgrades.get(id, 0))
		var mod_st: Dictionary = GameState.item_mods.get(id, {}).get("stats", {})
		for k in ["atk", "def", "res", "crit", "def_ignore", "flat_red"]:
			var base_v := float(st.get(k, 0.0))
			if k in ["atk", "def", "res"]:
				base_v *= upg_mult
			s[k] = float(s.get(k, 0.0)) + base_v + float(mod_st.get(k, 0.0))
		if slot == "shoes":
			shoe_v = float(st.get("spd", 0)) * upg_mult + float(mod_st.get("spd", 0.0))
		if slot == "weapon":
			s["element"] = String(GameState.item_mods.get(id, {}).get("element", it.get("element", "none")))
			if String(it.get("affinity", "none")) != "none":
				s["aff"] = String(it["affinity"])
			for k in it.get("affinity_bonus", {}).keys():
				s["affinity_bonus"][k] = float(s["affinity_bonus"].get(k, 0.0)) + float(it["affinity_bonus"][k])
	for gs_act in gear_act:  # 장비가 주는 기술 중 편성한 것만 (슬롯 수는 위에서 이미 제한)
		if (gs_act in GameState.equipped_active_skills) and not (gs_act in s["skills"]) and s["skills"].size() < 1 + max_slots:
			s["skills"].append(gs_act)
	for ps in GameState.gear_skill_ids("passive"):
		var dvp0: Dictionary = DataDB.skill(String(ps)).get("effects", {}).get("passive", {}).get("damage_vs", {})
		for k in dvp0.keys():
			s["damage_vs"][k] = float(s["damage_vs"].get(k, 0.0)) + float(dvp0[k])
	var b := GameState.buff_totals()
	s["skill_mult"] = float(b.get("skill_power_mult", 1.0))
	var eb := {}
	for bk in b.keys():
		if String(bk).begins_with("elem_"):
			eb[String(bk).substr(5)] = float(b[bk])
	s["elem_bonus"] = eb
	s["crit"] = float(s["crit"]) + float(b.get("crit", 0.0))
	s["def_ignore"] = float(s["def_ignore"]) + float(b.get("def_ignore", 0.0))
	for pid in GameState.equipped_passive_skills:
		var dvp: Dictionary = GameState._equip_passive_row(String(pid)).get("effects", {}).get("damage_vs", {})
		for k in dvp.keys():
			s["damage_vs"][k] = float(s["damage_vs"].get(k, 0.0)) + float(dvp[k])
	for p in DataDB.classes_doc.get("four_passives", []):
		if GameState.has_life_passive(String(p.get("id", ""))):
			var dv: Dictionary = p.get("effects", {}).get("damage_vs", {})
			for k in dv.keys():
				s["damage_vs"][k] = float(s["damage_vs"].get(k, 0.0)) + float(dv[k])
	var mid := String(GameState.equipped.get("mount", ""))
	var v_mount := float(DataDB.get_row(mid).get("v_mount", 0)) if GameState.mounted() else shoe_v
	var fs := GameState.fatigue_stage()
	var env := Balance.combat_env(GameState.weather, GameState.is_night())
	var mv := (float(DataDB.overview.get("movement", {}).get("v_base", 80.0)) + v_mount) * env
	var scale := float(DataDB.overview.get("battle", {}).get("hero_combat_scale", 1.25))
	s["move_speed"] = mv
	s["combat_speed"] = mv * scale
	s["shoe_combat_speed"] = 0.0 if GameState.mounted() else shoe_v * env * scale
	s["speed_bonus"] = (float(DataDB.get_row(mid).get("spd_bonus", 0.0)) if GameState.mounted() else 0.0) + float(b.get("spd_bonus", 0.0))
	s["gauge_rate_mod"] = float(fs.get("gauge_rate", 0.0))
	s["ap_penalty"] = -int(fs.get("start_ap", 0))
	s["knowledge"] = GameState.party_knowledge()
	s["atk"] = float(s["atk"]) * (1.0 + float(b.get("atk_pct", 0.0))) * (float(DataDB.overview.get("survival", {}).get("starve_atk_mult", 0.5)) if GameState.satiety <= 0.0 else 1.0)
	s["def"] = float(s["def"]) * (1.0 + float(b.get("def_pct", 0.0)) + float(fs.get("def_pct", 0.0)))
	s["res"] = float(s["res"]) + float(b.get("res_all", 0.0))
	return s


## 동료 통합 전투: 전장에는 주인공 1명. 동행 동료의 스킬을 주인공 목록에 합치고(숙련 보정), 동료 수만큼 AP 상한·충전 가산.
## 동료가 기여하는 것은 ①스킬 ②지식(party_knowledge) ③짐 무게(companion_carry) 뿐이며 스탯은 합산하지 않는다.
static func party_combat_stats() -> Array:
	var s := GameState.hero_combat_stats()
	var pm := Balance.party_merge()
	var excl: Array = pm.get("exclude_companion_skills", ["sk_basic_strike"])
	var comp := {}
	var mults := {}
	for cid in GameState.party:
		var c := String(cid)
		var row := DataDB.get_row(c)
		var info: Dictionary = GameState.companions.get(c, {})
		var mult := Balance.companion_skill_mult(CompanionSystem.tier_of(c), int(info.get("star", 1)))  # 현재(승급) 등급
		if not CompanionSystem.is_spirit(c) and CompanionSystem.bond_of(c) >= 80:
			mult *= 1.15  # 인간 동료 고친밀도(80+) 전투 위력 +15%
		mults[c] = mult
		var sk := CompanionSystem.selected_skill(c)
		if sk != "" and not (sk in excl) and not (sk in s["skills"]):
			s["skills"].append(sk)
			comp[sk] = {"cid": c, "name": String(row.get("name", c)), "mult": mult}
	if GameState.mounted():
		var mid := String(GameState.equipped.get("mount", ""))
		var msk := String(DataDB.get_row(mid).get("skill", ""))
		var mrow := DataDB.skill(msk)
		if msk != "" and not mrow.is_empty() and String(mrow.get("target", "field")) != "field" and not (msk in s["skills"]):
			s["skills"].append(msk)
	s["comp_skills"] = comp
	var joint := JointSystem.for_party(GameState.party)  # 협동 기술: 숙련 보정은 함께 쓰는 사람들의 평균
	for sid in joint.keys():
		var who: Array = joint[sid]["cids"]
		joint[sid]["mult"] = who.reduce(func(a, c): return a + float(mults[c]), 0.0) / who.size()
		s["skills"].append(sid)
	s["joint_skills"] = joint
	s["n_companions"] = GameState.party.size()
	return [s]


## 전투 종료 후 HP 반영
static func sync_after_battle(engine: CTBEngine) -> void:
	for c in engine.allies:
		if c.id == "hero":
			GameState.hp = maxf(1.0, c.hp)
	for id in engine.items.keys():
		var used := GameState.count(id) - int(engine.items[id])
		if used > 0:
			GameState.remove_item(id, used)
	if engine.money_spent > 0:
		GameState.money = maxi(0, GameState.money - engine.money_spent)
	GameState.stats_changed.emit()
