class_name BattleFx
extends RefCounted
## 타격 연출·프레임 갱신 (BattleView 에서 분리).


static func _get_fx(host, uid: int) -> Dictionary:
	if not host._fx_state.has(uid):
		host._fx_state[uid] = {"ox": 0.0, "oy": 0.0, "sx": 1.0, "sy": 1.0, "flash": 0.0, "shake": 0.0, "tilt": 0.0, "pose": "idle", "pose_t": 0.0, "dead": false}
	return host._fx_state[uid]


const ALLY_X := 440.0  ## 주인공이 서는 자리(FieldView 가 걷는 자리와 잇는다)


## 등장: 주인공은 걷던 자리에서 물러서고, 적은 오른쪽 밖에서 차례로 걸어 나온다. k = 0→1
static func enter_offset(host, c: Combatant) -> Vector2:
	var k: float = host.enter_k
	if k >= 1.0:
		return Vector2.ZERO
	if c.side == "ally":
		var from: float = FieldView.hero_screen_x() if host.backdrop else ALLY_X + 260.0
		return Vector2((from - ALLY_X) * (1.0 - smoothstep(0.0, 0.85, k)), -absf(sin(k * PI * 3.0)) * 12.0 * (1.0 - k))
	var i: int = host.engine.enemies.find(c)
	var e := clampf(k * 1.5 - 0.15 * mini(i, 3), 0.0, 1.0)
	return Vector2(1000.0 * pow(1.0 - e, 2.0), -absf(sin(e * PI * 4.0)) * 14.0 * (1.0 - e))


static func _fighter_center(host, c: Combatant) -> Vector2:
	if c == null or host.engine == null:
		return Vector2(760.0, host.ground_y)
	var list = host.engine.allies if c.side == "ally" else host.engine.enemies
	var i = maxi(0, list.find(c))
	var gap = minf(280.0, 700.0 / maxf(1.0, host.engine.enemies.size() - 1.0))
	var cx = (ALLY_X - i * 190.0) if c.side == "ally" else (1090.0 + i * gap)
	return Vector2(cx, host.ground_y)


## 전투 초상 컷인은 흐름을 끊으므로 각성 기술(sk_awk_*)과 3AP 특수 기술에만 쓴다. 2AP 일반 기술은 모션·이펙트만.
static func _cutin_worthy(host, sid: String) -> bool:
	return sid.begins_with("sk_awk_") or int(host.engine.skill_row(sid).get("ap_cost", 1)) >= 3


static func _on_action_performed(host, info: Dictionary) -> void:
	var actor: Combatant = info.get("actor")
	if actor == null:
		return
	if host.quick():  # 자동 전투 [바로]: 쓰러진 모습만 남기고 연출은 건너뛴다
		for h in info.get("hits", []):
			if bool(h.get("died", false)):
				host._get_fx(h["target"].uid)["dead"] = true
		return
	var used = String(info.get("skill_id", ""))
	if actor.joint_skills.has(used):
		BattleCutin.play_joint(host, actor.joint_skills[used]["cids"], used, String(info.get("skill_name", "")))
	elif actor.comp_skills.has(used):
		var act_cid := String(actor.comp_skills[used].get("cid", ""))
		if _cutin_worthy(host, used):
			host._play_skill_cutin(act_cid, String(info.get("skill_name", "")))
		if act_cid != "":
			host._comp_act = {"cid": act_cid, "t": 0.0, "dur": 0.72, "is_spirit": CompanionSystem.is_spirit(act_cid)}
	var kind = String(info.get("kind", "attack"))
	var elem = String(info.get("element", "weapon"))
	var afx = host._get_fx(actor.uid)
	var dir = 1.0 if actor.side == "ally" else -1.0
	if kind in ["attack", "magic"]:
		afx["ox"] = dir * (105.0 if kind == "attack" else 34.0)
		afx["oy"] = -14.0 if kind == "attack" else -6.0
		afx["sx"] = 1.14
		afx["sy"] = 0.88
		afx["pose"] = "attack"
		afx["pose_t"] = 0.45
		afx["pose_len"] = 0.45
	else:
		afx["sx"] = 0.94
		afx["sy"] = 1.08
		afx["pose"] = "attack"
		afx["pose_t"] = 0.35
		afx["pose_len"] = 0.35

	var from_p = host._fighter_center(actor) + Vector2(0, -110)
	var elem_col: Color = {"yu": Color(0.45, 0.72, 1.0), "bul": Color(1.0, 0.84, 0.32), "seon": Color(0.5, 0.96, 0.86), "fire": Color(1.0, 0.45, 0.18), "water": Color(0.35, 0.76, 1.0)}.get(elem, Color(1.0, 0.92, 0.72))
	var any_dmg = false
	var any_crit = false
	for h in info.get("hits", []):
		var tgt: Combatant = h.get("target")
		if tgt == null:
			continue
		var tp = host._fighter_center(tgt) + Vector2(0, -110)
		var dmg = int(h.get("dmg", 0))
		var heal = int(h.get("heal", 0))
		var crit = bool(h.get("crit", false))
		var died = bool(h.get("died", false))
		var tfx = host._get_fx(tgt.uid)
		if dmg > 0:
			any_dmg = true
			if crit:
				any_crit = true
			tfx["trail"] = maxf(tfx.get("trail", 0.0), tfx.get("last_hp", tgt.hp_ratio()))
			tfx["ox"] = dir * (44.0 if crit else 28.0)
			tfx["sx"] = 0.93
			tfx["sy"] = 1.06
			tfx["flash"] = 1.0
			tfx["shake"] = 0.18 if crit else 0.11
			tfx["pose"] = "hit"  # 맞는 동작(스트립이 없으면 평소 그림)
			tfx["pose_t"] = 0.4
			tfx["pose_len"] = 0.4
			if died:
				tfx["dead"] = true
			var feet: Vector2 = tp + Vector2(0, 110)
			if not BattleSheets.add(host._vfx_list, BattleSheets.BY_ELEMENT.get(elem, "slash"), feet, tp, actor.side == "enemy"):
				host._vfx_list.append({"kind": kind, "elem": elem, "from_pos": from_p, "to_pos": tp, "t": 0.0, "dur": 0.32, "col": Color(1.0, 0.75, 0.25) if crit else elem_col})
			elif crit:
				BattleSheets.add(host._vfx_list, "crit", feet, tp, false)
			host._popups.append({"pos": tp + Vector2(-dir * 68, -22), "vy": -138.0, "text": ("치명! −" if crit else "−") + str(dmg),
				"col": Color("ffdc65") if crit else Color("ff9276"), "t": 0.0, "dur": 0.82, "scale": 36 if crit else 29})
		elif heal > 0:
			tfx["trail"] = 0.0
			if not BattleSheets.add(host._vfx_list, "heal", tp + Vector2(0, 110), tp, false):
				host._vfx_list.append({"kind": "heal", "elem": "heal", "from_pos": from_p, "to_pos": tp, "t": 0.0, "dur": 0.42, "col": Color(0.35, 0.95, 0.52)})
			host._popups.append({"pos": tp + Vector2(0, -45), "vy": -68.0, "text": "+%d" % heal, "col": Color(0.42, 0.98, 0.55), "t": 0.0, "dur": 0.85, "scale": 21})
		elif bool(h.get("miss", false)):
			host._popups.append({"pos": tp + Vector2(0, -40), "vy": -50.0, "text": "빗나감" if h.get("whiff", false) else "면역", "col": Color(0.85, 0.9, 1.0), "t": 0.0, "dur": 0.7, "scale": 17})
		elif kind in ["defend", "buff"]:
			var sheet := "shield" if kind == "defend" else "buff"
			if not BattleSheets.add(host._vfx_list, sheet, tp + Vector2(0, 110), tp, tgt.side == "enemy"):
				host._vfx_list.append({"kind": "shield", "elem": "none", "from_pos": from_p, "to_pos": tp, "t": 0.0, "dur": 0.38, "col": Color(0.95, 0.82, 0.35)})
		elif bool(info.get("debuff", false)) and tgt.side != actor.side:
			BattleSheets.add(host._vfx_list, "curse", tp + Vector2(0, 110), tp, false)
	if DisplayServer.get_name() != "headless" and any_dmg:
		host._hitstop = 0.08 if any_crit else 0.04
		host._cam_shake = 6.0 if any_crit else 2.0
	host.queue_redraw()
