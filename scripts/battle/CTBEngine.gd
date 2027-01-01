class_name CTBEngine
extends RefCounted
## CTB v2 전투 엔진(UI 비의존). tools/balance_sim.py Engine 과 1:1 미러.
##  게이지 0→1000 / AP(시작 3+속도 보너스, 턴당 +2, 최대 5) / AP 소모별 게이지 재시작
##  3~5 웨이브 연전 + 웨이브 간 정비 / 미니게임·특수 행동 / 도주(보스 0%) / 포획

signal event(text: String)
signal action_performed(info: Dictionary)

enum State { RUNNING, INTERMISSION, VICTORY, DEFEAT, FLED }

var state: int = State.RUNNING
var allies: Array = []
var enemies: Array = []
var waves: Array = []
var wave_index: int = 0
var hero_turns: int = 0
var defeated: Array = []     ## 격파·제압한 적 전투 스탯(보상 계산)
var captured: Array = []     ## 포획한 적 id
var items: Dictionary = {}   ## 전투 중 소모품 잔량 (id -> qty) — 종료 후 GameState 에 반영
var money_spent: int = 0
var driven_off: int = 0      ## 특수 행동으로 물러나게 한 적 수(둘째부터 돈·물건이 더 든다)
var met: Dictionary = {}     ## 이 싸움에서 마주친 적 id (도감: 싸운 횟수)
var escape: String = ""      ## 어떻게 빠져나왔나: flee 도주 · retreat 웨이브 사이 물러남 · smoke 연막통(벌칙 없음)
var minigame_effects: Dictionary = {}
var minigame_applies_to: String = "final_wave"
var minigame_boss_scale: float = 1.0
var instance_id: String = ""
var enemy_scale: float = 1.0  ## 초반 길 위 싸움의 적 체력·공격 배율(보스 제외). setup 전에 넣는다
var joint_used: Dictionary = {}  ## 이 싸움에서 이미 쓴 협동 기술(웨이브가 바뀌어도 그대로)
var money_bonus: float = 0.0     ## 협동 기술 [장터 한판]: 이겼을 때 엽전 추가 비율
var capture_bonus: float = 0.0   ## 협동 기술 [몰이사냥]: 포획 확률 추가 비율
var at_sea := false              ## 배 위의 싸움(setup 전에 넣는다)
var rng := RandomNumberGenerator.new()
var log_lines: PackedStringArray = []
var _uid := 0


func setup(ally_stats: Array, wave_list: Array, inventory: Dictionary, rng_seed: int = -1) -> void:
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	allies.clear()
	for s in ally_stats:
		var c := Combatant.from_stats(s, "ally")
		_uid += 1
		c.uid = _uid
		allies.append(c)
	items = inventory.duplicate()
	waves = wave_list
	wave_index = 0
	hero_turns = 0
	state = State.RUNNING
	_spawn_wave(0)


func set_minigame(effects: Dictionary, applies_to: String, boss_scale: float) -> void:
	minigame_effects = effects
	minigame_applies_to = applies_to
	minigame_boss_scale = boss_scale


func _emit(text: String) -> void:
	log_lines.append(text)
	event.emit(text)


func living(list: Array) -> Array:
	return list.filter(func(c): return c.is_alive())


func all_living() -> Array:
	return living(allies) + living(enemies)


func _spawn_wave(idx: int) -> void:
	enemies.clear()
	if idx < 0 or idx >= waves.size():
		state = State.VICTORY
		return
	for eid in waves[idx]:
		var row := DataDB.get_row(String(eid))
		if row.is_empty():
			continue
		var est := Combatant.enemy_stats(row)
		if int(est["boss_tier"]) == 0:
			est["hp"] = float(est["hp"]) * enemy_scale
			est["atk"] = float(est["atk"]) * enemy_scale
		var c := Combatant.from_stats(est, "enemy")
		_uid += 1
		c.uid = _uid
		enemies.append(c)
		met[c.id] = true
	for a in allies:  # 웨이브 시작: 게이지 초기화, HP·AP 이월. 둘째 웨이브부터는 첫 차례에도 행동력이 찬다
		a.gauge = 0.0
		a.first_turn = idx == 0
		a.guarding = false
		a.pending_gauge = 0.0
	var names := PackedStringArray()
	for e in enemies:
		if enemies.size() > 1:
			e.wave_slot = names.size() + 1
			e.name += " %d" % e.wave_slot
		names.append(e.name)
	_emit("── 제 %d/%d 웨이브: %s" % [idx + 1, waves.size(), ", ".join(names)])
	var is_final := idx == waves.size() - 1
	if not minigame_effects.is_empty() and (minigame_applies_to == "all_waves" or (minigame_applies_to == "final_wave" and is_final) or (minigame_applies_to == "first_wave" and idx == 0)):
		_apply_minigame()


# ------------------------------------------------------------ 미니게임 효과 (17 시트)
func _apply_minigame() -> void:
	var fx := minigame_effects
	var has_boss := false
	var leader: Combatant = null
	for e in enemies:
		has_boss = has_boss or e.is_boss()
		if leader == null or e.max_hp > leader.max_hp:
			leader = e
	var sc := minigame_boss_scale if has_boss else 1.0
	if fx.has("leader_def_break") and leader:
		leader.add_buff("def_pct", -float(fx["leader_def_break"]) * sc, 999)
		_emit("미니게임 성공! %s 방어구 파괴 (방어 −%d%%)" % [leader.name, int(float(fx["leader_def_break"]) * sc * 100)])
	if fx.has("leader_hp_cut") and leader:
		var cut: float = leader.max_hp * float(fx["leader_hp_cut"]) * sc
		leader.hp = maxf(1.0, leader.hp - cut)
		_emit("선제 저격! %s 체력 −%d" % [leader.name, int(cut)])
	if fx.get("dispel_enemy_buffs", false):
		for e in enemies:
			e.clear_positive_buffs()
		_emit("팔괘 진법 해제! 적 도술 버프 소멸")
	if fx.has("ally_magic_immune_turns"):
		for a in allies:
			a.magic_immune_turns = int(fx["ally_magic_immune_turns"])
		_emit("아군 도술 면역 %d턴" % int(fx["ally_magic_immune_turns"]))
	if fx.has("front_stun_turns"):
		var turns := maxi(1, int(round(float(fx["front_stun_turns"]) * sc)))
		for e in enemies:
			e.add_status("stun", turns)
		_emit("일기토 승리! 적 전열 기절 %d턴 (보스 면역)" % turns)
	if fx.has("formation_break_def"):
		for e in enemies:
			e.add_buff("def_pct", -float(fx["formation_break_def"]) * sc, 999)
		_emit("적 진형 붕괴")
	if fx.get("purify_non_boss_ghosts", false):
		for e in enemies:
			if e.kind == "ghost" and not e.is_boss():
				e.hp = 0.0
				defeated.append(e.row)
				_emit("%s 즉시 성불 (무혈 승리)" % e.name)
	if fx.has("enemy_atk_mult"):
		for e in living(enemies):
			e.atk_mult = 1.0 - (1.0 - float(fx["enemy_atk_mult"])) * sc
			e.atk_mult_turns = int(fx.get("atk_mult_turns", 0))
		_emit("벽사 진언! 적 공격력 약화")
	_check_end()


# ------------------------------------------------------------ 특수 행동(SpecialSystem)
## 방법이 통했다. 고른 적 하나에게만 걸린다: 보통 적은 물러나고(보상은 이긴 것과 같다), 보스는 몇 턴 약해진다.
## 조건·비용은 부르는 쪽(BattleSpecial)이 SpecialSystem.check()/pay() 로 이미 치렀다
func apply_special(target: Combatant, g: Dictionary) -> void:
	if target.is_boss():
		var d := SpecialSystem.boss_debuff(g)
		target.buffs = target.buffs.filter(func(b): return String(b.get("src", "")) != SpecialSystem.BUFF_TAG)  # 겹치지 않고 새로 건다
		for stat in d.keys():
			target.add_buff(String(stat), float(d[stat]), SpecialSystem.boss_turns(), SpecialSystem.BUFF_TAG)
		_emit("%s의 기세가 흔들린다 — %s" % [target.name, SpecialSystem.effect_text(g, target.row)])
	else:
		target.hp = 0.0
		driven_off += 1
		defeated.append(target.row)
		_emit("%s 물러남 (싸우지 않고 물리침)" % target.name)
	_check_end()


# ------------------------------------------------------------ 타임라인
func _time_to_turn(c: Combatant) -> float:
	return maxf(0.0, (Balance.gauge_max() - c.gauge) / c.rate())


## 다음 행동자 결정 + 전원 게이지 진행 (동시 도달 시 아군 우선)
func _advance_to_next() -> Combatant:
	var best: Combatant = null
	var bt := 1.0e18
	for c in all_living():
		var t := _time_to_turn(c)
		if t < bt - 1e-9 or (best != null and absf(t - bt) < 1e-9 and c.side == "ally" and best.side == "enemy"):
			best = c
			bt = t
	if best == null:
		return null
	for c in all_living():
		c.gauge += c.rate() * bt
	best.gauge = Balance.gauge_max()
	return best


## 향후 n턴 예측 (완전판 1.1: 우측 상단 7턴 깃발 타임라인)
func preview(n: int) -> Array:
	var g := {}
	var pool := all_living()
	for c in pool:
		g[c.uid] = c.gauge
	var out := []
	for i in n:
		var best: Combatant = null
		var bt := 1.0e18
		for c in pool:
			var t: float = maxf(0.0, (Balance.gauge_max() - float(g[c.uid])) / c.rate())
			if t < bt - 1e-9 or (best != null and absf(t - bt) < 1e-9 and c.side == "ally" and best.side == "enemy"):  # _advance_to_next 와 같은 순서
				best = c
				bt = t
		if best == null:
			break
		for c in pool:
			g[c.uid] = float(g[c.uid]) + c.rate() * bt
		out.append(best)
		g[best.uid] = Balance.restart_gauge(1)  # 예측은 일반 공격(1AP) 가정
	return out


## 다음 행동자에게 차례를 넘김. AP 충전·지속 피해·기절/홀림 처리 후 행동 가능한 자를 반환.
func begin_next_turn() -> Combatant:
	while state == State.RUNNING:
		var c := _advance_to_next()
		if c == null:
			return null
		if not c.first_turn:
			c.ap = mini(c.ap_max, c.ap + c.ap_regen)
		c.first_turn = false
		c.spent = 0
		c.guarding = false
		c.used_comp = {}
		c.used_basic = {}
		if c.tick_ward():
			_emit("%s 방어막이 풀렸다" % c.name)
		for sid in c.statuses.keys():
			var dot := float(DataDB.status_battle.get(sid, {}).get("dot", 0.0))
			if dot > 0.0:
				var d: float = c.max_hp * dot
				if c.is_boss():
					d = minf(d, 45.0 + 15.0 * float(c.boss_tier))
				c.take_damage(d)
				c.min_ratio = minf(c.min_ratio, c.hp_ratio())
				_emit("%s %s 피해 −%d" % [c.name, DataDB.status_battle[sid].get("name", sid), int(d)])
		if not c.is_alive():
			if c.side == "enemy":
				defeated.append(c.row)
			_check_end()
			continue
		if c.statuses.has("stun"):
			_emit("%s 기절 — 행동 불가" % c.name)
			_finish(c)
			continue
		if c.statuses.has("charm") and rng.randf() < float(DataDB.status_battle.get("charm", {}).get("skip_chance", 0.5)):
			_emit("%s 홀림 — 멍하니 서 있다" % c.name)
			_finish(c)
			continue
		return c
	return null


## 턴 종료: 이번 턴에 쓴 AP 총합으로 게이지 재시작 (+ 자기 게이지 보너스)
func _finish(c: Combatant, _unused: int = 0) -> void:
	c.end_turn()
	c.gauge = Balance.restart_gauge(c.spent) + c.pending_gauge
	c.pending_gauge = 0.0
	if c.id == "hero":
		hero_turns += 1


## 주인공(동료 통합) 턴을 플레이어가 끝낼 때
func end_ally_turn(actor: Combatant) -> void:
	if actor.spent == 0:
		defend(actor)
		return
	_emit("%s 턴 종료 (행동력 %d 사용 → 다음 턴 지연 %d)" % [actor.name, actor.spent, int(-Balance.restart_gauge(actor.spent))])
	_finish(actor)


# ------------------------------------------------------------ 행동
func skill_row(sid: String) -> Dictionary:
	for al in allies:
		if al.joint_skills.has(sid):
			return al.joint_skills[sid]["row"]  # 셋이 맞으면 강해진 값
	var sk := DataDB.skill(sid)
	if sk.is_empty():
		return {"id": "basic", "name": "공격", "target": "enemy", "element": "weapon", "affinity": "weapon", "power": 1.0, "ap_cost": 1, "cooldown": 0}
	return sk


## 기술의 위력. solo_power 가 있는 광역 기술은 맞을 적이 하나뿐이면 그 값(한곳에 몰아 던짐)
static func base_power(sk: Dictionary, foes: int) -> float:
	return float(sk["solo_power"]) if foes == 1 and sk.has("solo_power") else float(sk.get("power", 0.0))


func can_use(actor: Combatant, sid: String) -> bool:
	var sk := skill_row(sid)
	var pm := Balance.party_merge()
	if actor.joint_skills.has(sid):  # 협동 기술: 싸움마다 한 번, 함께할 사람이 이번 턴에 아직 나서지 않았어야 한다
		if joint_used.has(sid) or actor.joint_skills[sid]["cids"].any(func(c): return actor.used_comp.has(c)):
			return false
	if actor.comp_skills.has(sid) and pm.get("companion_skill_once_per_turn", true) and actor.used_comp.has(String(actor.comp_skills[sid]["cid"])):
		return false
	if actor.side == "ally" and pm.get("basic_skill_once_per_turn", false) and int(sk.get("ap_cost", 1)) == 1 and actor.used_basic.has(sid):
		return false
	if sk.get("effects", {}).has("money_cost") and int(sk["effects"]["money_cost"]) > GameState.money - money_spent and actor.side == "ally":
		return false
	return actor.skill_ready(sid) and actor.ap >= int(sk.get("ap_cost", 1))


func _hit(actor: Combatant, t: Combatant, sk: Dictionary, power: float, weak := false) -> int:
	var b: Dictionary = DataDB.overview.get("battle", {})
	var elem := actor.element if String(sk.get("element", "weapon")) == "weapon" else String(sk.get("element", "none"))
	var a := actor.aff if String(sk.get("affinity", "weapon")) == "weapon" else String(sk.get("affinity", "none"))
	var krank := 0
	var neutral := 1.0
	if a in ["yu", "bul", "seon"]:
		krank = int(actor.knowledge.get(a, 0))
	else:  # 무 상성: 생활 지식 최고 랭크 + 고정 배율
		for k in ["sa", "nong", "gong", "sang", "ye"]:
			krank = maxi(krank, int(actor.knowledge.get(k, 0)))
		neutral = float(b.get("neutral_affinity_mult", 1.2))
	var hit_aff := weak or Balance.affinity_beats(a, t.aff)
	var bonus := (1.0 + float(actor.affinity_bonus.get(t.aff, 0.0)) + float(actor.damage_vs.get(t.kind, 0.0)) + float(actor.elem_bonus.get(elem, 0.0))) * neutral
	if actor.side == "enemy":
		bonus *= float(b.get("enemy_damage_mult", 1.0))
	var crit := rng.randf() < actor.crit + float(sk.get("effects", {}).get("crit_bonus", 0.0))
	var di := actor.def_ignore + float(sk.get("effects", {}).get("def_ignore", 0.0))
	var am := float(b.get("affinity_mult_enemy", b.get("affinity_mult", 1.5))) if actor.side == "enemy" else float(b.get("affinity_mult", 1.5))
	return Balance.damage(actor.atk() * power, krank, hit_aff, bonus, crit, t.defense(), di, t.resist(elem), t.flat_red, am)


## 카드에 적는 예상 피해(치명 빼고). 난수와 상태는 그대로 둔다. 통하지 않으면 0
func estimate(actor: Combatant, sid: String, target: Combatant) -> int:
	var sk := skill_row(sid)
	var foes := living(enemies)
	var t: Combatant = target if target != null and target.is_alive() and target.side != actor.side else _auto_target(actor, foes)
	if t == null:
		return 0
	var elem := String(sk.get("element", "weapon"))
	var we: Dictionary = t.ward_effect(elem, actor.element if elem == "weapon" else elem)
	if sk.get("effects", {}).get("dispel", false):  # 때리기 전에 보호막부터 푸는 기술
		we = {"kind": "none", "mult": 1.0}
	if String(we["kind"]) != "none" or (t.magic_immune_turns > 0 and not (elem in ["weapon", "none"])):
		return 0
	var power := base_power(sk, foes.size()) * actor.skill_mult * float(sk.get("effects", {}).get("kind_power", {}).get(t.kind, 1.0))
	if actor.comp_skills.has(sid):
		power *= float(actor.comp_skills[sid].get("mult", 1.0))
	elif actor.joint_skills.has(sid):
		power *= float(actor.joint_skills[sid].get("mult", 1.0))
	power *= float(actor.empower.get("mult", 1.0))
	var seed_state := rng.state
	var crit := actor.crit
	actor.crit = -9.0
	var dmg := _hit(actor, t, sk, power, bool(actor.empower.get("weak", false)))
	actor.crit = crit
	rng.state = seed_state
	return maxi(1, int(dmg * float(we["mult"]) * (Balance.guard_mult() if t.guarding else 1.0)))


func use_skill(actor: Combatant, sid: String, target: Combatant) -> void:
	var sk := skill_row(sid)
	var cost := int(sk.get("ap_cost", 1))
	var tale := ""
	if sk.get("effects", {}).has("one_of"):  # 여러 대목 가운데 하나(전기수의 한 대목)
		var one: Array = sk["effects"]["one_of"]
		var part: Dictionary = one[rng.randi_range(0, one.size() - 1)]
		sk = sk.duplicate()
		sk.merge(part, true)
		tale = " — " + String(part.get("label", ""))
	var eff: Dictionary = sk.get("effects", {})
	actor.ap -= cost
	actor.spent += cost
	if cost == 1:
		actor.used_basic[sid] = true
	var mult := 1.0
	var by_name := ""
	if actor.comp_skills.has(sid):
		actor.used_comp[String(actor.comp_skills[sid]["cid"])] = true
		mult = float(actor.comp_skills[sid].get("mult", 1.0))
		by_name = "[%s] " % actor.comp_skills[sid].get("name", "")
	elif actor.joint_skills.has(sid):
		var jt: Dictionary = actor.joint_skills[sid]
		joint_used[sid] = true
		for c in jt["cids"]:
			actor.used_comp[c] = true
		mult = float(jt.get("mult", 1.0))
		by_name = "[협동 %s] " % JointSystem.names(jt["cids"])
	if eff.has("money_cost") and actor.side == "ally":
		money_spent += int(eff["money_cost"])
	var foes := living(enemies) if actor.side == "ally" else living(allies)
	var friends := living(allies) if actor.side == "ally" else living(enemies)
	var targets := _skill_targets(actor, sk, target, foes, friends)
	var power := base_power(sk, foes.size()) * mult * (actor.skill_mult if actor.side == "ally" else 1.0)
	var magic := not (String(sk.get("element", "weapon")) in ["weapon", "none"])
	var parts := PackedStringArray()
	var hits := []
	var weak := false
	if power > 0.0 and not actor.empower.is_empty():  # 북돋움: 다음 공격 기술 n번
		power *= float(actor.empower.get("mult", 1.0))
		weak = bool(actor.empower.get("weak", false))
		actor.empower["n"] = int(actor.empower["n"]) - 1
		if int(actor.empower["n"]) <= 0:
			actor.empower = {}
	var whiffed := false
	if power > 0.0 and not actor.whiff.is_empty():  # 헛것을 보고 엉뚱한 곳을 친다
		whiffed = rng.randf() < float(actor.whiff["chance"])
		actor.whiff["n"] = int(actor.whiff["n"]) - 1
		if int(actor.whiff["n"]) <= 0:
			actor.whiff = {}
	for t in targets:
		if t == null:
			continue
		var hit_info := {"target": t, "dmg": 0, "heal": 0, "crit": false, "died": false, "miss": false}
		if whiffed and t.side != actor.side:
			hit_info["miss"] = true
			hit_info["whiff"] = true  # 화면에 "면역"이 아니라 "빗나감"
			parts.append("%s 엉뚱한 곳을 친다" % actor.name)
			hits.append(hit_info)
			continue
		if eff.get("dispel", false) and t.side != actor.side:  # 때리기 전에 강화와 보호막부터 푼다
			t.clear_positive_buffs()
			t.ward = {}
			t.ward_turns = 0
			parts.append("%s 강화·보호막 풀림" % t.name)
		if power > 0.0 and t.side != actor.side:
			_strike(actor, t, sk, power * float(eff.get("kind_power", {}).get(t.kind, 1.0)), magic, parts, hit_info, weak)
		_apply_effects(actor, t, sid, eff, mult, parts, hit_info)
		hits.append(hit_info)
	_apply_self_effects(actor, eff, mult, friends, parts, hits)
	if int(sk.get("cooldown", 0)) > 0:
		actor.cooldowns[sid] = int(sk["cooldown"]) + 1  # 사용한 턴 종료 시 1 감소 → 이후 자기 턴 N번 재사용 불가
	_emit("%s%s 「%s」%s(행동력 %d · 남은 %d) %s" % [by_name, actor.name, sk.get("name", sid), tale, cost, actor.ap, ", ".join(parts)])
	action_performed.emit({
		"actor": actor,
		"targets": targets,
		"skill_id": sid,
		"skill_name": String(sk.get("name", sid)),
		"kind": "heal" if (eff.has("heal_pct") or eff.has("party_heal_pct")) else ("buff" if eff.has("buff") and power <= 0.0 else ("magic" if magic else "attack")),
		"element": String(sk.get("element", "weapon")),
		"debuff": eff.has("debuff") or eff.has("status") or eff.has("stun_turns"),
		"hits": hits,
	})
	if actor.side == "enemy":
		_finish(actor)
	_check_end()


func _skill_targets(actor: Combatant, sk: Dictionary, target: Combatant, foes: Array, friends: Array) -> Array:
	var targets := []
	match String(sk.get("target", "enemy")):
		"enemy":
			targets = [target if target and target.is_alive() and target.side != actor.side else _auto_target(actor, foes)]
		"enemies":
			targets = foes
		"ally":
			targets = [target if target and target.is_alive() and target.side == actor.side else _lowest_hp(friends)]
		"allies":
			targets = friends
		_:
			targets = [actor]
	return targets


## 공격 한 번: 피해·약점·무효·흡수·반사
func _strike(actor: Combatant, t: Combatant, sk: Dictionary, power: float, magic: bool, parts: PackedStringArray, hit_info: Dictionary, weak := false) -> void:
	if magic and t.magic_immune_turns > 0:
		parts.append("%s 도술 면역" % t.name)
		hit_info["miss"] = true
	else:
		var dmg := _hit(actor, t, sk, power, weak)
		var raw_elem := String(sk.get("element", "weapon"))
		var we: Dictionary = t.ward_effect(raw_elem, actor.element if raw_elem == "weapon" else raw_elem)
		if float(we["mult"]) != 1.0:
			dmg = int(dmg * float(we["mult"]))
			parts.append("%s 약점을 찔림!" % t.name)
		if String(we["kind"]) == "immune":
			parts.append("%s 「%s」 — 통하지 않는다" % [t.name, t.ward.get("label", "방어막")])
			hit_info["miss"] = true
		elif String(we["kind"]) == "absorb":
			var gain := int(t.heal(minf(0.5, float(dmg) / maxf(t.max_hp, 1.0) * float(t.ward.get("heal", 0.6)))))
			parts.append("%s 「%s」 — 기운을 흡수해 +%d 회복" % [t.name, t.ward.get("label", "방어막"), gain])
			hit_info["heal"] = gain
		else:
			hit_info["crit"] = float(dmg) >= actor.atk() * maxf(0.5, power) * 1.35
			if t.guarding:
				dmg = maxi(1, int(dmg * Balance.guard_mult()))
			var warded: bool = t.has_death_ward() and dmg >= t.hp
			t.take_damage(dmg)
			t.min_ratio = minf(t.min_ratio, t.hp_ratio())
			hit_info["dmg"] = dmg
			parts.append("%s −%d%s%s" % [t.name, dmg, " (방어)" if t.guarding else "", " (불사: 체력 1로 버팀)" if warded else ""])
			if float(we["reflect"]) > 0.0 and actor.is_alive():
				var back := minf(float(dmg) * float(we["reflect"]), actor.max_hp * 0.25)
				actor.take_damage(back)
				actor.min_ratio = minf(actor.min_ratio, actor.hp_ratio())
				parts.append("%s 「%s」 반사 −%d" % [actor.name, t.ward.get("label", "반사"), int(back)])
				if not actor.is_alive():
					parts.append("%s 쓰러짐" % actor.name)
	if not t.is_alive():
		hit_info["died"] = true
		parts.append("%s 쓰러짐" % t.name)
		if t.side == "enemy":
			defeated.append(t.row)
	elif t.is_boss() and not t.enraged and not t.enrage.is_empty() and t.hp_ratio() <= float(t.enrage.get("hp_ratio", 0.3)):
		t.enraged = true
		parts.append("%s 격노!" % t.name)


## 회복·해제·상태이상·강화
func _apply_effects(actor: Combatant, t: Combatant, sid: String, eff: Dictionary, mult: float, parts: PackedStringArray, hit_info: Dictionary) -> void:
	if eff.has("heal_pct") and t.side == actor.side:
		var hm := 1.0 + float(GameState.buff_totals().get("heal_bonus", 0.0)) if actor.side == "ally" else 1.0
		var healed := int(t.heal(float(eff["heal_pct"]) * mult * hm))
		hit_info["heal"] = healed
		parts.append("%s +%d" % [t.name, healed])
	if eff.get("cleanse", false) and t.side == actor.side:
		t.cleanse()
	if eff.has("death_ward") and t.side == actor.side:
		t.add_status("death_ward", int(eff["death_ward"].get("turns", 2)))
		parts.append("%s 쓰러지지 않고 버팀" % t.name)
	if t.side != actor.side and t.is_alive():
		if eff.has("stun_turns"):
			var kinds: Array = eff.get("stun_kinds", [])
			if kinds.is_empty() or t.kind in kinds:
				t.add_status("stun", int(eff["stun_turns"]))
		if eff.has("status") and rng.randf() < float(eff["status"].get("chance", 1.0)):
			t.add_status(String(eff["status"]["id"]), int(eff["status"]["turns"]))
			parts.append("%s %s" % [t.name, DataDB.status_battle.get(String(eff["status"]["id"]), {}).get("name", "")])
		if eff.has("gauge_push"):
			t.gauge = maxf(0.0, t.gauge - float(eff.get("gauge_push_vs", {}).get(t.kind, eff["gauge_push"])))
		if eff.get("break_charge", false) and not t.charge.is_empty():
			t.charge["brk"] = -1.0  # 다음 차례에 기운이 흩어진다(enemy_act)
			parts.append("%s 모으던 기운이 흐트러짐" % t.name)
		if eff.has("whiff"):
			t.whiff = {"n": int(eff["whiff"]["n"]), "chance": float(eff["whiff"]["boss"]) if t.is_boss() else 1.0}
		if eff.has("debuff"):
			for k in eff["debuff"].keys():
				t.add_buff(k, float(eff["debuff"][k]), int(eff.get("buff_turns", 2)), sid)
	if eff.has("buff"):
		var bt: Combatant = t if t.side == actor.side else actor
		for k in eff["buff"].keys():
			bt.add_buff(k, float(eff["buff"][k]) * mult, int(eff.get("buff_turns", 2)), sid)


## 기술 사용자에게 붙는 효과와 아군 전체 회복
func _apply_self_effects(actor: Combatant, eff: Dictionary, mult: float, friends: Array, parts: PackedStringArray, hits: Array) -> void:
	if eff.has("gauge_boost") and actor.side == "ally" and Balance.party_merge().get("gauge_boost_to_self", true):
		actor.pending_gauge += float(eff.get("gauge_boost_sea", eff["gauge_boost"]) if at_sea else eff["gauge_boost"])
	if eff.has("empower"):
		actor.empower = eff["empower"].duplicate()
	money_bonus += float(eff.get("money_bonus", 0.0))
	capture_bonus += float(eff.get("capture_bonus", 0.0))
	if eff.has("taunt_turns"):
		actor.taunt_turns = int(eff["taunt_turns"])
	if eff.has("ward"):  # 보스 방어막: 반사·무효·흡수
		actor.ward = eff["ward"].duplicate()
		actor.ward_turns = int(eff["ward"].get("turns", 1))
		parts.append("%s 「%s」 태세" % [actor.name, actor.ward.get("label", "방어막")])
		_boss_tip("ward_" + String(actor.ward.get("type", "")), _ward_hint(actor.ward))
	if eff.has("charge"):  # 기 모으기: 다음 차례에 큰 기술. brk 비율 이상 깎으면 끊긴다
		actor.charge = {"sid": String(eff["charge"]["skill"]), "hp_at": actor.hp, "brk": float(eff["charge"].get("break_pct", 0.1))}
		parts.append("%s 기를 모은다 — 최대 체력의 %d%% 이상 깎으면 끊긴다. 못 끊으면 [방어]!" % [actor.name, int(float(actor.charge["brk"]) * 100.0)])
		_boss_tip("charge", "기를 모으는 동안 큰 피해를 주면 끊깁니다. 못 끊겠으면 [방어]로 버티세요 — 모은 기운은 다음 차례에 쏟아집니다.")
	if eff.has("party_heal_pct"):
		var phm := 1.0 + float(GameState.buff_totals().get("heal_bonus", 0.0)) if actor.side == "ally" else 1.0
		for f in friends:
			var pheal := int(f.heal(float(eff["party_heal_pct"]) * mult * phm))
			parts.append("%s +%d" % [f.name, pheal])
			hits.append({"target": f, "dmg": 0, "heal": pheal, "crit": false, "died": false, "miss": false})


## 소모품(09 한방약·11 음식·05 전술 소모품) — 1 AP
func use_item(actor: Combatant, item_id: String, target: Combatant, free: bool = false) -> void:
	var row := DataDB.get_row(item_id)
	var effect: Dictionary = row.get("effect", {})
	var q_mult := (1.0 + float(GameState.item_quality.get(item_id, 0.0))) * float(GameState.class_passive().get("consumable_effect_mult", 1.0))
	var t: Combatant = target if target else actor
	if effect.has("flee_guaranteed"):
		var boss := false
		for e in living(enemies):
			if e.is_boss():
				boss = true
				break
		if not boss:
			items[item_id] = int(items.get(item_id, 0)) - 1
			escape = "smoke"
			state = State.FLED
			_emit("%s — 연막 속에 안전하게 이탈했습니다!" % row.get("name", item_id))
			return
	var item_hits := []
	if effect.has("damage"):
		var raw := float(effect["damage"])
		var di := float(effect.get("def_ignore", 0.0))
		var foe_list := living(enemies) if effect.get("aoe", false) else [target if target and target.is_alive() and target.side != actor.side else _auto_target(actor, living(enemies))]
		for foe in foe_list:
			if foe == null or not foe.is_alive():
				continue
			var km := float(effect.get("kind_mult", {}).get(foe.kind, 1.0))
			var d := maxf(1.0, raw * km - foe.defense() * (1.0 - di) * 0.4)
			foe.take_damage(d)
			foe.min_ratio = minf(foe.min_ratio, foe.hp_ratio())
			_emit("%s → %s %s 피해 −%d" % [actor.name, foe.name, row.get("name", item_id), int(d)])
			item_hits.append({"target": foe, "dmg": int(d), "heal": 0, "crit": false, "died": not foe.is_alive(), "miss": false})
			if effect.has("gauge_push"):
				foe.gauge = maxf(0.0, foe.gauge - float(effect["gauge_push"]))
			if effect.has("status") and foe.is_alive():
				foe.add_status(String(effect["status"]), int(effect.get("status_turns", 2)))
			if effect.has("debuff") and foe.is_alive():
				for dk in effect["debuff"].keys():
					foe.add_buff(dk, float(effect["debuff"][dk]), 2, item_id)
			if not foe.is_alive():
				defeated.append(foe.row)
				_emit("%s 쓰러짐" % foe.name)
	if effect.has("death_ward") and t.is_alive():  # 선단 불사환: 3턴 즉사 방지
		var dw: Dictionary = effect["death_ward"]
		t.add_status("death_ward", int(dw.get("turns", 3)))
		_emit("%s 불사(不死) — %d턴 동안 체력이 1 아래로 내려가지 않음" % [t.name, int(dw.get("turns", 3))])
	if effect.has("heal_pct") and t.is_alive() and t.side == actor.side:
		var hb := float(GameState.buff_totals().get("heal_bonus", 0.0))
		var iheal := int(t.heal(float(effect["heal_pct"]) * q_mult * (1.0 + float(DataDB.classes_doc.get("life_effects", {}).get("nong", {}).get("herbal_heal", 0.0)) * int(GameState.party_knowledge().get("nong", 0)) + hb)))
		item_hits.append({"target": t, "dmg": 0, "heal": iheal, "crit": false, "died": false, "miss": false})
	if effect.has("cure"):
		actor.cleanse()
	if effect.has("buff"):
		var bt := t if t.side == actor.side else actor
		for k in effect["buff"].keys():
			bt.add_buff(k, float(effect["buff"][k]) * q_mult, 3)
	items[item_id] = int(items.get(item_id, 0)) - 1
	if not effect.has("damage"):
		_emit("%s → %s 에게 %s 사용" % [actor.name, t.name, GameState.item_display_name(item_id)])
	if not item_hits.is_empty():
		action_performed.emit({"actor": actor, "targets": [t], "skill_id": item_id, "skill_name": String(row.get("name", item_id)),
			"kind": "item", "element": "none", "hits": item_hits})
	if not free and state == State.RUNNING:  # 1AP, 턴은 계속
		actor.ap -= 1
		actor.spent += 1
	_check_end()


## 이번 턴에 아무 행동도 하지 않았을 때만 막는다(다 때리고 공짜로 막지 못하게)
func can_defend(actor: Combatant) -> bool:
	return actor.spent == 0


## 다음 자기 차례가 올 때까지 맞는 공격의 피해를 줄이고 턴을 마친다
func defend(actor: Combatant) -> void:
	if not can_defend(actor):
		end_ally_turn(actor)
		return
	actor.guarding = true
	_emit("%s 방어 태세 — 다음 차례까지 받는 피해 −%d%% (턴 종료)" % [actor.name, roundi((1.0 - Balance.guard_mult()) * 100.0)])
	action_performed.emit({"actor": actor, "targets": [actor], "skill_id": "defend", "skill_name": "방어",
		"kind": "defend", "element": "none", "hits": [{"target": actor, "dmg": 0, "heal": 0, "crit": false, "died": false, "miss": false}]})
	_finish(actor)


func flee_chance() -> float:
	return Balance.flee_chance(living(enemies).map(func(e): return e.row))


func try_flee(actor: Combatant) -> bool:
	var chance := flee_chance()
	if rng.randf() < chance:
		escape = "flee"
		state = State.FLED
		_emit("도주 성공 (%.0f%%)" % (chance * 100))
		return true
	_emit("도주 실패 (%.0f%%) — 턴 종료" % (chance * 100))
	actor.spent += 1
	_finish(actor)
	return false


## [H5] 포획 사전 검증: 도구·AP를 쓰기 전에 불가 사유("" = 가능)
func can_capture(actor: Combatant, tool_row: Dictionary, target: Combatant) -> String:
	if target.is_boss():
		return "보스는 포획할 수 없음"
	if not target.row.get("capturable", false):
		return "포획할 수 없는 대상"
	if target.hp_ratio() > Balance.dying_ratio():
		return "빈사(체력 %d%% 이하) 상태가 아님" % int(Balance.dying_ratio() * 100)
	if actor.ap < 2:
		return "행동력 부족(2 필요)"
	if Balance.capture_chance(tool_row, target.row, target.hp_ratio(), 0.0) <= 0.0:
		return "이 도구로는 잡을 수 없는 대상"
	return ""


func try_capture(actor: Combatant, tool_row: Dictionary, target: Combatant, bonus: float) -> bool:
	var chance := Balance.capture_chance(tool_row, target.row, target.hp_ratio(), bonus)
	var ok := chance > 0.0 and rng.randf() < chance
	actor.ap -= 2
	actor.spent += 2
	if ok:
		target.hp = 0.0
		captured.append(target.id)
		_emit("%s %s 성공! (%.0f%%)" % [target.name, tool_row.get("method", "포획"), chance * 100])
	elif chance <= 0.0:
		_emit("포획 불가 — %s" % ("보스는 포획할 수 없음" if target.is_boss() else "빈사(체력 30% 이하) 상태가 아님"))
	else:
		_emit("%s 포획 실패 (%.0f%%)" % [target.name, chance * 100])
	_check_end()
	return ok


# ------------------------------------------------------------ AI (balance_sim.py 와 동일 규칙)
## 보스 기믹 도움말 — 종류마다 처음 겪을 때 한 번만 전투 기록에 남긴다
func _boss_tip(key: String, text: String) -> void:
	if GameState.flags.get("tip_" + key, false):
		return
	GameState.flags["tip_" + key] = true
	_emit("※ 도움말: " + text)


func _ward_hint(w: Dictionary) -> String:
	match String(w.get("type", "")):
		"reflect":
			return "반사 중에 때리면 피해가 되돌아옵니다. 이 차례에는 [방어]나 회복·강화로 넘기고, 끝난 뒤에 공격하세요."
		"immune":
			var kinds: Array = w.get("kinds", [])
			if "physical" in kinds:
				return "물리 공격이 통하지 않습니다. 도술 같은 속성 기술을 쓰거나 방어하며 풀리길 기다리세요."
			if "magic" in kinds:
				return "속성 기술(도술)이 통하지 않습니다. 무기 공격으로 맞서거나 풀리길 기다리세요."
			return "일부 공격이 통하지 않습니다. 다른 종류의 공격을 쓰세요."
		"absorb":
			return "같은 속성 공격은 먹혀서 오히려 회복해 줍니다. 다른 속성으로 치고, 약점 속성이면 더 크게 들어갑니다."
	return ""


func enemy_act(actor: Combatant) -> void:
	var sid := ""
	if not actor.charge.is_empty():  # 모은 기운을 쏟을지, 끊겼는지
		var ch: Dictionary = actor.charge
		actor.charge = {}
		if float(ch["hp_at"]) - actor.hp >= actor.max_hp * float(ch["brk"]):
			_emit("%s 자세가 무너졌다! 기운이 흩어진다" % actor.name)
			actor.pending_gauge -= 250.0
			_finish(actor)
			return
		use_skill(actor, String(ch["sid"]), _auto_target(actor, living(allies)))
		return
	if not actor.pattern.is_empty():  # 정해진 순서로 돌려 쓴다(못 쓰면 다음 것)
		var n := actor.pattern.size()
		for k in n:
			var cand := String(actor.pattern[(actor.pattern_i + k) % n])
			if cand == "basic" and actor.ap < 1:
				continue
			if cand == "basic" or can_use(actor, cand):
				sid = cand
				actor.pattern_i = (actor.pattern_i + k + 1) % n
				break
	for s in actor.skills:
		if sid != "":
			break
		if can_use(actor, String(s)) and rng.randf() < 0.6:
			sid = String(s)
			break
	if sid == "":
		if actor.ap >= 1:
			sid = "basic"
		else:
			_emit("%s 숨을 고른다" % actor.name)  # 행동력이 없어 쉰다(적은 [방어]를 쓰지 않는다)
			_finish(actor)
			return
	use_skill(actor, sid, _auto_target(actor, living(allies)))


## 자동 전투 한 수 선택 (balance_sim.py Engine.choose 와 동일 우선순위). 반환 {kind, id, target} 또는 {}
func choose(a: Combatant) -> Dictionary:
	var foes := living(enemies)
	if foes.is_empty():
		return {}
	var boss: Combatant = null
	for e in foes:
		if e.is_boss():
			boss = e
	var focus: Combatant = boss if boss else _lowest_hp(foes)
	var usable := []
	var jt := _choose_joint(a, focus, foes)
	if jt != "":
		return {"kind": "skill", "id": jt, "target": focus}
	for s in a.skills:
		if not a.joint_skills.has(String(s)) and can_use(a, String(s)):
			usable.append(String(s))
	if a.hp_ratio() < 0.30 and int(items.get("hr_sipjeon", 0)) > 0 and a.ap >= 1:
		return {"kind": "item", "id": "hr_sipjeon", "target": a}
	var best_heal := ""
	var best_h := 0.0
	for s in usable:
		var sk := skill_row(s)
		var e: Dictionary = sk.get("effects", {})
		var h := maxf(float(e.get("heal_pct", 0.0)), float(e.get("party_heal_pct", 0.0)))
		if String(sk.get("target", "")) in ["ally", "allies", "self"] and h > best_h:
			best_h = h
			best_heal = s
	if best_heal != "" and a.hp_ratio() < 0.55:
		return {"kind": "skill", "id": best_heal, "target": a}
	for s in usable:
		var sk2 := skill_row(s)
		var e2: Dictionary = sk2.get("effects", {})
		if String(sk2.get("target", "")) in ["self", "allies", "ally"] and e2.has("buff") and not e2.has("heal_pct") and not a.has_buff_from(s):
			return {"kind": "skill", "id": s, "target": a}
	for s in usable:
		var sk3 := skill_row(s)
		var e3: Dictionary = sk3.get("effects", {})
		var is_stun: bool = String(e3.get("status", {}).get("id", "")) == "stun"
		if String(sk3.get("target", "")) in ["enemy", "enemies"] and float(sk3.get("power", 0.0)) <= 1.0 and int(sk3.get("ap_cost", 1)) <= 2 \
				and (e3.has("debuff") or e3.has("status")) and not focus.has_buff_from(s) and not (focus.is_boss() and is_stun):
			return {"kind": "skill", "id": s, "target": focus}
	if focus.ward_turns > 0 and String(focus.ward.get("type", "")) == "reflect":
		return {}  # 반사 중에는 공격을 아낀다(턴이 비면 방어 자세)
	var best := ""
	var bs := 0.0
	for s in usable:
		var sk4 := skill_row(s)
		if not (String(sk4.get("target", "")) in ["enemy", "enemies"]) or float(sk4.get("power", 0.0)) <= 0.0:
			continue
		var elem := a.element if String(sk4.get("element", "weapon")) == "weapon" else String(sk4.get("element", "none"))
		if focus.resist(elem) >= 0.5:
			continue
		var wfx: Dictionary = focus.ward_effect(String(sk4.get("element", "weapon")), elem)
		if String(wfx["kind"]) != "none":
			continue  # 무효·흡수 속성은 피한다
		var n := foes.size() if String(sk4["target"]) == "enemies" else 1
		var mult := float(a.comp_skills[s].get("mult", 1.0)) if a.comp_skills.has(s) else 1.0
		var score := base_power(sk4, foes.size()) * mult * n * (1.0 - focus.resist(elem)) * float(wfx["mult"]) / maxf(1.0, float(sk4.get("ap_cost", 1)))
		if score > bs:
			bs = score
			best = s
	if best != "":
		return {"kind": "skill", "id": best, "target": focus}
	if a.ap >= 1 and can_use(a, "basic"):
		if String(focus.ward_effect("weapon", a.element)["kind"]) == "none":
			return {"kind": "skill", "id": "basic", "target": focus}
		var open := foes.filter(func(f): return String(f.ward_effect("weapon", a.element)["kind"]) == "none")
		if not open.is_empty():  # 통하지 않는 적 대신 때릴 수 있는 적을 친다
			return {"kind": "skill", "id": "basic", "target": _lowest_hp(open)}
	return {}


## 자동 전투의 협동 기술: 한 번뿐이라 마지막 웨이브까지 아끼고, 회복·버티기는 위험할 때 쓴다. 쓸 것이 없으면 ""
## (balance_sim.py 에는 협동 기술이 없다)
func _choose_joint(a: Combatant, focus: Combatant, foes: Array) -> String:
	var hp := a.hp_ratio()
	var big := wave_index == waves.size() - 1 and (focus.is_boss() or foes.size() >= 2 or focus.tier >= 3)
	for sid in a.joint_skills.keys():
		if not can_use(a, sid):
			continue
		var sk := skill_row(sid)
		if float(sk.get("power", 0.0)) > 0.0 and focus.ward_turns > 0 and not sk["effects"].get("dispel", false):
			continue
		var ok := false
		match String(sk["joint"].get("ai", "open")):
			"heal": ok = hp < 0.45
			"guard": ok = hp < 0.6 and (big or hp < 0.35)
			"break": ok = big and (focus.ward_turns > 0 or not focus.charge.is_empty() or focus.hp_ratio() < 0.6)
			_: ok = big
		if ok:
			return sid
	return ""


## 자동 턴: AP 가 남는 동안 연속 행동 후 턴 종료
func auto_ally_turn(actor: Combatant) -> void:
	var acted := 0
	while state == State.RUNNING and actor.is_alive() and acted < 12:
		var c := choose(actor)
		if c.is_empty():
			break
		if c["kind"] == "item":
			use_item(actor, String(c["id"]), c["target"])
		else:
			use_skill(actor, String(c["id"]), c["target"])
		acted += 1
	if state != State.RUNNING and state != State.INTERMISSION:
		return
	if acted == 0:
		defend(actor)
	else:
		_finish(actor)


func _auto_target(actor: Combatant, foes: Array) -> Combatant:
	if foes.is_empty():
		return null
	if actor.side == "enemy":
		var taunters := foes.filter(func(f): return f.taunt_turns > 0)
		if taunters.size() > 0:
			return taunters[0]
		return foes[rng.randi_range(0, foes.size() - 1)]
	return _lowest_hp(foes)


func _lowest_hp(list: Array) -> Combatant:
	var best: Combatant = null
	for c in list:
		if c.is_alive() and (best == null or c.hp_ratio() < best.hp_ratio()):
			best = c
	return best


# ------------------------------------------------------------ 종료/웨이브
func _check_end() -> void:
	if state != State.RUNNING:
		return
	if living(allies).is_empty():
		state = State.DEFEAT
		_emit("아군 전멸… 패배")
	elif living(enemies).is_empty():
		if wave_index < waves.size() - 1:
			state = State.INTERMISSION
			_emit("웨이브 돌파! 간이 정비 — 음식/약 복용 후 다음 웨이브로")
		else:
			state = State.VICTORY
			_emit("승리! (주인공 %d턴)" % hero_turns)


func next_wave() -> void:
	if state != State.INTERMISSION:
		return
	wave_index += 1
	state = State.RUNNING
	_spawn_wave(wave_index)


func is_over() -> bool:
	return state in [State.VICTORY, State.DEFEAT, State.FLED]
