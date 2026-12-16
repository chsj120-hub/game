class_name BattleCommands
extends RefCounted
## 전투 하단 명령 패널 · 기술/협공/물품/포획/기믹 메뉴 구성 (BattleView.gd 에서 분리).


static func skill_btn_label(host, sid: String) -> Dictionary:
	var sk: Dictionary = host.engine.skill_row(sid)
	var cd := maxi(0, int(host.current.cooldowns.get(sid, 0)) - 1)
	var who := ""
	if host.current.comp_skills.has(sid):
		who = "%s·" % host.current.comp_skills[sid].get("name", "")
	var tag := ""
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
	for raw_sid in host.current.skills:
		var sid := String(raw_sid)
		if host.current.comp_skills.has(sid):
			comp_list.append(sid)
		elif basic == "" and int(host.engine.skill_row(sid).get("ap_cost", 1)) == 1:
			basic = sid
		else:
			hero_actives.append(sid)
	return {"basic": basic, "hero": hero_actives, "comp": comp_list}


static func show_commands(host) -> void:
	host._clear_bar()
	host.info_label.text = "▶ %s 차례 — 행동력 %d/%d (이번 턴 %d 사용 → 다음 턴 지연 %d) · 대상: %s" % [host.current.name, host.current.ap,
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
	var cbtn: Button = host._add_btn("동료 협공\n(%d)" % comp_sks.size(), host._open_comp_skills, host.BIG_BTN, 24)
	Assets.make_tile(cbtn, "combo", 58, false)
	cbtn.disabled = comp_sks.is_empty()
	var items_btn: Button = host._add_btn("물품\n[1AP]", host._open_items.bind(false), host.BIG_BTN, 24)
	Assets.make_tile(items_btn, "item", 58, false)
	items_btn.disabled = host.current.ap < 1
	var sp_btn: Button = host._add_btn("특수 행동", host._open_special, host.SMALL_BTN, 21)
	Assets.make_tile(sp_btn, "special", 36, false)
	sp_btn.tooltip_text = "기믹(설득·뇌물·유인·제령)·포획"
	sp_btn.disabled = host.current.ap < 1
	var guard_btn: Button = host._add_btn("방어", host._cmd.bind("defend"), host.SMALL_BTN, 21)
	guard_btn.tooltip_text = "방어하고 턴을 마칩니다"
	Assets.make_tile(guard_btn, "guard", 36, false)
	Assets.make_tile(host._add_btn("도주", host._cmd.bind("flee"), host.SMALL_BTN, 21), "flee", 36, false)
	Assets.make_tile(host._add_btn("자동 전투", host._cmd.bind("auto"), host.SMALL_BTN, 21), "auto", 36, false)
	var end_btn: Button = host._add_btn("턴 종료", host._cmd.bind("end_turn"), Vector2(878, 56), 24)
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
	host.info_label.text = "🤝 동료 협공 기술 (AP %d/%d · 동료당 턴 1회)" % [host.current.ap, host.current.ap_max]
	for raw_sid in split_skills(host)["comp"]:
		var sid := String(raw_sid)
		var lb := skill_btn_label(host, sid)
		var b: Button = host._add_btn(String(lb["text"]), host._do_skill.bind(sid))
		b.tooltip_text = String(lb["desc"])
		b.disabled = not host.engine.can_use(host.current, sid)
	host._add_btn("← 뒤로", host._show_commands)


static func open_special(host) -> void:
	host._clear_bar()
	host.info_label.text = "🎯 특수 행동 (AP %d/%d)" % [host.current.ap, host.current.ap_max]
	var gm_btn: Button = host._add_btn("기믹 (설득·뇌물·유인·제령) [1AP]", host._open_gimmicks)
	gm_btn.disabled = host.current.ap < 1
	var cap_btn: Button = host._add_btn("포획 [2AP]", host._open_capture)
	cap_btn.disabled = host.current.ap < 2
	host._add_btn("← 뒤로", host._show_commands)


static func battle_items(host) -> Array:
	var out := []
	for id in host.engine.items.keys():
		if int(host.engine.items[id]) <= 0:
			continue
		var r := DataDB.get_row(id)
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
	for id in battle_items(host):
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
		var chance := Balance.capture_chance(r, t.row, t.hp_ratio(), CompanionSystem.capture_bonus(r))
		host._add_btn("%s(%s) ×%d — %.0f%%" % [r["name"], r.get("method", ""), GameState.count(id), chance * 100], host._capture.bind(String(id), t))
	host._add_btn("← 뒤로", host._open_special)


static func open_gimmicks(host) -> void:
	host._clear_bar()
	host.info_label.text = "비전투 제압/약화 (적마다 1회)"
	for e in host.engine.living(host.engine.enemies):
		for g in e.row.get("gimmicks", []):
			var key := "%d:%s" % [e.uid, g["type"]]
			if host.used_gimmicks.has(key):
				continue
			host._add_btn("%s — %s" % [e.name, gimmick_label(g)], host._gimmick.bind(e, g, key))
	host._add_btn("← 뒤로", host._open_special)


static func gimmick_label(g: Dictionary) -> String:
	match String(g["type"]):
		"bribe": return "뇌물 %d냥" % int(int(g["money"]) * float(GameState.class_passive().get("bribe_mult", 1.0)))
		"persuade": return "설득 (Rank %d)" % int(g.get("min_rank", 1))
		"lure": return "먹이 유인 (%s ×%d)" % [DataDB.display_name(String(g["item"])), int(g.get("qty", 1))]
		"purify": return "제령 (리듬)"
		"riddle": return "수수께끼 문답"
		"debate": return "삼도 문답"
	return String(g["type"])
