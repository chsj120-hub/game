class_name BattleView
extends Control
## 전투 화면(1920×1080): 위 720 = 전장 + 행동 순서, 아래 360 = 내 상태 · 명령 · 전투 기록.

signal battle_finished(result: String, summary: Dictionary)

const TIMELINE_TURNS := 7
## v4(12-11, 시안 전투 A안): 싸우는 장면은 가리지 않고 명령은 아래 창에
const SCENE := Vector2(1920, 720)
const PARTY_PANEL := Rect2(14, 734, 482, 334)    ## 내 상태·동료
const CMD_AREA := Rect2(512, 734, 880, 334)      ## 안내 한 줄 + 명령 버튼
const LOG_PANEL := Rect2(1408, 734, 498, 334)    ## 전투 기록
const BIG_BTN := Vector2(212, 138)
const SMALL_BTN := Vector2(212, 56)
const LIST_BTN := Vector2(434, 54)

var engine: CTBEngine
var instance: Dictionary = {}
var quest_id: String = ""
var current: Combatant = null
var selected_target: Combatant = null
var auto_mode := false
var font: Font
var bar: HFlowContainer
var info_label: Label
var log_label: RichTextLabel
var intermission_left := 0
var used_gimmicks: Dictionary = {}
var _busy := false
var bar_scroll: ScrollContainer
var last_boss_cutin: String = ""
var last_skill_cutin: String = ""
var _comp_cutin: Control
## 한 장에 두 자세가 든 전투 그림 → 컷인에는 기술 자세만 (그림 크기에 대한 비율)
const CUTIN_CROP := {"cp_bari": Rect2(0.47, 0, 0.53, 1), "cp_c10": Rect2(0.46, 0, 0.54, 1)}
## 두 자세가 겹쳐 잘라 낼 수 없는 것은 일반 인물 그림을 쓴다
const CUTIN_PLAIN := ["cp_c56"]
var _cutin_skip := false
var _fx_state: Dictionary = {}  ## uid -> {ox, oy, sx, sy, flash, shake, tilt, pose, pose_t}
var _vfx_list: Array = []       ## [{kind, elem, from_pos, to_pos, t, dur, col}]
var _popups: Array = []         ## [{pos, vy, text, col, t, dur, scale}]
var _hitstop := 0.0
var _cam_shake := 0.0


func _ready() -> void:
	font = (Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	info_label = Label.new()
	info_label.position = CMD_AREA.position + Vector2(4, 0)
	info_label.size = Vector2(CMD_AREA.size.x - 8, 48)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info_label.clip_text = true
	info_label.add_theme_color_override("font_color", Color(1, 0.93, 0.75))
	info_label.add_theme_font_size_override("font_size", 18)
	add_child(info_label)
	# 명령 버튼은 스크롤 상자 안에 — 기술·물품 목록이 길어도 넘치지 않게
	bar_scroll = ScrollContainer.new()
	bar_scroll.position = CMD_AREA.position + Vector2(0, 52)
	bar_scroll.size = Vector2(CMD_AREA.size.x, CMD_AREA.size.y - 52)
	bar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(bar_scroll)
	bar = HFlowContainer.new()
	bar.custom_minimum_size = Vector2(CMD_AREA.size.x - 2, 0)
	bar.add_theme_constant_override("h_separation", 10)
	bar.add_theme_constant_override("v_separation", 8)
	bar_scroll.add_child(bar)
	log_label = RichTextLabel.new()
	log_label.position = LOG_PANEL.position + Vector2(34, 32)
	log_label.size = LOG_PANEL.size - Vector2(64, 62)
	log_label.add_theme_color_override("default_color", Color(0.22, 0.14, 0.06))
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size", 20)
	add_child(log_label)


## 전투 배경: 보스전은 전용 그림(결전 id → 보스 id 순)이 있으면 그것을, 없으면 지역 배경
## assets/battle/boss/<결전id 또는 보스 enemy id>.png (1920x720, 바닥은 지역 배경처럼 y≈600 흙길)
func _pick_background() -> Texture2D:
	var keys: Array = [String(instance.get("id", ""))]
	for wv in instance.get("waves", []):
		for eid in wv:
			if int(DataDB.get_row(String(eid)).get("boss_tier", 0)) > 0:
				keys.append(String(eid))
	for k in keys:
		if k == "":
			continue
		var t := Assets.tex("res://assets/battle/boss/%s.png" % k)
		if t:
			return t
	return Assets.tex("res://assets/battle/bg_%s.png" % GameState.current_region.to_lower())


var _bg_tex: Texture2D


func start(instance_row: Dictionary, q_id: String = "") -> void:
	instance = instance_row
	_bg_tex = _pick_background()
	quest_id = q_id
	used_gimmicks = {}
	auto_mode = false
	selected_target = null
	current = null
	_clear_bar()
	info_label.text = ""
	log_label.clear()
	var mg := String(instance.get("minigame", ""))
	if mg != "":
		_ask_minigame(mg)
	else:
		_begin({}, 1.0)


func _ask_minigame(kind: String) -> void:
	var cfg: Dictionary = DataDB.battle_minigames.get(kind, {})
	_clear_bar()
	info_label.text = "현장 미니게임: %s — 성공 시 적의 선제 방어막을 해체합니다." % cfg.get("name", kind)
	_add_btn("도전하기", _play_minigame.bind(kind, cfg))
	_add_btn("건너뛰기", _begin.bind({}, 1.0))


func _play_minigame(kind: String, cfg: Dictionary) -> void:
	_clear_bar()
	var mg := MinigameBase.create(kind, cfg, String(instance.get("minigame_variant", "")))
	if mg == null:  # [M7] 알 수 없는 미니게임 종류 → 효과 없이 전투 시작
		_begin({}, float(cfg.get("boss_scale", 1.0)))
		return
	add_child(mg)
	mg.finished.connect(_on_minigame_done.bind(cfg))


func _on_minigame_done(ok: bool, cfg: Dictionary) -> void:
	GameState.note("미니게임 %s" % ("성공!" if ok else "실패…"))
	_begin(cfg.get("effects", {}) if ok else {}, float(cfg.get("boss_scale", 1.0)))


func _begin(mg_effects: Dictionary, boss_scale: float) -> void:
	engine = CTBEngine.new()
	engine.event.connect(func(t): log_label.append_text(t + "\n"))
	engine.action_performed.connect(_on_action_performed)
	_fx_state.clear()
	_vfx_list.clear()
	_popups.clear()
	_hitstop = 0.0
	_cam_shake = 0.0
	engine.instance_id = String(instance.get("id", ""))
	if not mg_effects.is_empty():
		engine.set_minigame(mg_effects, String(instance.get("minigame_applies_to", "final_wave")), boss_scale)
	_busy = false  # 끝나기 전에 닫힌 전투의 대기 상태를 물려받지 않게
	engine.setup(GameState.party_combat_stats(), instance.get("waves", []), GameState.inventory)
	var told := {}
	for e in engine.enemies:  # 마주친 적 소개 한 줄(설명이 있는 적만, 같은 종은 한 번)
		var row := DataDB.get_row(e.id)
		if row.has("desc") and not told.has(e.id):
			told[e.id] = true
			log_label.append_text("%s — %s\n" % [e.name, row["desc"]])
	await _maybe_boss_cutin()
	_advance()


# ------------------------------------------------------------ 턴 진행
func _advance() -> void:
	if _busy:
		return
	_busy = true
	_clear_bar()
	var battle_engine := engine
	while true:
		if engine.state == CTBEngine.State.INTERMISSION:
			_show_intermission()
			break
		if engine.is_over():
			_show_result()
			break
		current = engine.begin_next_turn()
		if current == null or engine.state != CTBEngine.State.RUNNING:
			continue
		_refresh_state()
		if current.side == "enemy":
			await get_tree().create_timer(0.4).timeout
			if engine != battle_engine:
				return  # 새 전투가 시작됨 — 예전 차례는 버린다
			if not is_inside_tree() or not visible:  # [M7] 기다리는 사이 전투 창이 닫힘
				_busy = false
				return
			engine.enemy_act(current)
			continue
		if auto_mode:
			await get_tree().create_timer(0.25).timeout
			if engine != battle_engine:
				return
			if not is_inside_tree() or not visible:
				_busy = false
				return
			engine.auto_ally_turn(current)
			continue
		_show_commands()
		break
	_busy = false
	_refresh_state()


func _after_action() -> void:
	selected_target = null
	_advance()


## 주인공 턴 안에서의 한 수 뒤: 전투 상태가 바뀌었으면 진행, AP 가 다 떨어지면 자동 턴 종료, 아니면 계속 선택
func _continue_turn() -> void:
	if engine.state != CTBEngine.State.RUNNING or not current.is_alive():
		_after_action()
		return
	var any := false
	for sid in current.skills:
		if engine.can_use(current, String(sid)):
			any = true
			break
	if current.ap <= 0 or not any:
		engine.end_ally_turn(current)
		_after_action()
		return
	_show_commands()
	_refresh_state()


func _skill_btn_label(sid: String) -> Dictionary:
	var sk := engine.skill_row(sid)
	var cd := maxi(0, int(current.cooldowns.get(sid, 0)) - 1)
	var who := ""
	if current.comp_skills.has(sid):
		who = "%s·" % current.comp_skills[sid].get("name", "")
	var tag := ""
	if current.comp_skills.has(sid) and current.used_comp.has(String(current.comp_skills[sid]["cid"])):
		tag = " (동료 행동 완료)"
	elif int(sk.get("ap_cost", 1)) == 1 and current.used_basic.has(sid):
		tag = " (이번 턴 사용)"
	elif int(current.cooldowns.get(sid, 0)) > 0:
		tag = " (대기 %d턴)" % maxi(1, cd)
	return {
		"text": "%s%s [%dAP]%s" % [who, sk.get("name", sid), int(sk.get("ap_cost", 1)), tag],
		"desc": String(sk.get("desc", "")),
	}


func _split_skills() -> Dictionary:
	var basic := ""
	var hero_actives := []
	var comp_list := []
	for raw_sid in current.skills:
		var sid := String(raw_sid)
		if current.comp_skills.has(sid):
			comp_list.append(sid)
		elif basic == "" and int(engine.skill_row(sid).get("ap_cost", 1)) == 1:
			basic = sid
		else:
			hero_actives.append(sid)
	return {"basic": basic, "hero": hero_actives, "comp": comp_list}


func _show_commands() -> void:
	_clear_bar()
	info_label.text = "▶ %s 차례 — 행동력 %d/%d (이번 턴 %d 사용 → 다음 턴 지연 %d) · 대상: %s" % [current.name, current.ap,
		current.ap_max, current.spent, int(-Balance.restart_gauge(current.spent)), selected_target.name if selected_target else "자동"]
	var split := _split_skills()
	# 윗줄: 자주 쓰는 큰 버튼 4
	var basic := String(split["basic"])
	if basic != "":
		var info_b := _skill_btn_label(basic)
		var bb := _add_btn(String(info_b["text"]).replace(" [", "\n["), _do_skill.bind(basic), BIG_BTN, 24)
		Assets.make_tile(bb, "attack", 58, false)
		bb.tooltip_text = String(info_b["desc"])
		bb.disabled = not engine.can_use(current, basic)
	var hero_acts: Array = split["hero"]
	var hbtn := _add_btn("기술 (%d)" % hero_acts.size(), _open_hero_skills, BIG_BTN, 26)
	Assets.make_tile(hbtn, "skill", 58, false)
	hbtn.disabled = hero_acts.is_empty()
	var comp_sks: Array = split["comp"]
	var cbtn := _add_btn("동료 협공\n(%d)" % comp_sks.size(), _open_comp_skills, BIG_BTN, 24)
	Assets.make_tile(cbtn, "combo", 58, false)
	cbtn.disabled = comp_sks.is_empty()
	var items_btn := _add_btn("물품\n[1AP]", _open_items.bind(false), BIG_BTN, 24)
	Assets.make_tile(items_btn, "item", 58, false)
	items_btn.disabled = current.ap < 1
	# 아랫줄 4 + 턴 종료
	var sp_btn := _add_btn("특수 행동", _open_special, SMALL_BTN, 21)
	Assets.make_tile(sp_btn, "special", 36, false)
	sp_btn.tooltip_text = "기믹(설득·뇌물·유인·제령)·포획"
	sp_btn.disabled = current.ap < 1
	var guard_btn := _add_btn("방어", _cmd.bind("defend"), SMALL_BTN, 21)
	guard_btn.tooltip_text = "방어하고 턴을 마칩니다"
	Assets.make_tile(guard_btn, "guard", 36, false)
	Assets.make_tile(_add_btn("도주", _cmd.bind("flee"), SMALL_BTN, 21), "flee", 36, false)
	Assets.make_tile(_add_btn("자동 전투", _cmd.bind("auto"), SMALL_BTN, 21), "auto", 36, false)
	var end_btn := _add_btn("턴 종료", _cmd.bind("end_turn"), Vector2(878, 56), 24)
	Assets.make_tile(end_btn, "endturn", 36, false)
	end_btn.disabled = current.spent == 0


func _open_hero_skills() -> void:
	_clear_bar()
	info_label.text = "✨ 주인공 전투 기술 (AP %d/%d) — 사용할 기술을 고르세요" % [current.ap, current.ap_max]
	for raw_sid in _split_skills()["hero"]:
		var sid := String(raw_sid)
		var lb := _skill_btn_label(sid)
		var b := _add_btn(String(lb["text"]), _do_skill.bind(sid))
		b.tooltip_text = String(lb["desc"])
		b.disabled = not engine.can_use(current, sid)
	_add_btn("← 뒤로", _show_commands)


func _open_comp_skills() -> void:
	_clear_bar()
	info_label.text = "🤝 동료 협공 기술 (AP %d/%d · 동료당 턴 1회)" % [current.ap, current.ap_max]
	for raw_sid in _split_skills()["comp"]:
		var sid := String(raw_sid)
		var lb := _skill_btn_label(sid)
		var b := _add_btn(String(lb["text"]), _do_skill.bind(sid))
		b.tooltip_text = String(lb["desc"])
		b.disabled = not engine.can_use(current, sid)
	_add_btn("← 뒤로", _show_commands)


func _open_special() -> void:
	_clear_bar()
	info_label.text = "🎯 특수 행동 (AP %d/%d)" % [current.ap, current.ap_max]
	var gm_btn := _add_btn("기믹 (설득·뇌물·유인·제령) [1AP]", _open_gimmicks)
	gm_btn.disabled = current.ap < 1
	var cap_btn := _add_btn("포획 [2AP]", _open_capture)
	cap_btn.disabled = current.ap < 2
	_add_btn("← 뒤로", _show_commands)


func _cmd(kind: String) -> void:
	match kind:
		"defend": engine.defend(current)
		"end_turn": engine.end_ally_turn(current)
		"flee": engine.try_flee(current)
		"auto":
			auto_mode = true
			if current and current.side == "ally" and engine.state == CTBEngine.State.RUNNING:
				engine.auto_ally_turn(current)
		"next_wave":
			engine.remove_meta("im")
			intermission_left = 0
			engine.next_wave()
			await _maybe_boss_cutin()
		"retreat":
			engine.state = CTBEngine.State.FLED
			_show_result()
			return
	_after_action()


func _do_skill(sid: String) -> void:
	var sk := engine.skill_row(sid)
	var sname := String(sk.get("name", ""))
	if float(sk.get("heal", 0.0)) > 0.0 or "회복" in sname or "치유" in sname or "탕" in sname:
		AudioManager.play_sfx("heal")
	elif int(sk.get("ap_cost", 1)) >= 2:
		AudioManager.play_sfx("crit")
	else:
		AudioManager.play_sfx("hit")
	engine.use_skill(current, sid, selected_target)
	selected_target = null
	_continue_turn()


func _maybe_boss_cutin() -> void:
	if engine == null:
		return
	for c in engine.living(engine.enemies):
		if c.is_boss():
			var tex := Assets.boss_cutin(c.id)
			if tex == null:
				continue
			last_boss_cutin = c.id
			if DisplayServer.get_name() == "headless" or not is_inside_tree():
				return
			_cutin_skip = false
			if IntroView.cutscene(["boss/" + c.id], "boss_" + c.id):  # 처음 만나는 강적은 8초 영상 먼저
				await IntroView.current.finished
				if not is_inside_tree() or not visible:
					return
			var overlay := Control.new()
			overlay.position = Vector2.ZERO
			overlay.size = SCENE
			overlay.mouse_filter = Control.MOUSE_FILTER_STOP
			overlay.gui_input.connect(func(ev):
				if ev is InputEventMouseButton and ev.pressed:
					_cutin_skip = true)
			var dim := ColorRect.new()
			dim.size = overlay.size
			dim.color = Color(0.05, 0.03, 0.02, 0.72)
			dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(dim)
			var frame := PanelContainer.new()
			frame.position = Vector2(260, 48)
			frame.size = Vector2(1400, 624)
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fs := StyleBoxFlat.new()
			fs.bg_color = Color(0.1, 0.07, 0.05, 0.95)
			fs.border_color = Color(0.92, 0.72, 0.3)
			fs.set_border_width_all(4)
			frame.add_theme_stylebox_override("panel", fs)
			var pic := TextureRect.new()
			pic.texture = tex
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.add_child(pic)
			overlay.add_child(frame)
			var plate := PanelContainer.new()
			plate.position = Vector2(560, 592)
			plate.size = Vector2(800, 64)
			plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ps := StyleBoxFlat.new()
			ps.bg_color = Color(0.1, 0.06, 0.04, 0.92)
			ps.border_color = Color(0.92, 0.72, 0.3)
			ps.set_border_width_all(2)
			plate.add_theme_stylebox_override("panel", ps)
			var lbl := Label.new()
			lbl.text = "【강적 출현】 " + c.name
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			Assets.title(lbl, 34)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
			plate.add_child(lbl)
			overlay.add_child(plate)
			add_child(overlay)
			var t := 0.0
			while t < 1.4 and not _cutin_skip and is_inside_tree() and visible:
				await get_tree().process_frame
				t += get_process_delta_time()
				if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER):
					_cutin_skip = true
			if is_instance_valid(overlay):
				overlay.queue_free()
			return


## 동료는 평소 화면에 없고, 기술을 쓸 때만 크게 나타났다 사라진다
func _play_skill_cutin(cid: String, skill_name: String = "") -> void:
	if cid == "":
		return
	var tex := Assets.portrait(cid) if cid in CUTIN_PLAIN else Assets.battle_portrait(cid)
	if tex == null:
		return
	last_skill_cutin = cid
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	if _comp_cutin and is_instance_valid(_comp_cutin):
		_comp_cutin.queue_free()
	var box := Control.new()
	box.size = SCENE
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band := ColorRect.new()
	band.position = Vector2(0, 430)
	band.size = Vector2(SCENE.x, 150)
	band.color = Color(0.08, 0.05, 0.03, 0.78)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(band)
	for y in [430.0, 576.0]:
		var edge := ColorRect.new()
		edge.position = Vector2(0, y)
		edge.size = Vector2(SCENE.x, 4)
		edge.color = Color(0.95, 0.78, 0.35)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(edge)
	if CUTIN_CROP.has(cid):
		var part := AtlasTexture.new()
		part.atlas = tex
		var r: Rect2 = CUTIN_CROP[cid]
		part.region = Rect2(r.position * tex.get_size(), r.size * tex.get_size())
		tex = part
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.position = Vector2(-620, 60)
	pic.size = Vector2(560, 660)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pic)
	var words := [[DataDB.display_name(cid), 40, Color(1.0, 0.86, 0.5), 446.0], [skill_name, 54, Color.WHITE, 498.0]]
	for w in words:
		var l := Label.new()
		l.text = w[0]
		l.position = Vector2(640, w[3])
		l.add_theme_font_size_override("font_size", w[1])
		l.add_theme_color_override("font_color", w[2])
		l.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.03))
		l.add_theme_constant_override("outline_size", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	add_child(box)
	_comp_cutin = box
	var tw := box.create_tween()
	tw.tween_property(pic, "position:x", 40.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.8)
	tw.tween_property(box, "modulate:a", 0.0, 0.2)
	tw.tween_callback(box.queue_free)


func _battle_items() -> Array:
	var out := []
	for id in engine.items.keys():
		if int(engine.items[id]) <= 0:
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


func _open_items(free: bool) -> void:
	_clear_bar()
	info_label.text = "소모품 선택 (아군/적군 선택 후 사용)"
	for id in _battle_items():
		_add_btn("%s ×%d" % [GameState.item_display_name(String(id)), int(engine.items[id])], _use_item.bind(String(id), free))
	_add_btn("← 뒤로", _show_intermission if free else _show_commands)


func _use_item(id: String, free: bool) -> void:
	var row := DataDB.get_row(id)
	var tgt_kind := String(row.get("target", "ally"))
	var t: Combatant
	if tgt_kind in ["enemy", "all_enemies"]:
		var foes := engine.living(engine.enemies)
		t = selected_target if selected_target and selected_target.is_alive() and selected_target.side == "enemy" else (foes[0] if not foes.is_empty() else null)
	else:
		t = selected_target if selected_target and selected_target.side == "ally" else _most_wounded(false)  # 선단(불사)도 살아 있는 아군 대상
	var actor: Combatant = current if not free else engine.living(engine.allies)[0]
	engine.use_item(actor, id, t, free)
	if free:
		intermission_left -= 1
		_show_intermission()
	else:
		_continue_turn()


func _most_wounded(include_dead: bool) -> Combatant:
	var best: Combatant = null
	for a in engine.allies:
		if (a.is_alive() or include_dead) and (best == null or a.hp_ratio() < best.hp_ratio()):
			best = a
	return best


func _open_capture() -> void:
	_clear_bar()
	var t: Combatant = selected_target if selected_target and selected_target.side == "enemy" else engine._lowest_hp(engine.living(engine.enemies))
	info_label.text = "포획 대상: %s (HP %d%%) — 빈사(30%% 이하)에서만, 보스 불가" % [t.name if t else "-", int(t.hp_ratio() * 100) if t else 0]
	for id in GameState.inventory.keys():
		var r := DataDB.get_row(id)
		if String(r.get("_sheet", "")) != "08_capture_tools.json:tools" or t == null:
			continue
		var chance := Balance.capture_chance(r, t.row, t.hp_ratio(), CompanionSystem.capture_bonus(r))
		_add_btn("%s(%s) ×%d — %.0f%%" % [r["name"], r.get("method", ""), GameState.count(id), chance * 100], _capture.bind(String(id), t))
	_add_btn("← 뒤로", _open_special)


func _capture(id: String, t: Combatant) -> void:
	var r := DataDB.get_row(id)
	var why: String = engine.can_capture(current, r, t)  # [H5] 도구·AP 쓰기 전에 검사
	if why != "":
		log_label.append_text("포획 불가 — %s\n" % why)
		_show_commands()
		return
	GameState.remove_item(id)
	engine.items[id] = GameState.count(id)
	var ok: bool = engine.try_capture(current, r, t, CompanionSystem.capture_bonus(r))
	if ok:  # 반환값으로만 판정(같은 종을 이미 잡았어도 실패면 동료 중복 획득 없음)
		CompanionSystem.on_captured(t.id, r)
	_continue_turn()


func _open_gimmicks() -> void:
	_clear_bar()
	info_label.text = "비전투 제압/약화 (적마다 1회)"
	for e in engine.living(engine.enemies):
		for g in e.row.get("gimmicks", []):
			var key := "%d:%s" % [e.uid, g["type"]]
			if used_gimmicks.has(key):
				continue
			_add_btn("%s — %s" % [e.name, _gimmick_label(g)], _gimmick.bind(e, g, key))
	_add_btn("← 뒤로", _open_special)


func _gimmick_label(g: Dictionary) -> String:
	match String(g["type"]):
		"bribe": return "뇌물 %d냥" % int(int(g["money"]) * float(GameState.class_passive().get("bribe_mult", 1.0)))
		"persuade": return "설득 (Rank %d)" % int(g.get("min_rank", 1))
		"lure": return "먹이 유인 (%s ×%d)" % [DataDB.display_name(String(g["item"])), int(g.get("qty", 1))]
		"purify": return "제령 (리듬)"
		"riddle": return "수수께끼 문답"
		"debate": return "삼도 문답"
	return String(g["type"])


func _gimmick(e: Combatant, g: Dictionary, key: String) -> void:
	used_gimmicks[key] = true
	var mg_id := String(g.get("minigame", ""))
	if g["type"] in ["purify", "riddle", "debate"]:
		var mg: MinigameBase
		if mg_id == "rhythm" or mg_id == "":
			mg = MinigameBase.create("rhythm", DataDB.battle_minigames.get("rhythm", {}), "제령")
		else:
			mg = MinigameBase.create_from_catalog(mg_id)
		if mg:
			add_child(mg)
			mg.finished.connect(_do_gimmick.bind(e, g))
			return
	_do_gimmick(false, e, g)


func _do_gimmick(mg_ok: bool, e: Combatant, g: Dictionary) -> void:
	var gs := GameState
	var bribe := int(int(g.get("money", 0)) * float(gs.class_passive().get("bribe_mult", 1.0)))
	var ctx := {"money": gs.money - engine.money_spent, "rank": gs.rank, "item_count": gs.count(String(g.get("item", ""))),
		"minigame_success": mg_ok, "has_required_item": gs.has_item(String(g.get("requires_item", ""))),
		"persuade_any_rank": gs.class_passive().get("persuade_any_rank", false)}
	var gg := g.duplicate()
	gg["money"] = bribe
	var err := engine.apply_gimmick(e, gg, ctx)
	if err != "":
		log_label.append_text("기믹 실패: " + err + "\n")
		_show_commands()
		return
	if g["type"] == "bribe":
		engine.money_spent += bribe
	elif g["type"] == "lure":
		gs.remove_item(String(g["item"]), int(g.get("qty", 1)))
	current.ap -= 1  # 기믹 1AP, 턴은 계속
	current.spent += 1
	_continue_turn()


# ------------------------------------------------------------ 정비 · 결과
func _show_intermission() -> void:
	_clear_bar()
	if intermission_left <= 0 and engine.state == CTBEngine.State.INTERMISSION and not engine.has_meta("im"):
		intermission_left = int(DataDB.overview.get("battle", {}).get("wave_intermission_free_actions", 1)) * engine.living(engine.allies).size()
		engine.set_meta("im", true)
	info_label.text = "웨이브 %d/%d 돌파 — 간이 정비 (남은 무료 행동 %d)" % [engine.wave_index + 1, engine.waves.size(), intermission_left]
	if intermission_left > 0:
		_add_btn("한방약/음식 복용", _open_items.bind(true))
	_add_btn("다음 웨이브 ▶", _cmd.bind("next_wave"))
	_add_btn("도주(안전 복귀)", _cmd.bind("retreat"))


func _show_result() -> void:
	_clear_bar()
	var summary := {"money": 0, "reputation": 0, "drops": [], "killed": [], "captured": engine.captured.duplicate(), "hero_turns": engine.hero_turns}
	var result := "fled"
	if engine.state == CTBEngine.State.VICTORY:
		result = "victory"
		var rematch := bool(instance.get("rematch", false))
		for row in engine.defeated:
			var boss_row := int(row.get("boss_tier", 0)) > 0
			summary["money"] += int(int(row.get("money_reward", 0)) * (0.5 if rematch else 1.0))
			if boss_row and not rematch:
				summary["rep_boss"] = int(summary.get("rep_boss", 0)) + int(row.get("rep_reward", 0))
			else:
				summary["reputation"] += int(int(row.get("rep_reward", 0)) * (0.3 if rematch and boss_row else 1.0))
			summary["killed"].append(String(row.get("id", "")))
			for d in row.get("drops", []):
				# 보스 전용 드롭: 퀘스트 첫 결전은 확정, 재전은 확률(원래 비율의 절반 이하)
				var rate := float(d["rate"])
				if boss_row:
					rate = minf(rate * 0.5, 0.5) if (rematch or GameState.flags.get("boss_cleared_" + String(instance.get("id", "")), false)) else 1.0
				if GameState.rng.randf() < rate:
					summary["drops"].append(d["id"])
			var extra := SideSystems.bonus_drop(DataDB.get_row(String(row.get("id", ""))))
			if extra != "":
				summary["drops"].append(extra)
		for d2 in ([] if rematch else instance.get("rewards", {}).get("items", [])):
			if GameState.rng.randf() < float(d2["rate"]):
				summary["drops"].append(d2["id"])
		if String(instance.get("id", "")) == "hunt":
			GameState.add_knowledge_xp("nong", int(DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {}).get("hunt_nong", 12)) + 3)
	elif engine.state == CTBEngine.State.DEFEAT:
		result = "defeat"
	GameState.sync_after_battle(engine)
	info_label.text = {"victory": "승리! 명성 +%d · 엽전 +%d냥 · 전리품 %d · 포획 %d (주인공 %d턴)" % [int(summary["reputation"]) + int(summary.get("rep_boss", 0)), summary["money"], summary["drops"].size(), summary["captured"].size(), engine.hero_turns],
		"defeat": "패배… 가까운 주막으로 후송됩니다", "fled": "무사히 빠져나왔습니다."}[result]
	_add_btn("필드로 돌아가기", func(): battle_finished.emit(result, summary))
	_refresh_state()


# ------------------------------------------------------------ 입력·그리기
func _gui_input(ev: InputEvent) -> void:
	if engine == null or not (ev is InputEventMouseButton) or not ev.pressed:
		return
	for c in engine.allies + engine.enemies:
		if c.is_alive() and _slot_rect(c).has_point(ev.position):
			selected_target = c
			if current and current.side == "ally" and engine.state == CTBEngine.State.RUNNING and not _busy:
				_show_commands()
			_refresh_state()
			return


## 머리 위 정보판 자리(그림에서 실제로 보이는 윗부분 바로 위)
func _plate_rect(c: Combatant) -> Rect2:
	var foot := _fighter_center(c)
	var top := GROUND_Y - _visible_height(c) - PLATE.y - 8.0
	return Rect2(Vector2(foot.x - PLATE.x / 2.0, clampf(top, 128.0, GROUND_Y - PLATE.y)), PLATE)


func _visible_height(c: Combatant) -> float:
	var tex := _fighter_tex(c)
	if tex == null:
		return 160.0
	var key := tex.get_instance_id()
	if not _used_top.has(key):
		var img := tex.get_image()
		if img == null:
			_used_top[key] = 0.0
		else:
			if img.is_compressed():
				img.decompress()
			_used_top[key] = float(img.get_used_rect().position.y) / maxf(1.0, img.get_height())
	var h := (PIXEL_H if tex.has_meta("pixel") else FIGHTER_H) * (1.25 if c.is_boss() else 1.0)
	return h * (1.0 - float(_used_top[key]))


## 눌러서 대상을 고르는 자리 = 정보판 + 몸
func _slot_rect(c: Combatant) -> Rect2:
	var p := _plate_rect(c)
	return Rect2(p.position, Vector2(p.size.x, GROUND_Y - p.position.y + 12.0))


func _draw() -> void:
	var cam_off := Vector2.ZERO
	if _cam_shake > 0.2:
		cam_off = Vector2(randf_range(-_cam_shake, _cam_shake), randf_range(-_cam_shake * 0.7, _cam_shake * 0.7))
	draw_set_transform(cam_off, 0.0, Vector2.ONE)
	var bgt := _bg_tex if _bg_tex else Assets.tex("res://assets/battle/bg_%s.png" % GameState.current_region.to_lower())
	if bgt:
		draw_texture_rect(bgt, Rect2(Vector2.ZERO, SCENE), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, SCENE), Color(0.1, 0.09, 0.12))
		draw_rect(Rect2(0, 430, SCENE.x, 120), Color(0.16, 0.13, 0.1))
	if engine == null:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_draw_bottom()
		return
	for c in engine.allies + engine.enemies:
		_draw_fighter(c)
	_draw_vfx_and_popups()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_timeline()
	for c in engine.allies + engine.enemies:
		_draw_slot(c)
	_draw_bottom()
	_draw_party()


func _draw_bottom() -> void:
	draw_rect(Rect2(0, SCENE.y, 1920, 1080 - SCENE.y), Color(0.29, 0.18, 0.09))
	draw_rect(Rect2(0, SCENE.y, 1920, 6), Color(0.85, 0.65, 0.23))
	if _panel_style == null:  # [P1] 창 스타일은 한 번만 만듦(매 프레임 StyleBox 할당 제거)
		_panel_style = Assets.frame_style("lattice_panel", 34, 0, 0)
		if _panel_style == null:
			_panel_style = Assets.panel_style("battle", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18))
		_order_style = Assets.frame_style("scroll_btn", 24, 0, 0)
		if _order_style == null:
			_order_style = _panel_style
	draw_style_box(_panel_style, PARTY_PANEL)
	draw_style_box(_panel_style, LOG_PANEL)


## 위쪽: 향후 7턴 행동 순서(둥근 말) + 웨이브. x 1030 부터는 튜토리얼 안내창 자리
func _draw_timeline() -> void:
	if _order_style == null:
		_draw_bottom()
	var ink := Color(0.17, 0.11, 0.05)
	draw_style_box(_order_style, Rect2(330, 10, 684, 106))
	draw_string(font, Vector2(358, 70), "차례", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
	if _timeline_dirty:  # [P1] 행동 순서 시뮬레이션은 턴 상태가 바뀔 때만
		_timeline = engine.preview(TIMELINE_TURNS)
		_timeline_dirty = false
	var x := 440.0
	var idx := 0
	for c in _timeline:
		var r := 31.0 if idx == 0 else 25.0
		var at := Vector2(x + idx * 62, 63)
		draw_circle(at, r + 4.0, Color(1.0, 0.82, 0.25) if idx == 0 else Color(0.96, 0.93, 0.85))
		draw_circle(at, r, Color(0.18, 0.42, 0.82) if c.side == "ally" else Color(0.76, 0.22, 0.16))
		draw_string(font, at + Vector2(-r, 6), c.name.left(2), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 17, Color.WHITE)
		idx += 1
	draw_string(font, Vector2(872, 56), "웨이브 %d/%d" % [engine.wave_index + 1, engine.waves.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink)
	draw_string(font, Vector2(872, 86), "내 턴 %d" % engine.hero_turns, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.4, 0.28, 0.14))


## 아래 왼쪽: 주인공 상태 + 동행 동료
func _draw_party() -> void:
	if engine.allies.is_empty():
		return
	var hero: Combatant = engine.allies[0]
	var o := PARTY_PANEL.position
	var ink := Color(0.17, 0.11, 0.05)
	var face := Assets.tex("res://assets/portraits/hud/hero_%s.png" % GameState.class_id)
	if face == null:
		face = Assets.tex("res://assets/portraits/hero_%s.png" % GameState.class_id)
	var box := Rect2(o + Vector2(34, 32), Vector2(78, 78))
	draw_rect(box, Assets.PORTRAIT_BG)
	if face:
		var side := minf(face.get_width(), face.get_height())
		draw_texture_rect_region(face, box, Rect2((face.get_width() - side) / 2.0, 0, side, side))
	draw_string(font, o + Vector2(126, 62), hero.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, ink)
	draw_string(font, o + Vector2(126, 96), "공격 %d · 방어 %d" % [int(hero.atk()), int(hero.defense())], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.36, 0.25, 0.12))
	draw_string(font, o + Vector2(34, 148), "체력", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink)
	Assets.draw_bar(self, Rect2(o + Vector2(104, 126), Vector2(340, 30)), hero.hp_ratio(), Color("d43d2b"), "%d / %d" % [int(hero.hp), int(hero.max_hp)], 19)
	draw_string(font, o + Vector2(34, 188), "행동력", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink)
	Assets.draw_ap(self, o + Vector2(122, 181), hero.ap, hero.ap_max, minf(40.0, 320.0 / maxf(1.0, hero.ap_max)), 13.0)
	if GameState.party.is_empty():
		draw_string(font, o + Vector2(34, 238), "동행 동료 없음", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.45, 0.35, 0.22))
		return
	draw_string(font, o + Vector2(34, 222), "동행 동료 (행동력 +%d/턴)" % (hero.ap_regen - int(DataDB.overview.get("battle", {}).get("ap", {}).get("per_turn", 2))), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.45, 0.25, 0.08))
	var n := 0
	for cid in GameState.party:
		var c := String(cid)
		var r := Rect2(o + Vector2(32 + (n % 2) * 212, 232 + (n / 2) * 34), Vector2(206, 31))
		var acted := hero.used_comp.has(c)
		draw_rect(r, Color(1.0, 0.97, 0.89) if not acted else Color(0.72, 0.68, 0.6))
		draw_rect(r, Color(0.79, 0.6, 0.31), false, 2.0)
		var pt := Assets.portrait(c)
		if pt:
			draw_texture_rect(pt, Rect2(r.position + Vector2(3, 2), Vector2(27, 27)), false)
		var star := int(GameState.companions.get(c, {}).get("star", 1))
		draw_string(font, r.position + Vector2(34, 22), "%s ★%d%s" % [DataDB.display_name(c), star, " 완료" if acted else ""], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 38, 17, ink)
		n += 1


var _panel_style: StyleBox
var _order_style: StyleBox
var _used_top: Dictionary = {}  ## 그림 id -> 위쪽 빈 부분 비율
const PLATE := Vector2(236, 82)
var _timeline: Array = []
var _timeline_dirty := true


## 턴 상태가 바뀜 → 타임라인 다시 계산 + 다시 그리기
func _refresh_state() -> void:
	_timeline_dirty = true
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or engine == null:
		return
	if _hitstop > 0.0:
		_hitstop = maxf(0.0, _hitstop - delta)
		queue_redraw()
		return
	_cam_shake = maxf(0.0, _cam_shake - delta * 32.0)
	for uid in _fx_state.keys():
		var st: Dictionary = _fx_state[uid]
		st["ox"] = lerpf(float(st["ox"]), 0.0, minf(1.0, delta * 11.0))
		st["oy"] = lerpf(float(st["oy"]), 0.0, minf(1.0, delta * 11.0))
		st["sx"] = lerpf(float(st["sx"]), 1.0, minf(1.0, delta * 12.0))
		st["sy"] = lerpf(float(st["sy"]), 1.0, minf(1.0, delta * 12.0))
		st["flash"] = maxf(0.0, float(st["flash"]) - delta * 5.0)
		st["shake"] = maxf(0.0, float(st["shake"]) - delta * 2.5)
		if float(st["pose_t"]) > 0.0:
			st["pose_t"] = float(st["pose_t"]) - delta
			if float(st["pose_t"]) <= 0.0:
				st["pose"] = "idle"
		if bool(st.get("dead", false)):
			st["tilt"] = lerpf(float(st["tilt"]), 0.42, minf(1.0, delta * 6.0))
	for i in range(_vfx_list.size() - 1, -1, -1):
		_vfx_list[i]["t"] = float(_vfx_list[i]["t"]) + delta
		if float(_vfx_list[i]["t"]) >= float(_vfx_list[i]["dur"]):
			_vfx_list.remove_at(i)
	for i in range(_popups.size() - 1, -1, -1):
		var pop: Dictionary = _popups[i]
		pop["t"] = float(pop["t"]) + delta
		pop["pos"] = Vector2(pop["pos"]) + Vector2(0.0, float(pop["vy"]) * delta)
		pop["vy"] = float(pop["vy"]) * 0.94
		if float(pop["t"]) >= float(pop["dur"]):
			_popups.remove_at(i)
	queue_redraw()


func _get_fx(uid: int) -> Dictionary:
	if not _fx_state.has(uid):
		_fx_state[uid] = {"ox": 0.0, "oy": 0.0, "sx": 1.0, "sy": 1.0, "flash": 0.0, "shake": 0.0, "tilt": 0.0, "pose": "idle", "pose_t": 0.0, "dead": false}
	return _fx_state[uid]


func _fighter_center(c: Combatant) -> Vector2:
	if c == null or engine == null:
		return Vector2(760.0, GROUND_Y)
	var list := engine.allies if c.side == "ally" else engine.enemies
	var i := maxi(0, list.find(c))
	var gap := minf(280.0, 700.0 / maxf(1.0, engine.enemies.size() - 1.0))
	var cx := (440.0 - i * 190.0) if c.side == "ally" else (1090.0 + i * gap)
	return Vector2(cx, GROUND_Y)


func _on_action_performed(info: Dictionary) -> void:
	var actor: Combatant = info.get("actor")
	if actor == null:
		return
	var used := String(info.get("skill_id", ""))
	if actor.comp_skills.has(used):
		_play_skill_cutin(String(actor.comp_skills[used].get("cid", "")), String(info.get("skill_name", "")))
	var kind := String(info.get("kind", "attack"))
	var elem := String(info.get("element", "weapon"))
	var afx := _get_fx(actor.uid)
	var dir := 1.0 if actor.side == "ally" else -1.0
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

	var from_p := _fighter_center(actor) + Vector2(0, -110)
	var elem_col: Color = {"yu": Color(0.45, 0.72, 1.0), "bul": Color(1.0, 0.84, 0.32), "seon": Color(0.5, 0.96, 0.86), "fire": Color(1.0, 0.45, 0.18), "water": Color(0.35, 0.76, 1.0)}.get(elem, Color(1.0, 0.92, 0.72))
	var any_dmg := false
	var any_crit := false
	for h in info.get("hits", []):
		var tgt: Combatant = h.get("target")
		if tgt == null:
			continue
		var tp := _fighter_center(tgt) + Vector2(0, -110)
		var dmg := int(h.get("dmg", 0))
		var heal := int(h.get("heal", 0))
		var crit := bool(h.get("crit", false))
		var died := bool(h.get("died", false))
		var tfx := _get_fx(tgt.uid)
		if dmg > 0:
			any_dmg = true
			if crit:
				any_crit = true
			tfx["ox"] = dir * (34.0 if not crit else 48.0)
			tfx["sx"] = 0.86
			tfx["sy"] = 1.15
			tfx["flash"] = 1.0
			tfx["shake"] = 0.24
			tfx["pose"] = "hit"  # 맞는 동작(스트립이 없으면 평소 그림)
			tfx["pose_t"] = 0.4
			tfx["pose_len"] = 0.4
			if died:
				tfx["dead"] = true
			_vfx_list.append({"kind": kind, "elem": elem, "from_pos": from_p, "to_pos": tp, "t": 0.0, "dur": 0.32, "col": Color(1.0, 0.75, 0.25) if crit else elem_col})
			_popups.append({"pos": tp + Vector2(randf_range(-16, 16), -45), "vy": -78.0, "text": ("치명! −" if crit else "−") + str(dmg),
				"col": Color(1.0, 0.86, 0.25) if crit else Color(1.0, 0.42, 0.35), "t": 0.0, "dur": 0.85, "scale": 26 if crit else 20})
		elif heal > 0:
			_vfx_list.append({"kind": "heal", "elem": "heal", "from_pos": from_p, "to_pos": tp, "t": 0.0, "dur": 0.42, "col": Color(0.35, 0.95, 0.52)})
			_popups.append({"pos": tp + Vector2(0, -45), "vy": -68.0, "text": "+%d" % heal, "col": Color(0.42, 0.98, 0.55), "t": 0.0, "dur": 0.85, "scale": 21})
		elif bool(h.get("miss", false)):
			_popups.append({"pos": tp + Vector2(0, -40), "vy": -50.0, "text": "면역", "col": Color(0.85, 0.9, 1.0), "t": 0.0, "dur": 0.7, "scale": 17})
		elif kind in ["defend", "buff"]:
			_vfx_list.append({"kind": "shield", "elem": "none", "from_pos": from_p, "to_pos": tp, "t": 0.0, "dur": 0.38, "col": Color(0.95, 0.82, 0.35)})
	if DisplayServer.get_name() != "headless" and any_dmg:
		_hitstop = 0.055 if any_crit else 0.035
		_cam_shake = 8.5 if any_crit else 3.5
	queue_redraw()


func _draw_vfx_and_popups() -> void:
	for v in _vfx_list:
		var prog := clampf(float(v["t"]) / maxf(0.01, float(v["dur"])), 0.0, 1.0)
		var p: Vector2 = v["to_pos"]
		var col: Color = v["col"]
		var a := (1.0 - prog)
		var kind := String(v["kind"])
		if kind == "attack":
			var s0 := p + Vector2(-58.0, -52.0).lerp(Vector2(56.0, 48.0), prog * 0.4)
			var s1 := p + Vector2(-20.0, -20.0).lerp(Vector2(64.0, 56.0), minf(1.0, prog * 1.4))
			draw_line(s0, s1, Color(col.r, col.g, col.b, a), 10.0 * a + 2.0)
			draw_line(s0 + Vector2(0, -14), s1 + Vector2(0, 14), Color(1, 1, 1, a * 0.85), 4.0)
			draw_arc(p, 24.0 + prog * 54.0, -0.8, 1.2, 16, Color(col.r, col.g, col.b, a * 0.7), 5.0 * a)
		elif kind == "magic":
			draw_arc(p, 18.0 + prog * 72.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, a), 6.0 * a + 1.0)
			draw_circle(p, (1.0 - prog) * 32.0, Color(col.r, col.g, col.b, a * 0.35))
		elif kind == "heal":
			draw_arc(p + Vector2(0, 20.0 - prog * 50.0), 34.0 + prog * 28.0, 0.0, TAU, 24, Color(0.4, 0.96, 0.55, a), 4.0)
		elif kind == "shield":
			draw_arc(p, 48.0 + prog * 14.0, -PI * 0.45, PI * 0.45, 18, Color(col.r, col.g, col.b, a * 0.85), 6.0)
	for pop in _popups:
		var prog := clampf(float(pop["t"]) / maxf(0.01, float(pop["dur"])), 0.0, 1.0)
		var a := 1.0 - maxf(0.0, (prog - 0.55) / 0.45)
		var col: Color = pop["col"]
		var pp: Vector2 = pop["pos"]
		var fsz := int(pop["scale"])
		draw_string_outline(font, pp, String(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, fsz, 5, Color(0.08, 0.04, 0.02, a))
		draw_string(font, pp, String(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, fsz, Color(col.r, col.g, col.b, a))


const GROUND_Y := 600.0  ## 캐릭터 발 위치(전투 배경 흙길 높이)
const FIGHTER_H := 230.0
const PIXEL_H := 256.0  ## 도트(128px) 캐릭터는 정확히 2배
var _pixel_cache: Dictionary = {}  ## 원본 경로 -> 2배 확대본(흐려지지 않게)


func _pixel_x2(src: Texture2D) -> Texture2D:
	var key := src.resource_path
	if not _pixel_cache.has(key):
		var img := src.get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		var big := ImageTexture.create_from_image(img)
		big.set_meta("pixel", true)
		_pixel_cache[key] = big
	return _pixel_cache[key]


var _strips := {}  ## "id/동작" → 프레임 목록 (characters/<id>/<동작>_strip.png)


func _strip_frames(id: String, pose: String) -> Array:
	var key := id + "/" + pose
	if not _strips.has(key):
		var out: Array = []
		var strip := Assets.sprite_sheet(id, pose + "_strip")
		if strip:
			var img := strip.get_image()
			if img.is_compressed():
				img.decompress()
			var h := img.get_height()
			for i in int(img.get_width() / float(h)):
				var cell := img.get_region(Rect2i(i * h, 0, h, h))
				cell.resize(h * 2, h * 2, Image.INTERPOLATE_NEAREST)
				var t := ImageTexture.create_from_image(cell)
				t.set_meta("pixel", true)
				out.append(t)
		_strips[key] = out
	return _strips[key]


## 전투 캐릭터 그림: 주인공 = 필드 걷기/공격 도트, 적 = 도트(동작 스트립이 있으면 프레임)/고화질 초상
func _fighter_tex(c: Combatant, pose: String = "idle", progress := 0.0) -> Texture2D:
	if pose != "idle" and c.side != "ally":
		var fr := _strip_frames(c.id, pose)
		if not fr.is_empty():
			return fr[clampi(int(progress * fr.size()), 0, fr.size() - 1)]
	if c.side == "ally" and engine.allies.find(c) == 0:
		if pose == "attack":
			var atk := Assets.sprite_sheet("hero_" + GameState.class_id, "attack")
			if atk:
				return _pixel_x2(atk)
		var sheet := Assets.sprite_sheet("hero_" + GameState.class_id, "idle")
		if sheet:
			return _pixel_x2(sheet)
	# 적·보스 세트: 전투 = 도트(characters/<id>/idle.png), 보스전 대화 = 일러스트(portraits/boss/<id>.png)
	var px := Assets.sprite_sheet(c.id, "idle")
	if px:
		return _pixel_x2(px) if px.get_height() <= 128 else px
	return Assets.boss_art(c.id)


func _draw_fighter(c: Combatant) -> void:
	var st := _get_fx(c.uid)
	var prog := 1.0 - float(st["pose_t"]) / maxf(0.01, float(st.get("pose_len", 0.45)))
	var tex := _fighter_tex(c, String(st["pose"]), prog)
	if tex == null:
		return
	var base := _fighter_center(c)
	var list := engine.allies if c.side == "ally" else engine.enemies
	var i := list.find(c)
	var ts := tex.get_size()
	var pixel := tex.has_meta("pixel")
	var h := (PIXEL_H if pixel else FIGHTER_H) * (1.25 if c.is_boss() else 1.0)
	var w := h * ts.x / ts.y
	var breath := sin(Time.get_ticks_msec() / 280.0 + float(i) * 1.1) if c.is_alive() else 0.0
	var sx := float(st["sx"]) * (1.0 - breath * 0.015)
	var sy := float(st["sy"]) * (1.0 + breath * 0.025)
	var shake_x := (randf_range(-6.0, 6.0) if float(st["shake"]) > 0.0 else 0.0)
	var pos_foot := base + Vector2(float(st["ox"]) + shake_x, float(st["oy"]))
	draw_ellipse_shadow(Vector2(base.x + float(st["ox"]) * 0.5, GROUND_Y), w * (0.3 if pixel else 0.4) * sx)

	var dw := w * sx
	var dh := h * sy
	var rect := Rect2(Vector2(-dw / 2.0, -dh), Vector2(dw, dh))
	var tilt := (float(st["tilt"]) * (1.0 if c.side == "enemy" else -1.0)) if not c.is_alive() else 0.0
	var mod := Color(1, 1, 1, 1) if c.is_alive() else Color(0.45, 0.35, 0.35, 0.42)
	if float(st["flash"]) > 0.05:
		var f := float(st["flash"])
		mod = Color(1.0 + f * 1.8, 1.0 + f * 1.8, 1.0 + f * 1.8, mod.a)
	elif c == current:
		mod = Color(1.12, 1.10, 0.96, 1.0)
	draw_set_transform(pos_foot, tilt, Vector2.ONE)
	draw_texture_rect(tex, rect, false, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static var _unit_shadow := PackedVector2Array()  ## [P1] 24점 단위 타원(한 번만 계산)
var _shadow_pts := PackedVector2Array()


func draw_ellipse_shadow(center: Vector2, rx: float) -> void:
	if _unit_shadow.is_empty():
		for k in 24:
			var a := TAU * k / 24.0
			_unit_shadow.append(Vector2(cos(a), sin(a) * 0.22))
	_shadow_pts.resize(24)
	for k in 24:
		_shadow_pts[k] = center + _unit_shadow[k] * rx
	draw_colored_polygon(_shadow_pts, Color(0, 0, 0, 0.25))


## 캐릭터 머리 위: 크림 이름판 — 이름·속성 / 체력 막대(숫자) / 행동 차례 게이지 / 행동력 구슬·상태
func _draw_slot(c: Combatant) -> void:
	var r := _plate_rect(c)
	var ally := c.side == "ally"
	var edge := Color("2f5f9e") if ally else Color("9e3222")
	if c == current:
		edge = Color("f2a900")
	elif c == selected_target:
		edge = Color("2e9e4f")
	if _plate_box == null:
		_plate_box = StyleBoxFlat.new()
		_plate_box.set_corner_radius_all(12)
	_plate_box.bg_color = Color("fff3d9") if c.is_alive() else Color("b9b1a2")
	_plate_box.border_color = edge
	_plate_box.set_border_width_all(5 if c == current or c == selected_target else 3)
	draw_style_box(_plate_box, r)
	var ink := Color("2e1a0a")
	var w := r.size.x - 20
	var title: String = ("【보스】" if c.is_boss() else "") + c.name + " [%s]" % {"yu": "유", "bul": "불", "seon": "선"}.get(c.aff, "무")
	var title_font: Font = Assets.font_title if Assets.font_title else font
	var title_size := 18
	while title_size > 12 and title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > w:  # 긴 이름은 글자를 줄인다
		title_size -= 1
	draw_string(title_font, r.position + Vector2(10, 22), title, HORIZONTAL_ALIGNMENT_CENTER, w, title_size, ink)
	Assets.draw_bar(self, Rect2(r.position + Vector2(10, 29), Vector2(w, 22)), c.hp_ratio(), Color("4a9b3c") if ally else Color("d43d2b"), "%d / %d" % [int(c.hp), int(c.max_hp)], 15)
	draw_rect(Rect2(r.position + Vector2(12, 53), Vector2((w - 4) * clampf(c.gauge / Balance.gauge_max(), 0, 1), 4)), Color("e09a12"))
	var shown := mini(c.ap_max, 6)
	Assets.draw_ap(self, r.position + Vector2(20, 69), mini(c.ap, shown), shown, 18.0, 5.5)
	var flags := PackedStringArray()
	for sid in c.statuses.keys():
		flags.append(String(DataDB.status_battle.get(sid, {}).get("name", sid)))
	if c.taunt_turns > 0: flags.append("도발")
	if c.enraged: flags.append("격노")
	if c.ward_label() != "": flags.append(c.ward_label())
	if c.atk_mult < 1.0: flags.append("약화")
	var extra := " ".join(flags) if flags.size() > 0 else "공 %d 방 %d" % [int(c.atk()), int(c.defense())]
	var left := 22.0 + shown * 18.0
	draw_string(font, r.position + Vector2(left, 75), extra, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - left - 10, 14, Color("a8340f") if flags.size() > 0 else Color("6b5234"))


var _plate_box: StyleBoxFlat


func _clear_bar() -> void:
	for ch in bar.get_children():
		ch.queue_free()


func _add_btn(text: String, cb: Callable, min_size := LIST_BTN, font_size := 21) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.clip_text = true
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(cb)
	bar.add_child(b)
	return b
