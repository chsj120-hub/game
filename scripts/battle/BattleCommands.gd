class_name BattleCommands
extends RefCounted
## 전투 하단 명령 패널 · 기술/협공/물품/포획 메뉴 구성 (BattleView.gd 에서 분리). 특수 행동 창은 BattleSpecial.gd


## 지금 이 기술을 못 쓰는 까닭("" = 쓸 수 있음)
static func why_not(host, sid: String) -> String:
	if host.engine.can_use(host.current, sid):
		return ""
	if host.current.joint_skills.has(sid):
		if host.engine.joint_used.has(sid):
			return "이번 싸움에 씀"
		if host.current.joint_skills[sid]["cids"].any(func(c): return host.current.used_comp.has(c)):
			return "나선 동료 있음"
	var sk: Dictionary = host.engine.skill_row(sid)
	if host.current.comp_skills.has(sid) and host.current.used_comp.has(String(host.current.comp_skills[sid]["cid"])):
		return "이번 턴에 나섬"
	if int(sk.get("ap_cost", 1)) == 1 and host.current.used_basic.has(sid):
		return "이번 턴에 씀"
	var cd := int(host.current.cooldowns.get(sid, 0))
	if cd > 0:
		return "대기 %d턴" % maxi(1, cd - 1)
	if host.current.ap < int(sk.get("ap_cost", 1)):
		return "행동력 %d 필요" % int(sk.get("ap_cost", 1))
	return "엽전 모자람" if sk.get("effects", {}).has("money_cost") else "쓸 수 없음"


static func skill_tip(host, sid: String) -> String:
	var sk: Dictionary = host.engine.skill_row(sid)
	var line := String(sk.get("joint", {}).get("line", ""))
	return String(sk.get("desc", "")) + ("\n“%s”" % line if line != "" else "")


static func skill_row(host, sid: String) -> void:
	var sk: Dictionary = host.engine.skill_row(sid)
	var title := String(sk.get("name", sid))
	if host.current.joint_skills.has(sid):
		title = "★%s — %s" % [title, JointSystem.names(host.current.joint_skills[sid]["cids"])]
	elif host.current.comp_skills.has(sid):
		title = "%s · %s" % [host.current.comp_skills[sid].get("name", ""), title]
	var b := BattleCard.row(host, title, BattleCard.skill_effect(host, sid), BattleCard.skill_icon(host, sid), int(sk.get("ap_cost", 1)), why_not(host, sid), host._do_skill.bind(sid))
	b.tooltip_text = skill_tip(host, sid)


static func split_skills(host) -> Dictionary:
	var basic := ""
	var hero_actives := []
	var comp_list := []
	var joint_list := []
	for raw_sid in host.current.skills:
		var sid := String(raw_sid)
		if host.current.joint_skills.has(sid):
			joint_list.append(sid)
		elif host.current.comp_skills.has(sid):
			comp_list.append(sid)
		elif basic == "" and int(host.engine.skill_row(sid).get("ap_cost", 1)) == 1:
			basic = sid
		else:
			hero_actives.append(sid)
	return {"basic": basic, "hero": hero_actives, "comp": comp_list, "joint": joint_list}


static func show_commands(host) -> void:
	host._clear_bar()
	host._cards_mode()
	host.info_label.text = "%s 차례 · 대상 %s%s" % [host.current.name, host.selected_target.name if host.selected_target else "자동(적을 누르면 바뀜)",
		" · 쓴 행동력 %d(많이 쓸수록 다음 차례가 늦음)" % host.current.spent if host.current.spent > 0 else ""]
	var split := split_skills(host)
	var basic := String(split["basic"])
	if basic != "":
		var bb := BattleCard.tile(host, "기본 공격", "%s\n행동력 1" % host.engine.skill_row(basic).get("name", basic), "attack", host._do_skill.bind(basic), not host.engine.can_use(host.current, basic))
		bb.tooltip_text = skill_tip(host, basic)
	var hero_acts: Array = split["hero"]
	BattleCard.tile(host, "기술", "%d가지" % hero_acts.size(), "skill", host._open_hero_skills, hero_acts.is_empty())
	var comp_sks: Array = split["comp"]
	var joints: Array = split["joint"]
	var ready_n := joints.filter(func(s): return host.engine.can_use(host.current, s)).size()
	BattleCard.tile(host, "동료 협공", "%d가지%s" % [comp_sks.size(), "\n★협동 %d" % ready_n if ready_n > 0 else ""] if comp_sks.size() + joints.size() > 0 else "동행 없음", "combo", host._open_comp_skills, comp_sks.is_empty() and joints.is_empty(), UiKit.INK, "★협동 %d" % ready_n if ready_n > 0 else "")
	var kinds := battle_items(host).size()
	BattleCard.tile(host, "물품", "%d가지\n행동력 1" % kinds if kinds > 0 else "쓸 것이 없음", "item", host._open_items.bind(false), host.current.ap < 1 or kinds == 0)
	var cut := roundi((1.0 - Balance.guard_mult()) * 100.0)
	var danger: bool = host.engine.living(host.engine.enemies).any(func(e): return not e.charge.is_empty())  # 큰 기술이 온다
	var guard_btn := BattleCard.tile(host, "방어", "받는 피해 −%d%%%s" % [cut, "\n★큰 기술이 온다" if danger else ""], "guard", host._cmd.bind("defend"), not host.engine.can_defend(host.current), UiKit.RED if danger else UiKit.INK, "큰 기술 온다!" if danger else "피해 −%d%%" % cut)
	guard_btn.tooltip_text = "이번 턴에 이미 움직여서 막을 수 없습니다" if guard_btn.disabled else "다음 차례가 올 때까지 받는 피해를 %d%% 줄이고 턴을 마칩니다. 행동력은 그대로 남습니다" % cut
	BattleSpecial.main_button(host)
	side_state(host)


static func _choosing(host, what: String) -> void:
	var t: Combatant = host.selected_target
	host.info_label.text = "%s · 행동력 %d/%d · 대상 %s" % [what, host.current.ap, host.current.ap_max, t.name if t else "자동(적을 누르면 바뀜)"]


static func open_hero_skills(host) -> void:
	host._clear_bar()
	host.sub_menu = "hero"
	_choosing(host, "기술 고르기")
	for sid in split_skills(host)["hero"]:
		skill_row(host, String(sid))
	host._show_back(host._show_commands)


static func open_comp_skills(host) -> void:
	host._clear_bar()
	host.sub_menu = "comp"
	var split := split_skills(host)
	_choosing(host, "동료 협공 · 한 사람이 턴마다 한 번")
	for sid in split["joint"] + split["comp"]:
		skill_row(host, String(sid))
	host._show_back(host._show_commands)


## 카드 옆 작은 단추 [턴 종료]·[도주]: 내 차례에만 켠다. 도주에는 성공률을, 설명에는 잃는 것을 적는다
static func side_state(host, off := false) -> void:
	var mine: bool = not off and host.engine != null and host.engine.state == CTBEngine.State.RUNNING and host.current != null and host.current.side == "ally"
	host.end_btn.disabled = not mine or host.current.spent == 0
	host.end_btn.tooltip_text = "차례를 마칩니다. 남은 행동력은 다음 차례로 넘어갑니다"
	host.flee_btn.disabled = true
	if not mine:
		return
	var pct := int(round(host.engine.flee_chance() * 100.0))
	host.flee_btn.disabled = pct <= 0
	host.flee_btn.text = "도주" if pct <= 0 else "도주 %d%%" % pct
	host.flee_btn.tooltip_text = "우두머리에게서는 달아날 수 없습니다" if pct <= 0 else "달아나면 %s\n실패하면 이번 턴이 끝납니다. 연막통을 쓰면 아무것도 잃지 않고 빠져나갑니다" % SpecialSystem.flee_text(host.instance)


## 웨이브 사이 정비에서도 쓸 수 있는 것: 적에게 쓰는 물건과 연막(달아나기)은 싸우는 중에만
static func rest_usable(r: Dictionary) -> bool:
	var eff: Dictionary = r.get("effect", {})
	return not (String(r.get("target", "ally")) in ["enemy", "all_enemies"]) and not eff.has("damage") and not eff.has("flee_guaranteed")


static func battle_items(host, free := false) -> Array:
	var out := []
	for id in host.engine.items.keys():
		if int(host.engine.items[id]) <= 0:
			continue
		var r := DataDB.get_row(id)
		if free and not rest_usable(r):
			continue
		var eff: Dictionary = r.get("effect", {})
		var sh := String(r.get("_sheet", ""))
		if sh == "09_herbal_recipes.json:recipes" and r.get("battle_usable", false):
			out.append(id)
		elif sh == "11_food_recipes.json:recipes" and (eff.has("heal_pct") or eff.has("cure")):
			out.append(id)
		elif sh == "05_materials.json:materials" and r.get("battle_usable", false):
			out.append(id)
	return out


static func open_items(host, free: bool) -> void:
	host._clear_bar()
	if free:
		host.info_label.text = "정비 — 쓸 약이나 음식을 고르세요"
	else:
		host.sub_menu = "item"
		_choosing(host, "물품 고르기")
	for raw in battle_items(host, free):
		var id := String(raw)
		var b := BattleCard.row(host, "%s ×%d" % [GameState.item_display_name(id), int(host.engine.items[id])], BattleCard.item_effect(id), Assets.any_icon(id), 0 if free else 1, "", host._use_item.bind(id, free))
		b.tooltip_text = String(DataDB.get_row(id).get("desc", ""))
	host._show_back(host._show_intermission if free else host._show_commands)


static func open_capture(host) -> void:
	host._clear_bar()
	var t: Combatant = host.selected_target if host.selected_target and host.selected_target.side == "enemy" else host.engine._lowest_hp(host.engine.living(host.engine.enemies))
	host.info_label.text = "포획 대상: %s (체력 %d%%) — 30%% 이하에서만, 우두머리 불가" % [t.name if t else "-", int(t.hp_ratio() * 100) if t else 0]
	for id in GameState.inventory.keys():
		var r := DataDB.get_row(id)
		if String(r.get("_sheet", "")) != "08_capture_tools.json:tools" or t == null:
			continue
		var chance := Balance.capture_chance(r, t.row, t.hp_ratio(), CompanionSystem.capture_bonus(r) + host.engine.capture_bonus)
		BattleCard.row(host, "%s ×%d" % [r["name"], GameState.count(id)], "%s · 성공 %.0f%%" % [r.get("method", ""), chance * 100], Assets.any_icon(String(id)), 2, "", host._capture.bind(String(id), t))
	host._show_back(host._open_special)
