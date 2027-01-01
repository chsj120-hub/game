class_name SurvivalSystem
extends RefCounted
## 완전판 4장: 이동 속도 공식 · 10리(200px) 생존 틱 · 피로 4단계 · 포만/아사 · 질병 · 휴식(야영/주막/온천/사찰)


static func _sv() -> Dictionary:
	return DataDB.overview.get("survival", {})


static func has_torch() -> bool:
	return GameState.has_item("item_torch") or GameState.has_item("item_oil_lantern")


## Final Speed = (V_base + V_mount) × M_terrain × M_weather × M_time × M_weight × (피로·질병)
static func speed_now(terrain: String) -> float:
	var gs := GameState
	var fs := gs.fatigue_stage()
	if fs.get("immobile", false):
		return 0.0
	var v_mount := 0.0
	var mid := String(gs.equipped.get("mount", ""))
	if terrain == "water" and gs.has_water_mount():
		for id in gs.inventory.keys():
			var r := DataDB.get_row(id)
			if DataDB.sheet_of(id) == "07_mounts.json:mounts" and String(r.get("terrain", "")) in ["water", "air"]:
				v_mount = maxf(v_mount, float(r.get("v_mount", 0)))
	elif gs.mounted():
		v_mount = float(DataDB.get_row(mid).get("v_mount", 0))
		if String(DataDB.get_row(mid).get("terrain", "")) == "air":
			terrain = "road"  # 비행: 지형 배율 1.0
		var sk := DataDB.skill(String(DataDB.get_row(mid).get("skill", "")))
		if terrain == "mountain" and sk.get("effects", {}).has("field_terrain_mountain"):
			terrain = "trail"
	else:
		v_mount = float(DataDB.get_row(String(gs.equipped.get("shoes", ""))).get("stats", {}).get("spd", 0))
	var mult := float(fs.get("speed", 1.0))
	var b := gs.buff_totals()
	mult *= float(b.get("speed_mult", 1.0)) * (1.0 + float(TradeSystem.caravan_info().get("speed", 0.0)))
	if terrain in ["water", "coast"]:
		mult *= 1.0 + CompanionSystem.sea_speed_bonus()
	return Balance.move_speed(v_mount, terrain, gs.weather, gs.is_night(), has_torch(), gs.weight_ratio(), mult)


const TERRAIN_KO := {"road": "관도", "mountain": "산길", "water": "물길", "trail": "오솔길"}


## 시속(리/시간): 게임 시간은 거리 기준이라 속도 → 1리당 걸리는 시간으로 환산
static func li_per_hour(speed: float) -> float:
	var mv: Dictionary = DataDB.overview.get("movement", {})
	var ppl := float(DataDB.docs.get("regions.json", {}).get("px_per_li", 20.0))
	return 60.0 * speed / maxf(ppl * float(mv.get("game_minutes_per_walk_second", 66)), 1.0)


## 지금 속도가 왜 이런지: 1.0 이 아닌 배율만 [[이름, 배율], …] 로 (지형·날씨·밤·짐·피로)
static func speed_factors(terrain: String) -> Array:
	var gs := GameState
	var mv: Dictionary = DataDB.overview.get("movement", {})
	var out := []
	var t := terrain
	if gs.mounted() and t == "mountain":  # 산길을 잘 타는 탈것은 오솔길 취급 (speed_now 와 같은 규칙)
		var sk := DataDB.skill(String(DataDB.get_row(String(gs.equipped.get("mount", ""))).get("skill", "")))
		if sk.get("effects", {}).has("field_terrain_mountain"):
			t = "trail"
	var mt := float(mv.get("terrain", {}).get(t, 1.0))
	if absf(mt - 1.0) > 0.001:
		out.append([String(TERRAIN_KO.get(t, t)), mt])
	var mw := float(mv.get("weather", {}).get(gs.weather, 1.0))
	if absf(mw - 1.0) > 0.001:
		out.append([String(GameState.WEATHER_KO.get(gs.weather, gs.weather)), mw])
	if gs.is_night():
		var tm: Dictionary = mv.get("time", {})
		out.append(["밤길(횃불)" if has_torch() else "밤길", float(tm.get("night_torch", 0.9)) if has_torch() else float(tm.get("night", 0.75))])
	var wm := Balance.weight_mult(gs.weight_ratio())
	if absf(wm - 1.0) > 0.001:
		out.append(["짐 무게", wm])
	var fs := gs.fatigue_stage()
	if not fs.is_empty() and float(fs.get("speed", 1.0)) < 0.999:
		out.append(["피로(%s)" % String(fs.get("name", "")), float(fs["speed"])])
	return out


## 상단 줄에 붙일 설명: "시속 3.1리 │ 산길 ×0.65 · 비 ×0.80"
static func speed_note(terrain: String, speed: float) -> String:
	var parts := PackedStringArray()
	for f in speed_factors(terrain):
		parts.append("%s ×%.2f" % [f[0], float(f[1])])
	var s := "시속 %.1f리" % li_per_hour(speed)
	if not parts.is_empty():
		s += " │ 느려지는 까닭: " + " · ".join(parts)
		if not GameState.mounted() and (terrain == "mountain" or terrain == "trail"):
			s += " (탈것·신발로 보완)"
	return s


static func _weight_fatigue(ratio: float) -> float:
	for w in _sv().get("fatigue_mult", {}).get("weight", []):
		if ratio < float(w["max"]):
			return float(w["mult"])
	return 2.1


## 10리 1틱 처리. 반환: {"stop": bool, "reason": String}
static func tick(terrain: String) -> Dictionary:
	var gs := GameState
	var sv := _sv()
	var fm: Dictionary = sv.get("fatigue_mult", {})
	var b := gs.buff_totals()
	# 피로
	var f := float(sv.get("fatigue_per_tick", 2.0))
	var v_base := float(DataDB.overview.get("movement", {}).get("v_base", 80.0))
	var v_now := maxf(15.0, speed_now(terrain))
	f *= clampf(sqrt(v_base / v_now), 0.85, 1.5)
	f *= float(fm.get("terrain", {}).get(terrain, 1.0))
	f *= float(fm.get("weather", {}).get(gs.weather, 1.0))
	if gs.is_night():  # 밤길은 훨씬 고되다 (횃불이 있으면 덜)
		f *= float(sv.get("night_fatigue_mult_torch", 1.3)) if has_torch() else float(sv.get("night_fatigue_mult", 1.6))
	var shoes := String(gs.equipped.get("shoes", ""))
	f *= float(fm.get("no_shoes", 1.3)) if shoes == "" else float(DataDB.get_row(shoes).get("fatigue_mult", 1.0))
	f *= _weight_fatigue(gs.weight_ratio())
	if gs.mounted():
		f *= float(fm.get("mounted", 0.5))
		var cost := float(DataDB.overview.get("movement", {}).get("mount_stamina_per_10li", 3.0))
		var sk := DataDB.skill(String(DataDB.get_row(String(gs.equipped["mount"])).get("skill", "")))
		cost *= 1.0 + float(sk.get("effects", {}).get("field_stamina_cost", 0.0))
		gs.mount_stamina = maxf(0.0, gs.mount_stamina - cost)
		if gs.mount_stamina <= 0.0:
			gs.note("탈것이 지쳤습니다 — 역참에서 마필을 교체하세요(도보 전환).")
	if gs.satiety <= float(sv.get("hunger_threshold", 30)):
		f *= float(sv.get("hunger_fatigue_mult", 1.3))
	f *= float(b.get("fatigue_gain_mult", 1.0)) * maxf(0.2, 1.0 + float(b.get("fatigue_gain", 0.0)))
	f *= float(b.get("region_fatigue_gain_mult", 1.0))
	f *= SideSystems.takbon_region_bonus()  # [M4] 권역 첩을 다 인출했으면 피로 누적 −5%
	gs.fatigue = minf(100.0, gs.fatigue + f)
	for cid in gs.party:
		CompanionSystem.add_bond(String(cid), 1, "행군 동행")
	# 포만
	var s := float(sv.get("satiety_per_tick", 2.5))
	if gs.season() == 3:
		s *= float(sv.get("satiety_winter_mult", 1.5))
	s *= float(b.get("satiety_drain_mult", 1.0))
	var spirit_cnt := 0
	for cid in gs.party:
		if CompanionSystem.is_spirit(String(cid)):
			spirit_cnt += 1
	if spirit_cnt > 0:
		s *= maxf(0.80, 1.0 - 0.10 * float(spirit_cnt))  # 영령·신령 1명당 식량 소모 -10% (최대 -20%)
	gs.satiety = maxf(0.0, gs.satiety - s)
	if gs.auto_eat and gs.satiety < float(sv.get("auto_eat_below", 30)):
		auto_eat()
	# 체력
	if gs.satiety <= 0.0:
		gs.hp = maxf(1.0, gs.hp - gs.hp_max() * float(sv.get("starve_hp_loss_per_5li", 0.05)) * 2.0)
	elif gs.satiety > float(sv.get("hunger_threshold", 30)) and not ("fever" in gs.diseases()):
		gs.hp = minf(gs.hp_max(), gs.hp + float(sv.get("hp_regen_per_tick", 1)))
	for sid in gs.diseases():
		gs.hp = maxf(1.0, gs.hp - gs.hp_max() * float(DataDB.status_field[sid].get("hp_loss_per_tick", 0.0)))
	# 질병 (위험 단계 + 악천후)
	var dt: Dictionary = DataDB.docs.get("18_status_effects.json", {}).get("disease_triggers", {})
	var d_res := clampf(float(b.get("disease_resist", 0.0)), 0.0, 0.9)
	if gs.fatigue >= float(dt.get("fatigue_min", 90)) and gs.weather in dt.get("weathers", []) and gs.rng.randf() < float(dt.get("chance_per_tick", 0.1)) * (1.0 - d_res):
		var sid := String(dt.get("table", {}).get(gs.weather, "cold"))
		gs.add_field_status(sid, float(DataDB.status_field.get(sid, {}).get("days", 3)))
	if terrain == "mountain" and gs.fatigue >= 90 and gs.rng.randf() < float(dt.get("fall_chance_mountain_exhausted", 0.02)):
		gs.add_field_status("fracture", float(DataDB.status_field.get("fracture", {}).get("days", 10)))
		gs.note("탈진한 채 산길에서 넘어졌습니다!")
	gs.stats_changed.emit()
	if gs.hp <= 1.0 and gs.satiety <= 0.0:
		return {"stop": true, "reason": "starved"}
	if gs.fatigue >= 100.0:
		return {"stop": true, "reason": "exhausted"}
	return {"stop": false, "reason": ""}


## 가장 싼 휴대 식량부터 섭취
static func auto_eat(sat_mult: float = 1.0, free_consume: bool = false) -> bool:
	var best := ""
	var best_score := 1.0e9
	for id in GameState.inventory.keys():
		var r := DataDB.get_row(id)
		var sat := float(r.get("satiety", r.get("effect", {}).get("satiety", 0)))
		if sat <= 0 or String(r.get("kind", "")) == "staple":
			continue
		var score := float(r.get("price", 10)) / sat - float(100 - float(GameState.freshness.get(id, 100))) * 0.01
		if score < best_score:
			best_score = score
			best = id
	if best == "":
		return false
	return eat(best, sat_mult, free_consume)


static func eat(id: String, sat_mult: float = 1.0, free_consume: bool = false) -> bool:
	var r := DataDB.get_row(id)
	var sat := float(r.get("satiety", r.get("effect", {}).get("satiety", 0)))
	var fresh := float(GameState.freshness.get(id, 100.0)) / 100.0  # [M1] 마지막 1개는 remove_item 이 신선도 키를 지우므로 먼저 읽음
	var q := float(GameState.item_quality.get(id, 0.0))
	var q_mult := 1.0 + q
	var mfx: Dictionary = GameState.item_mods.get(id, {}).get("food_buff", {}).duplicate()  # 마지막 1개면 remove_item 이 기록을 지우므로 먼저 복사
	var disp_name := GameState.item_display_name(id)
	var c_mult := float(GameState.class_passive().get("consumable_effect_mult", 1.0))
	var cq_mult := q_mult * c_mult
	if sat <= 0 or (not free_consume and not GameState.remove_item(id)) or (free_consume and not GameState.has_item(id)):
		return false
	GameState.satiety = minf(100.0, GameState.satiety + sat * maxf(0.5, fresh) * q_mult * sat_mult)
	GameState.note("%s 섭취 — 포만 %.0f%s" % [disp_name, GameState.satiety, " (절약)" if free_consume else ""])
	var eff: Dictionary = r.get("effect", {})
	if not mfx.is_empty():  # 귀한 재료로 만든 음식·약제의 추가 전투 버프
		eff = eff.duplicate(true)
		var base_bb: Dictionary = eff.get("battle_buff", {"duration_battles": 1}).duplicate()
		for mk in mfx.keys():
			base_bb[mk] = float(base_bb.get(mk, 0.0)) + float(mfx[mk])
		eff["battle_buff"] = base_bb
	if eff.has("battle_buff"):
		var bb: Dictionary = eff["battle_buff"].duplicate()
		for bk in bb.keys():
			if typeof(bb[bk]) in [TYPE_INT, TYPE_FLOAT] and bk != "duration_battles":
				bb[bk] = float(bb[bk]) * cq_mult
		if q >= 0.45:
			bb["duration_battles"] = int(bb.get("duration_battles", 1)) + 2
		elif q >= 0.15:
			bb["duration_battles"] = int(bb.get("duration_battles", 1)) + 1
		GameState.apply_food_buff(bb)
	if eff.has("heal_pct"):
		GameState.hp = minf(GameState.hp_max(), GameState.hp + GameState.hp_max() * float(eff["heal_pct"]) * cq_mult)
	GameState.stats_changed.emit()
	return true


# ------------------------------------------------------------ 휴식
static func camp(food_id: String = "", activity: String = "rest") -> String:
	var gs := GameState
	gs.cutscene_requested.emit(["camp_night"], "camp_night")  # 처음 야영할 때 밤 풍경
	var c: Dictionary = _sv().get("camp", {})
	var meals := int(c.get("meals", 1))
	var has_nong5 := gs.has_life_passive("pas_nong")
	var sat_mult := 1.35 if has_nong5 else 1.0
	if food_id == "none":
		gs.note("식사를 거르고 야영합니다.")
	elif food_id != "":
		var saved := has_nong5 and gs.rng.randf() < 0.50
		if not eat(food_id, sat_mult, saved):
			if not auto_eat(sat_mult, saved):
				gs.note("먹을 것이 없어 굶주린 채 노숙합니다.")
		elif saved:
			gs.note("농자천하지대본: 주변 들풀을 보태 식량을 아꼈습니다(포만 +35%).")
	else:
		for i in meals:
			var saved := has_nong5 and gs.rng.randf() < 0.50
			if not auto_eat(sat_mult, saved):
				gs.note("먹을 것이 없어 굶주린 채 노숙합니다.")
			elif saved:
				gs.note("농자천하지대본: 주변 들풀을 보태 식량을 아꼈습니다(포만 +35%).")

	var act := activity
	var xps: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {})
	if act != "rest" and int(gs.daily_limits.get("camp_act", -1)) == gs.day():
		gs.note("오늘은 이미 야영 특기 활동을 마쳐 평범히 쉽니다.")
		act = "rest"

	var r: Array = c.get("fatigue_recover", [30, 50])
	var rec := float(gs.rng.randi_range(int(r[0]), int(r[1])))
	rec += gs.life_effect("gong", "camp_fatigue") + gs.life_effect("ye", "camp_fatigue") + float(gs.buff_totals().get("camp_recover", 0.0))
	if gs.has_item("item_tent"):
		rec += 10
	if act == "meditate":
		rec += 8.0
		var mcap := int(DataDB.overview.get("facilities", {}).get("knowledge_caps", {}).get("facility_max_rank", 7))
		if not gs.add_knowledge_xp("seon", int(xps.get("camp_meditate_seon", 25)), mcap):
			gs.note("야영 명상으로는 %d단계까지만 익힐 수 있습니다." % mcap)
	elif act == "perform":
		var pcap := int(DataDB.overview.get("facilities", {}).get("knowledge_caps", {}).get("facility_max_rank", 7))
		gs.add_knowledge_xp("ye", int(xps.get("camp_perform_ye", 28)), pcap)
		if gs.has_life_passive("pas_ye"):
			gs.add_field_status("BUFF_CAMP_PERFORMANCE", 1)
			gs.note("풍류명인: 밤바람 속 가무로 일행의 사기가 올랐습니다.")
	elif act == "tinker":
		var tcap := int(DataDB.overview.get("facilities", {}).get("knowledge_caps", {}).get("facility_max_rank", 7))
		gs.add_knowledge_xp("gong", int(xps.get("camp_tinker_gong", 16)), tcap)
		for lg_id in gs.life_gear.values():
			var mx := int(DataDB.get_row(String(lg_id)).get("durability", 100))
			var cur := int(gs.gear_durability.get(String(lg_id), mx))
			gs.gear_durability[String(lg_id)] = mini(mx, cur + maxi(5, int(round(mx * 0.15))))
		gs.note("행장을 손질해 내구를 보수했습니다.")

	gs.fatigue = maxf(0.0, gs.fatigue - rec)
	if int(gs.party_knowledge().get("gong", 0)) >= 3 and act in ["rest", "perform"]:
		gs.add_field_status("BUFF_CAMP_PERFORMANCE", 1)
	if act != "rest":
		gs.daily_limits["camp_act"] = gs.day()  # 자정 전 마킹하여 익일 오잠금 방지
	gs.advance_minutes(int(c.get("hours", 8)) * 60)
	gs.note("야영 — 피로 −%d" % int(rec))
	if act == "guard":  # 자고 일어난 뒤부터 하루
		gs.add_field_status("BUFF_CAMP_READY", 1)
	var bond_gain := 3
	if act == "perform":
		bond_gain += 2
	for cid in gs.party:
		CompanionSystem.add_bond(String(cid), bond_gain, "야영")
	RoadEventSystem.check_camp_banter(gs.current_node, act)
	return ""


static func inn_rest() -> String:
	var gs := GameState
	var n := DataDB.get_row(gs.current_node)
	var inn: Dictionary = _sv().get("inn", {})
	var cost := int(inn.get("cost_city", 20)) if String(n.get("type", "")) == "city" else int(inn.get("cost_town", 10))
	var disc := minf(0.50, Balance.dev_benefit("inn_discount", gs.current_node) + float(gs.buff_totals().get("inn_discount", 0.0)))
	cost = maxi(0, int(round(cost * (1.0 - disc))))
	if not gs.spend_money(cost):
		return "숙박비 부족"
	gs.fatigue = 0.0
	gs.hp = gs.hp_max()
	if gs.diseases().has("cold"):
		gs.cure_field(["cold"])
	var wait := (6 - gs.hour() + 24) % 24  # 다음 날 묘시(06시)까지
	if wait < 4:
		wait += 24 if wait == 0 else 0
	gs.advance_minutes(maxi(4, wait) * 60)
	gs.note("온돌방 숙박(−%d냥) — 피로·체력 완전 회복" % cost)
	if DataDB.overview.get("save", {}).get("checkpoint_on_inn_rest", true) and gs.can_save_here() == "":
		gs.save_game(true)
	return ""


static func spring_bath() -> String:
	var gs := GameState
	var sp: Dictionary = _sv().get("spring", {})
	if not gs.spend_money(int(sp.get("cost", 15))):
		return "목욕값 부족"
	gs.fatigue = 0.0
	gs.cure_field(gs.diseases())
	gs.add_field_status(String(sp.get("buff", "BUFF_WARM_SPRING_VITALITY")), float(sp.get("buff_days", 3)))
	gs.advance_minutes(120)
	gs.note("온천욕 — 피로 완치, 질병 치료, 온천 기력 버프")
	return ""


static func temple_rest() -> String:
	var gs := GameState
	var t: Dictionary = _sv().get("temple_rest", {})
	if not gs.spend_money(int(t.get("donation", 10))):
		return "시주 부족"
	var r: Array = t.get("fatigue_recover", [60, 80])
	var rec := gs.rng.randi_range(int(r[0]), int(r[1]))
	gs.fatigue = maxf(0.0, gs.fatigue - rec)
	gs.advance_minutes(360)
	gs.note("사찰 요사채에서 쉼 — 피로 −%d" % rec)
	return ""


## 아사 위기/HP1: 인근 주막 강제 후송 + 엽전 분실 (완전판 4.2)
static func rescue_to_inn() -> void:
	var gs := GameState
	var best := ""
	var best_d := 1.0e9
	for n in DataDB.nodes_in(gs.current_region):
		if "jumak" in n.get("facilities", []):
			var d := DataDB.node_pos(gs.current_node).distance_to(DataDB.node_pos(n["id"]))
			if d < best_d:
				best_d = d
				best = n["id"]
	var lost := int(gs.money * 0.1)
	gs.money -= lost
	gs.hp = gs.hp_max() * 0.3
	gs.satiety = 40.0
	gs.fatigue = 60.0
	if best != "":
		gs.current_node = best
		gs.inside_node = true
		gs.field_pos = Vector2.INF  # [M2] 들판 상태 해제(INF = 거점 안)
	gs.advance_minutes(720)
	gs.note("쓰러져 %s 주막으로 후송되었습니다 (엽전 %d냥 분실)" % [DataDB.display_name(best), lost])
	gs.node_changed.emit(gs.current_node)
