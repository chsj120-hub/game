extends SceneTree
## 협동 기술 14가지: 자리 맞추기 · 셋이 맞을 때 · 싸움마다 한 번 · 효과 하나하나 · 화면(협공 창·도감·동료창) · 각성기 10개와 불사 효과
## godot --headless --path . -s tests/joint_skill_test.gd

var fail := false
var gs
var db
var JS
var ENG

## 기술마다 짤 수 있는 두 사람(또는 셋)
const DUO := {
	"sk_jt_table": ["cp_heojun", "cp_c03"], "sk_jt_drive": ["cp_chakho", "cp_c43"], "sk_jt_market": ["cp_bobusang", "cp_c38"],
	"sk_jt_waterway": ["cp_c28", "cp_c45"], "sk_jt_geomancy": ["cp_c12", "cp_namsago"], "sk_jt_rumor": ["cp_hwangjini", "cp_c23"],
	"sk_jt_debate": ["cp_yulgok", "cp_c54"], "sk_jt_imjin": ["cp_c15", "cp_yisunsin"], "sk_jt_sejong": ["cp_c10", "cp_pakyeon"],
	"sk_jt_silhak": ["cp_jeongyakyong", "cp_c04"], "sk_jt_painting": ["cp_kimhongdo", "cp_sinyunbok"], "sk_jt_story": ["cp_c57", "cp_c54"],
	"sk_jt_gut": ["cp_jeju_simbang", "cp_c37"], "sk_jt_threeways": ["cp_heojun", "cp_samyeong", "cp_jeonuchi"]}
const TRIO := {"sk_jt_table": "cp_c46", "sk_jt_imjin": "cp_seosan", "sk_jt_sejong": "cp_c11", "sk_jt_silhak": "cp_c08", "sk_jt_painting": "cp_c19", "sk_jt_story": "cp_c56"}


func check(ok: bool, what: String) -> void:
	print("[JOINT] ", "✓ " if ok else "✗ ", what)
	if not ok:
		fail = true


func _party(ids: Array) -> void:
	gs.companions = {}
	gs.party = []
	for c in ids:
		gs.companions[c] = {"star": 1, "dupes": 0, "tier": 3, "captured": false, "bond": 0}
		gs.party.append(c)


## 적 두 무리(둘째 무리는 웨이브 확인용)로 싸움을 열고 주인공 차례를 만든다
func _open(ids: Array, waves: Array = [["en_bandit", "en_wolf"]]) -> Array:
	_party(ids)
	var e = ENG.new()
	e.setup(gs.party_combat_stats(), waves, {}, 11)
	var h = e.allies[0]
	h.ap = 8
	h.used_comp = {}
	for f in e.enemies:
		f.max_hp = 5000.0
		f.hp = 5000.0
	return [e, h]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	JS = load("res://scripts/systems/JointSystem.gd")
	ENG = load("res://scripts/battle/CTBEngine.gd")
	gs.new_game("cls_eosa")
	var ids: Array = db.table("12_enemies.json", "enemies").filter(func(r): return int(r.get("tier", 1)) == 1 and int(r.get("boss_tier", 0)) == 0)
	var hum := String(ids.filter(func(r): return r["kind"] == "human")[0]["id"])
	var beast := String(ids.filter(func(r): return r["kind"] == "beast")[0]["id"])
	var ghost := String(ids.filter(func(r): return r["kind"] == "ghost")[0]["id"])
	var boss := String(db.table("12_enemies.json", "enemies").filter(func(r): return int(r.get("boss_tier", 0)) > 0)[0]["id"])
	var pair := [[hum, beast]]

	# 1. 자리 맞추기
	check(JS.rows().size() == 14 and DUO.size() == 14, "협동 기술 14가지")
	var miss := []
	for sid in DUO:
		_party(DUO[sid])
		var got: Dictionary = JS.for_party(gs.party)
		if not got.has(sid) or got[sid]["cids"].size() != DUO[sid].size() or got[sid]["trio"]:
			miss.append(sid)
		_party([DUO[sid][0]])
		if not JS.for_party(gs.party).is_empty():
			miss.append(sid + " 혼자")
	check(miss.is_empty(), "맞는 두 사람이면 나오고 혼자면 안 나온다 %s" % [miss])
	for sid in TRIO:
		_party(DUO[sid] + [TRIO[sid]])
		var g: Dictionary = JS.for_party(gs.party).get(sid, {})
		if g.is_empty() or not g["trio"] or g["cids"].size() != 3 or String(g["row"]["desc"]) == String(db.skill(sid)["desc"]):
			miss.append(sid + " 셋")
	check(miss.is_empty(), "셋이 맞으면 강해진 값으로 바뀐다 %s" % [miss])
	_party(["cp_c21", "cp_c21"])
	check(not JS.for_party(["cp_heojun", "cp_c21"]).has("sk_jt_table"), "의원 둘로는 밥상이 안 차려진다")

	# 2. 14가지 모두 실제로 쓴다: 오류 없음 · 한 번뿐 · 두 사람의 차례를 씀
	var bad := []
	for sid in DUO:
		var o := _open(DUO[sid], [[hum, beast], [hum]])
		var e = o[0]
		var h = o[1]
		h.hp = h.max_hp * 0.4
		if not e.can_use(h, sid):
			bad.append(sid + " 못 씀")
			continue
		var ap: int = h.ap
		e.use_skill(h, sid, e.enemies[0])
		if h.ap != ap - 3 or e.can_use(h, sid) or DUO[sid].any(func(c): return not h.used_comp.has(c)):
			bad.append(sid)
		h.used_comp = {}
		h.ap = 8
		e.state = ENG.State.INTERMISSION
		e.next_wave()
		if e.can_use(h, sid):
			bad.append(sid + " 다음 웨이브에서 또 씀")
	check(bad.is_empty(), "14가지 모두 쓸 수 있고 싸움마다 한 번, 함께 나선 동료의 차례를 쓴다 %s" % [bad])
	var o2 := _open(DUO["sk_jt_table"], pair)
	o2[1].used_comp = {"cp_heojun": true}
	check(not o2[0].can_use(o2[1], "sk_jt_table"), "이번 턴에 이미 나선 동료가 있으면 못 쓴다")

	# 3. 효과 하나하나
	var o := _open(DUO["sk_jt_table"], pair)
	o[1].hp = o[1].max_hp * 0.3
	o[1].add_status("poison", 3)
	o[0].use_skill(o[1], "sk_jt_table", null)
	check(o[1].hp_ratio() > 0.55 and not o[1].statuses.has("poison"), "약이 되는 밥상: 회복 + 해독 (체력 %.0f%%)" % (o[1].hp_ratio() * 100))

	o = _open(DUO["sk_jt_drive"], pair)
	o[0].use_skill(o[1], "sk_jt_drive", null)
	check(o[0].enemies[1].statuses.has("stun") and not o[0].enemies[0].statuses.has("stun") and o[0].capture_bonus > 0.1, "몰이사냥: 짐승만 기절, 포획 확률 증가")

	o = _open(DUO["sk_jt_market"], pair)
	for f in o[0].enemies:
		f.gauge = 600.0
	o[0].use_skill(o[1], "sk_jt_market", null)
	check(o[0].enemies[0].gauge == 200.0 and o[0].enemies[1].gauge == 450.0 and is_equal_approx(o[0].money_bonus, 0.3), "장터 한판: 사람은 더 많이 늦어지고 엽전 +30%")

	o = _open(DUO["sk_jt_waterway"], pair)
	var o3 := _open(DUO["sk_jt_waterway"], pair)
	o3[0].at_sea = true
	o[0].use_skill(o[1], "sk_jt_waterway", null)
	o3[0].use_skill(o3[1], "sk_jt_waterway", null)
	check(o[1].pending_gauge == 350.0 and o3[1].pending_gauge == 550.0, "물길 산길: 배 위에서 더 빠르다")

	o = _open(DUO["sk_jt_geomancy"], pair)
	var d0: float = o[0].enemies[0].defense()
	o[0].use_skill(o[1], "sk_jt_geomancy", null)
	check(o[0].enemies.all(func(f): return f.buffs.size() > 0) and o[0].enemies[0].defense() < maxf(d0, 0.01), "산천을 읽다: 방어·저항 감소")

	o = _open(DUO["sk_jt_debate"], pair)
	o[0].enemies[0].ward = {"mult": 0.0}
	o[0].enemies[0].ward_turns = 3
	o[0].enemies[0].add_buff("atk_pct", 0.5, 5, "x")
	o[0].use_skill(o[1], "sk_jt_debate", null)
	check(o[0].enemies[0].ward_turns == 0 and o[0].enemies[0].hp < 5000.0, "밤샘 토론: 보호막을 풀고 때린다")

	o = _open(DUO["sk_jt_imjin"], pair)
	o[0].use_skill(o[1], "sk_jt_imjin", null)
	o[1].end_turn()
	o[1].take_damage(99999.0)
	var alive1: bool = o[1].is_alive()
	o[1].end_turn()
	o[1].take_damage(99999.0)
	var alive2: bool = o[1].is_alive()
	o[1].end_turn()
	o[1].take_damage(99999.0)
	check(alive1 and alive2 and not o[1].is_alive(), "임진년의 맹세: 적의 공격이 두 번 돌아오는 동안 버티고 그 뒤에는 풀린다")

	o = _open(DUO["sk_jt_sejong"], pair)
	o[0].use_skill(o[1], "sk_jt_sejong", null)
	var n0 := int(o[1].empower["n"])
	o[1].ap = 8
	o[0].use_skill(o[1], "sk_basic_strike", o[0].enemies[0])
	o[0].use_skill(o[1], "sk_basic_strike", o[0].enemies[0])
	check(n0 == 2 and o[1].empower.is_empty(), "세종의 사람들: 공격 기술 두 번 뒤에 풀린다")

	o = _open(DUO["sk_jt_silhak"], pair)
	o[0].enemies[0].charge = {"sid": "sk_basic_strike", "hp_at": 5000.0, "brk": 0.5}
	o[0].use_skill(o[1], "sk_jt_silhak", o[0].enemies[0])
	var hp0: float = o[1].hp
	o[0].enemy_act(o[0].enemies[0])
	check(o[1].hp == hp0 and o[0].enemies[0].charge.is_empty(), "실사구시: 모으던 기운이 흩어진다")

	o = _open(DUO["sk_jt_painting"], pair)
	o[0].use_skill(o[1], "sk_jt_painting", null)
	hp0 = o[1].hp
	var got_hits := []
	o[0].action_performed.connect(func(info): got_hits.append_array(info["hits"]))
	o[0].use_skill(o[0].enemies[0], "sk_basic_strike", o[1])
	check(got_hits.size() == 1 and got_hits[0].get("whiff", false), "빗나간 공격은 화면에 '빗나감'으로 뜬다")
	var dodged: bool = o[1].hp == hp0
	o[0].use_skill(o[0].enemies[0], "sk_basic_strike", o[1])
	check(dodged and o[1].hp < hp0, "그림 속으로: 다음 공격 한 번만 빗나간다")
	var hit_n := 0
	for k in 60:
		o = _open(DUO["sk_jt_painting"], [[boss]])
		o[0].rng.seed = 500 + k
		o[0].use_skill(o[1], "sk_jt_painting", null)
		hp0 = o[1].hp
		o[0].use_skill(o[0].enemies[0], "sk_basic_strike", o[1])
		hit_n += int(o[1].hp < hp0)
	check(hit_n > 10 and hit_n < 40, "그림 속으로: 우두머리는 가끔 맞힌다 (60번 가운데 %d번)" % hit_n)

	var seen := {}
	for k in 40:
		o = _open(DUO["sk_jt_story"], pair)
		o[0].rng.seed = k
		o[1].hp = o[1].max_hp * 0.4
		o[0].use_skill(o[1], "sk_jt_story", null)
		seen["heal" if o[1].hp_ratio() > 0.5 else ("hit" if o[0].enemies[0].hp < 5000.0 else "laugh")] = true
	check(seen.size() == 3, "전기수의 한 대목: 세 대목이 모두 나온다 %s" % [seen.keys()])

	var dmg := {}
	for foe in [hum, ghost]:
		o = _open(DUO["sk_jt_gut"], [[foe]])
		o[0].enemies[0].res_map = {}
		o[0].enemies[0].aff = "none"
		o[0].use_skill(o[1], "sk_jt_gut", null)
		dmg[foe] = 5000.0 - o[0].enemies[0].hp
	check(dmg[ghost] > dmg[hum] * 1.3, "넋을 달래는 굿: 귀신에게 더 세다 (%d > %d)" % [dmg[ghost], dmg[hum]])

	o = _open(DUO["sk_jt_threeways"], pair)
	o[1].hp = o[1].max_hp * 0.3
	o[0].use_skill(o[1], "sk_jt_threeways", null)
	check(o[1].hp_ratio() > 0.6 and bool(o[1].empower.get("weak", false)), "세 갈래 길: 회복 + 다음 공격 상성")

	# 4. 각성기: 동료 전원(같은 기술을 둘이 나눠 쓰면 전투에서 한 사람 것이 빠지므로 겹치지 않게), 바리공주 불사
	var left := []
	var awk_ids := {}
	for c in db.table("13_companions.json", "companions"):
		var awk := String(c.get("awakened_skill", ""))
		if awk == "" or awk_ids.has(awk):
			left.append(c["name"])
			continue
		awk_ids[awk] = true
		_party([c["id"]])
		gs.awakened_companions[c["id"]] = true
		load("res://scripts/systems/CompanionSystem.gd").set_selected_skill(c["id"], awk)
		o = _open([c["id"]], pair)
		o[1].hp = o[1].max_hp * 0.3
		var foe_hp: float = o[0].enemies[0].hp
		var my_hp: float = o[1].hp
		if not o[0].can_use(o[1], awk):
			left.append(String(c["name"]) + " 못 씀")
			continue
		o[0].use_skill(o[1], awk, o[0].enemies[0] if String(db.skill(awk)["target"]) in ["enemy", "enemies"] else o[1])
		if o[0].enemies[0].hp >= foe_hp and o[1].hp <= my_hp and o[1].buffs.is_empty():
			left.append(String(c["name"]) + " 효과 없음")
	gs.awakened_companions = {}
	gs.companion_active_skill = {}
	check(left.is_empty() and awk_ids.size() == 79, "동료 %d명 모두 저마다의 각성기를 쓸 수 있다 %s" % [awk_ids.size(), left])
	o = _open(["cp_bari"], pair)
	o[1].skills.append("sk_awk_bari")
	o[0].use_skill(o[1], "sk_awk_bari", null)
	o[1].end_turn()
	o[1].take_damage(99999.0)
	check(o[1].is_alive(), "바리공주 각성기: 쓰러지지 않고 버틴다")

	# 5. 자동 전투가 협동 기술을 쓴다(끝까지 돌아도 멈추지 않음)
	var used := 0
	for sid in DUO:
		o = _open(DUO[sid], [[hum, beast], [hum, beast]])
		for f in o[0].enemies:
			f.hp = 60.0
		o[1].max_hp = 900.0  # 새 게임 주인공이 둘째 무리까지 버티게
		o[1].hp = 900.0 if String(db.skill(sid)["joint"]["ai"]) in ["open", "break"] else 350.0
		var guard := 0
		while guard < 400 and not o[0].is_over():
			guard += 1
			if o[0].state == ENG.State.INTERMISSION:
				o[0].next_wave()
				continue
			var a = o[0].begin_next_turn()
			if a == null:
				continue
			if a.side == "enemy":
				o[0].enemy_act(a)
			else:
				o[0].auto_ally_turn(a)
		if guard >= 400:
			bad.append(sid + " 멈춤")
		used += int(not o[0].joint_used.is_empty())
	check(bad.is_empty() and used >= 9, "자동 전투도 협동 기술을 쓴다 (14판 가운데 %d판)" % used)

	# 6. 화면: 협공 창 · 도감 · 동료창 · 발견 기록 · 저장
	gs.flags.erase("joint_sk_jt_table")
	_party(["cp_heojun", "cp_c03"])
	JS.discover()
	check(bool(gs.flags.get("joint_sk_jt_table", false)), "처음 맞으면 도감에 적힌다")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state()))
	gs.flags = {}
	gs.deserialize_state(saved)
	check(JS.known("sk_jt_table"), "저장하고 불러와도 남는다")
	var items: Array = load("res://scripts/ui/modals/CodexEntries.gd").joints(false)
	check(items.size() == 14 and items.filter(func(x): return int(x["dim"]) == 0).size() >= 1 and String(items[0]["detail"]).contains("〔창작〕"), "도감 [인물]에 14칸, 창작 표시")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	gs.new_game("cls_eosa")
	_party(["cp_heojun", "cp_c03", "cp_c46"])
	var bv = load("res://scripts/battle/BattleView.gd").new()
	root.add_child(bv)
	bv.start({"id": "t", "waves": [[hum]]})
	for i in 400:
		await process_frame
		if bv.current != null and bv.current.side == "ally" and not bv._busy:
			break
	var has_btn := false
	if bv.current != null and bv.current.side == "ally":
		bv.current.ap = 8
		bv._open_comp_skills()
		for b in bv.find_children("*", "Button", true, false):
			if b.text.contains("약이 되는 밥상") and not b.disabled:
				has_btn = true
		bv._do_skill("sk_jt_table")
	check(has_btn and bv.last_skill_cutin == "sk_jt_table" and bv.engine.joint_used.has("sk_jt_table"), "협공 창에서 눌러 쓸 수 있다")
	var ex = load("res://scripts/ui/modals/ExpeditionModal.gd").new()
	root.add_child(ex)
	ex.open()
	var shown := false
	for l in ex.find_children("*", "Label", true, false):
		shown = shown or l.text.contains("협동 기술 「약이 되는 밥상」")
	check(shown, "동료창에 지금 쓸 수 있는 협동 기술이 보인다")

	print("[JOINT] ", "PASS" if not fail else "FAIL")
	quit(1 if fail else 0)
