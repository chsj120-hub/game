class_name BattleCommands
extends RefCounted
## 전투 하단 명령 패널 · 기술/협공/물품/포획 메뉴 구성 (BattleView.gd 에서 분리). 특수 행동 창은 BattleSpecial.gd


static func skill_btn_label(host, sid: String) -> Dictionary:
	var sk: Dictionary = host.engine.skill_row(sid)
	var cd := maxi(0, int(host.current.cooldowns.get(sid, 0)) - 1)
	var who := ""
	if host.current.comp_skills.has(sid):
		who = "%s·" % host.current.comp_skills[sid].get("name", "")
	var tag := ""
	if host.current.joint_skills.has(sid):
		var jt: Dictionary = host.current.joint_skills[sid]
		who = "★협동 "
		if host.engine.joint_used.has(sid):
			tag = " (이번 싸움에 씀)"
		elif jt["cids"].any(func(c): return host.current.used_comp.has(c)):
			tag = " (이번 턴에 나선 동료 있음)"
		return {
			"text": "%s%s [%dAP] — %s%s" % [who, sk.get("name", sid), int(sk.get("ap_cost", 1)), JointSystem.names(jt["cids"]), tag],
			"desc": "%s\n“%s”" % [sk.get("desc", ""), sk["joint"].get("line", "")],
		}
	if host.current.comp_skills.has(sid) and host.current.used_comp.has(String(host.current.comp_skills[sid]["cid"])):
		tag = " (동료 행동 완료)"
	elif int(sk.get("ap_cost", 1)) == 1 and host.current.used_basic.has(sid):
		tag = " (이번 턴 사용)"
	elif int(host.current.cooldowns.get(sid, 0)) > 0:
		tag = " (대기 %d턴)" % maxi(1, cd)
	return {
		"text": "%s%s [%dAP]%s" % [who, sk.get("name", sid), int(sk.get("ap_cost", 1)), tag],
		"desc": String(sk.get("desc", "")),
	}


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
	host.info_label.text = "%s 차례　·　행동력 %d/%d　·　사용 %d / 지연 %d　·　대상 %s" % [host.current.name, host.current.ap,
		host.current.ap_max, host.current.spent, int(-Balance.restart_gauge(host.current.spent)), host.selected_target.name if host.selected_target else "자동"]
	var split := split_skills(host)
	var basic := String(split["basic"])
	if basic != "":
		var info_b := skill_btn_label(host, basic)
		var bb: Button = host._add_btn(String(info_b["text"]).replace(" [", "\n["), host._do_skill.bind(basic), host.BIG_BTN, 24)
		Assets.make_tile(bb, "attack", 58, false)
		bb.tooltip_text = String(info_b["desc"])
		bb.disabled = not host.engine.can_use(host.current, basic)
	var hero_acts: Array = split["hero"]
	var hbtn: Button = host._add_btn("기술 (%d)" % hero_acts.size(), host._open_hero_skills, host.BIG_BTN, 26)
	Assets.make_tile(hbtn, "skill", 58, false)
	hbtn.disabled = hero_acts.is_empty()
	var comp_sks: Array = split["comp"]
	var joints: Array = split["joint"]
	var ready_n := joints.filter(func(s): return host.engine.can_use(host.current, s)).size()
	var cbtn: Button = host._add_btn("동료 협공\n(%d%s)" % [comp_sks.size(), " · ★%d" % ready_n if ready_n > 0 else ""], host._open_comp_skills, host.BIG_BTN, 24)
	Assets.make_tile(cbtn, "combo", 58, false)
	cbtn.disabled = comp_sks.is_empty() and joints.is_empty()
	var items_btn: Button = host._add_btn("물품\n[1AP]", host._open_items.bind(false), host.BIG_BTN, 24)
	Assets.make_tile(items_btn, "item", 58, false)
	items_btn.disabled = host.current.ap < 1
	var cut := roundi((1.0 - Balance.guard_mult()) * 100.0)
	var danger: bool = host.engine.living(host.engine.enemies).any(func(e): return not e.charge.is_empty())  # 큰 기술이 온다
	var guard_btn: Button = host._add_btn(("★방어 −%d%%" if danger else "방어 −%d%%") % cut, host._cmd.bind("defend"), host.SMALL_BTN, 21)
	guard_btn.disabled = not host.engine.can_defend(host.current)
	guard_btn.tooltip_text = "이번 턴에 이미 움직여서 막을 수 없습니다" if guard_btn.disabled else "다음 차례가 올 때까지 받는 피해를 %d%% 줄이고 턴을 마칩니다. 행동력은 그대로 남습니다" % cut
	Assets.make_tile(guard_btn, "guard", 36, false)
	flee_button(host, host.LIST_BTN)
	Assets.make_tile(host._add_btn("자동 전투", host._cmd.bind("auto"), host.SMALL_BTN, 21), "auto", 36, false)
	BattleSpecial.main_button(host, Vector2(656, 56))
	var end_btn: Button = host._add_btn("턴 종료", host._cmd.bind("end_turn"), host.SMALL_BTN, 22)
	Assets.make_tile(end_btn, "endturn", 36, false)
	end_btn.disabled = host.current.spent == 0


static func open_hero_skills(host) -> void:
	host._clear_bar()
	host.info_label.text = "✨ 주인공 전투 기술 (AP %d/%d) — 사용할 기술을 고르세요" % [host.current.ap, host.current.ap_max]
	for raw_sid in split_skills(host)["hero"]:
		var sid := String(raw_sid)
		var lb := skill_btn_label(host, sid)
		var b: Button = host._add_btn(String(lb["text"]), host._do_skill.bind(sid))
		b.tooltip_text = String(lb["desc"])
		b.disabled = not host.engine.can_use(host.current, sid)
	host._add_btn("← 뒤로", host._show_commands)


static func open_comp_skills(host) -> void:
	host._clear_bar()
	var split := split_skills(host)
	host.info_label.text = "🤝 동료 협공 (AP %d/%d · 동료당 턴 1회%s)" % [host.current.ap, host.current.ap_max, " · ★협동은 싸움마다 한 번" if not split["joint"].is_empty() else ""]
	for raw_sid in split["joint"] + split["comp"]:
		var sid := String(raw_sid)
		var lb := skill_btn_label(host, sid)
		var b: Button = host._add_btn(String(lb["text"]), host._do_skill.bind(sid), Vector2(880, 52) if sid in split["joint"] else host.LIST_BTN)
		b.tooltip_text = String(lb["desc"])
		b.disabled = not host.engine.can_use(host.current, sid)
	host._add_btn("← 뒤로", host._show_commands)


## 도주: 성공률과 잃는 것을 단추에 적는다
static func flee_button(host, size: Vector2) -> Button:
	var pct := int(round(host.engine.flee_chance() * 100.0))
	var lose := SpecialSystem.flee_text(host.instance)
	var b: Button = host._add_btn("도주 불가 — 우두머리" if pct <= 0 else "도주 %d%%%s" % [pct, " (%s)" % lose if lose != "" else ""], host._cmd.bind("flee"), size, 21)
	Assets.make_tile(b, "flee", 36, false)
	b.tooltip_text = "실패하면 이번 턴이 끝납니다. 연막통을 쓰면 아무것도 잃지 않고 빠져나갑니다"
	b.disabled = pct <= 0
	return b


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
	host.info_label.text = "소모품 선택 (아군/적군 선택 후 사용)"
	for id in battle_items(host, free):
		host._add_btn("%s ×%d" % [GameState.item_display_name(String(id)), int(host.engine.items[id])], host._use_item.bind(String(id), free))
	host._add_btn("← 뒤로", host._show_intermission if free else host._show_commands)


static func open_capture(host) -> void:
	host._clear_bar()
	var t: Combatant = host.selected_target if host.selected_target and host.selected_target.side == "enemy" else host.engine._lowest_hp(host.engine.living(host.engine.enemies))
	host.info_label.text = "포획 대상: %s (HP %d%%) — 빈사(30%% 이하)에서만, 보스 불가" % [t.name if t else "-", int(t.hp_ratio() * 100) if t else 0]
	for id in GameState.inventory.keys():
		var r := DataDB.get_row(id)
		if String(r.get("_sheet", "")) != "08_capture_tools.json:tools" or t == null:
			continue
		var chance := Balance.capture_chance(r, t.row, t.hp_ratio(), CompanionSystem.capture_bonus(r) + host.engine.capture_bonus)
		host._add_btn("%s(%s) ×%d — %.0f%%" % [r["name"], r.get("method", ""), GameState.count(id), chance * 100], host._capture.bind(String(id), t))
	host._add_btn("← 뒤로", host._open_special)
