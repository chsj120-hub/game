class_name Dashboard
extends Control
## 아래 쪽빛 띠(1920×172): 마을과 걷기에서 함께 쓴다.
##  초상(장착 창) · 이름과 살림 · 게이지 4 | 길에서 하는 일(한지 카드 6) | 배낭·퀘스트·동료·메뉴(둥근 금테) · 지도(Main 이 끝에 둔다)
## 띠 바로 위에 기록 한 줄이 있고, 누르면 지난 기록이 펼쳐진다. 초상·카드·메뉴 창은 띠 위로 솟는다.

signal command(cmd: String)

const H := 172.0
const ACTIONS := [["camp", "야영", "camp"], ["search", "탐색", "search"], ["gather", "채집", "gather"], ["hunt", "사냥", "hunt"], ["stop", "정지", "stop"], ["ff", "빨리", "fast"]]
const QUICK := [["bag", "배낭", "bag"], ["quest", "퀘스트", "quest"], ["party", "동료", "party"]]
const MENU := [["here", "거점"], ["event", "이벤트"], ["ledger", "무역장부"], ["equip", "장착"], ["recipes", "제작법"], ["codex", "도감"], ["knowledge", "지식"], ["help", "도움말"], ["settings", "설정"], ["quit", "종료"]]
const GAUGES := [["hp", "체력", Color("c43a2b"), "heart"], ["satiety", "포만", Color("cf8f1d"), "rice"], ["fatigue", "피로", Color("3d7fb0"), "drop"], ["weight", "짐", Color("4c8a3b"), "bundle"]]
const WARN := "#ffb8a0"
const CARD := Vector2(112, 168)
const CARD_X := 716.0

var status_box: RichTextLabel   ## 이름·살림
var warn_box: RichTextLabel     ## 알아 둘 것(승급·과적·병)
var log_box: RichTextLabel      ## 지난 기록(펼침)
var log_line: Label             ## 가장 새 기록 한 줄
var log_panel: Panel
var portrait: Control
var bars: Dictionary = {}
var buttons: Array = []
var menu_pop: Panel
var menu_btn: Button


func _ready() -> void:
	var bg := TextureRect.new()
	bg.texture = UiKit.tex("bar")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	_build_log()
	_build_status()
	_build_actions()
	_build_quick()
	_build_menu_pop()
	GameState.stats_changed.connect(_queue_refresh)
	GameState.log_message.connect(_on_log)
	refresh()


## 띠 위의 기록 한 줄(왼쪽) · 알아 둘 것(오른쪽) · 펼친 기록
func _build_log() -> void:
	var strip := Button.new()
	strip.position = Vector2(0, -60)
	strip.size = Vector2(1200, 50)
	strip.focus_mode = Control.FOCUS_NONE
	strip.tooltip_text = "누르면 지난 기록을 펼칩니다"
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		strip.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	strip.draw.connect(func(): _fade_strip(strip, false))
	strip.pressed.connect(func():
		log_panel.visible = not log_panel.visible
		menu_pop.hide()
		if log_panel.visible:
			_scroll_log.call_deferred())
	add_child(strip)
	var head := Label.new()
	head.text = "기록"
	head.position = Vector2(34, 6)
	UiKit.bold(head, 25)
	UiKit.ink(head, UiKit.GOLD)
	strip.add_child(head)
	log_line = Label.new()
	log_line.position = Vector2(104, 7)
	log_line.size = Vector2(716, 36)  # 솟은 [탐색] 카드(x 834) 앞까지
	log_line.clip_text = true
	log_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	log_line.add_theme_font_size_override("font_size", 24)
	log_line.add_theme_color_override("font_color", Color("f8f2e2"))
	strip.add_child(log_line)
	warn_box = _rich(Rect2(1190, -56, 710, 44), 22)
	warn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warn_box.draw.connect(func():
		if warn_box.text != "":
			_fade_strip(warn_box, true))
	add_child(warn_box)
	log_panel = Panel.new()
	log_panel.position = Vector2(20, -370)
	log_panel.size = Vector2(900, 304)
	log_panel.add_theme_stylebox_override("panel", UiKit.plate(0.96))
	log_box = _rich(Rect2(24, 18, 852, 268), 21)
	log_box.scroll_active = true
	log_box.scroll_following = true
	log_panel.add_child(log_box)
	add_child(log_panel)
	log_panel.hide()


## 한쪽 끝으로 갈수록 옅어지는 쪽빛 줄
static func _fade_strip(c: Control, to_left: bool) -> void:
	var a := Color(0.04, 0.2, 0.27, 0.9)
	var z := Color(a, 0.0)
	var w := c.size.x
	var h := c.size.y
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * 0.5, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.5, h), Vector2(0, h)]),
		PackedColorArray([z, a, a, a, a, z] if to_left else [a, Color(a, 0.72), z, z, Color(a, 0.72), a]))


func _rich(rect: Rect2, fs: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = false
	r.position = rect.position
	r.size = rect.size
	if Assets.font_ui:
		r.add_theme_font_override("normal_font", Assets.font_ui)
	if Assets.font_bold:
		r.add_theme_font_override("bold_font", Assets.font_bold)
	r.add_theme_color_override("default_color", Color("f8f2e2"))
	r.add_theme_font_size_override("normal_font_size", fs)
	r.add_theme_font_size_override("bold_font_size", fs + 4)
	return r


## 초상 · 이름과 살림 · 게이지 4
func _build_status() -> void:
	portrait = Control.new()
	portrait.position = Vector2(26, -8)
	portrait.size = Vector2(166, 166)
	portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	portrait.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			command.emit("equip"))
	portrait.draw.connect(_draw_portrait)
	add_child(portrait)
	status_box = _rich(Rect2(204, 20, 228, 148), 20)
	status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_box)
	var y := 20.0
	for k in GAUGES:
		var ic := TextureRect.new()
		ic.texture = Assets.tex("res://assets/ui/stat/%s.png" % k[3])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(430, y - 2)
		ic.size = Vector2(32, 32)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ic)
		var pb := ProgressBar.new()
		pb.position = Vector2(474, y)
		pb.size = Vector2(224, 28)
		pb.show_percentage = false
		pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.add_theme_stylebox_override("background", UiKit.box(Color("1a1f2d"), Color("b99b5f"), 1, 3, 0, 0))
		pb.add_theme_stylebox_override("fill", UiKit.box(k[2], Color("b99b5f"), 1, 3, 0, 0))
		add_child(pb)
		var v := Label.new()
		v.position = pb.position
		v.size = pb.size
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.clip_text = true
		UiKit.bold(v, 20)
		UiKit.ink(v, Color.WHITE)
		v.add_theme_color_override("font_outline_color", Color("10141d"))
		v.add_theme_constant_override("outline_size", 6)
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		v.tooltip_text = InventorySkill._wrap(HelpText.gauge(k[0]))
		add_child(v)
		bars[k[0]] = [pb, v, k[1]]
		y += 37


## 길에서 하는 일: 쓸 수 없는 카드는 어둡게 내려가 있고, 마우스를 올리면 솟는다
func _build_actions() -> void:
	for i in ACTIONS.size():
		var c: Array = ACTIONS[i]
		var b := UiKit.card(String(c[1]), Assets.act_icon(String(c[2])))
		b.size = CARD
		b.position = Vector2(CARD_X + i * 118, 0)
		b.mouse_entered.connect(_lift.bind(b))
		b.mouse_exited.connect(_lift.bind(b))
		_wire(b, String(c[0]))
		add_child(b)


## 카드 높이: 쓸 수 없음 = 내려감, 보통 = 띠 안, 마우스를 올림 = 솟음
func _lift(b: Button) -> void:
	var up: bool = not b.disabled and b.is_hovered()
	b.position.y = -32.0 if up else (8.0 if b.disabled or _in_city else -12.0)  # 거점에서는 [탐색]도 옆 카드와 나란히
	UiKit.glow(b, up)


## 전투로 바뀔 때: 띠는 그대로 두고 카드와 둥근 단추만 아래로 내려간다. extra = 띠 밖에 있는 지도 단추
var _swap_tw: Tween


func sink(extra: Control) -> void:
	_swap(extra, true)


## 전투가 끝나면 다시 올라온다
func rise(extra: Control) -> void:
	show()
	_swap(extra, false)


func _swap(extra: Control, down: bool) -> void:
	if _swap_tw:
		_swap_tw.kill()
	menu_pop.hide()
	log_panel.hide()
	var homes := {}
	for a in ACTIONS:
		_lift(cmd_btns[a[0]])
		homes[cmd_btns[a[0]]] = cmd_btns[a[0]].position.y
	for q in QUICK:
		homes[cmd_btns[q[0]]] = QUICK_Y
	homes[menu_btn] = QUICK_Y
	if extra:
		homes[extra] = position.y
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		visible = not down
		for b in homes:
			b.position.y = homes[b]
		return
	_swap_tw = create_tween().set_parallel(true)
	var i := 0
	for b in homes:
		var home: float = homes[b]
		if not down:
			b.position.y = home + 200.0
		_swap_tw.tween_property(b, "position:y", home + (200.0 if down else 0.0), 0.22).set_delay(i * 0.02) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if down else Tween.EASE_OUT)
		i += 1
	_swap_tw.chain().tween_callback(func():
		visible = not down
		if extra:
			extra.visible = not down
		for b in homes:
			b.position.y = homes[b]
		for a in ACTIONS:
			_lift(cmd_btns[a[0]]))


const QUICK_Y := 36.0


func _build_quick() -> void:
	for i in QUICK.size():
		var b := UiKit.medal(String(QUICK[i][1]), Assets.act_icon(String(QUICK[i][2])))
		b.position = Vector2(1434 + i * 86, QUICK_Y)
		b.size = Vector2(88, 130)
		_wire(b, String(QUICK[i][0]))
		add_child(b)
	menu_btn = UiKit.medal("메뉴", Assets.act_icon("menu"))
	menu_btn.position = Vector2(1692, QUICK_Y)
	menu_btn.size = Vector2(88, 130)
	menu_btn.pressed.connect(func():
		_lay_menu()
		menu_pop.visible = not menu_pop.visible
		log_panel.hide())
	buttons.append(menu_btn)
	add_child(menu_btn)


## [메뉴]: 띠 위로 펼쳐지는 쪽빛 판
func _build_menu_pop() -> void:
	menu_pop = Panel.new()
	menu_pop.position = Vector2(870, -222)
	menu_pop.size = Vector2(1034, 208)
	menu_pop.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_pop.add_theme_stylebox_override("panel", UiKit.plate(0.97))
	add_child(menu_pop)
	for i in MENU.size():
		var cmd := String(MENU[i][0])
		var b := UiKit.label(MENU[i][1], MENU_ICON(cmd))
		b.add_theme_font_size_override("font_size", 24)
		b.size = Vector2(194, 72)
		b.pressed.connect(func():
			menu_pop.hide()
			command.emit(cmd))
		buttons.append(b)
		menu_btns[cmd] = b
		menu_pop.add_child(b)
	menu_pop.hide()


var menu_btns := {}
## 그 일을 처음 해 본 뒤에 [메뉴]에 나타나는 칸: 명령 → 나타날 때 알림
const LATER := {"ledger": "장터 일을 시작했으니 [메뉴]에 [무역장부]가 생겼습니다 — 고을마다 시세를 견주어 볼 수 있습니다.",
	"recipes": "만들 줄 아는 것이 생겨 [메뉴]에 [제작법]이 나타났습니다.",
	"knowledge": "배운 것이 쌓여 [메뉴]에 [지식]이 나타났습니다."}


## 이 칸을 지금 보일까. 처음에는 꼭 쓰는 것만 보이고, 여러 번째 회차와 시험 여정은 처음부터 모두 보인다
static func menu_ready(cmd: String) -> bool:
	var gs := GameState
	if not LATER.has(cmd) or gs.ng_cycle > 1 or QuickStart.on():
		return true
	match cmd:
		"ledger": return ["buy", "sell", "trade_accept", "trade_done"].any(func(k): return int(gs.counters.get(k, 0)) > 0)
		"recipes": return int(gs.counters.get("craft", 0)) > 0 or not CraftingSystem.known_recipes().is_empty()
	return gs.knowledge_xp.values().any(func(v): return int(v) > 0)


## 보이는 칸만 앞에서부터 채운다
func _lay_menu() -> void:
	var i := 0
	for m in MENU:
		var b: Button = menu_btns[m[0]]
		b.visible = menu_ready(String(m[0]))
		if b.visible:
			b.position = Vector2(20 + (i % 5) * 200, 22 + (i / 5) * 84)
			i += 1


## 새 칸이 생기면 한 번 알린다
func _tell_menu() -> void:
	for cmd in LATER:
		if not GameState.flags.has("menu:" + cmd) and menu_ready(cmd):
			GameState.flags["menu:" + cmd] = true
			if GameState.ng_cycle <= 1 and not QuickStart.on():
				GameState.note(LATER[cmd])


static func MENU_ICON(cmd: String) -> Texture2D:
	var k: String = {"here": "fac:gate", "event": "ui:quest", "ledger": "ui:ledger", "equip": "act:guard", "recipes": "ui:craft", "codex": "ui:codex",
		"knowledge": "fac:books", "help": "act:unknown", "settings": "act:tinker", "quit": "act:flee"}[cmd]
	var p := k.split(":")
	return Assets.fac_icon(p[1]) if p[0] == "fac" else (Assets.ui_icon(p[1]) if p[0] == "ui" else Assets.act_icon(p[1]))


func _wire(b: Button, cmd: String) -> void:
	b.pressed.connect(func(): command.emit(cmd))
	buttons.append(b)
	cmd_btns[cmd] = b


## 기록창: 설정의 보관 줄 수를 넘으면 오래된 줄부터 지운다
func _on_log(t: String) -> void:
	log_line.text = t.replace("\n", " ")
	log_box.append_text("· " + t + "\n")
	var cap := int(Settings.get_value("log_lines"))
	while log_box.get_paragraph_count() > cap + 1:
		log_box.remove_paragraph(0)
	_scroll_log.call_deferred()


func _scroll_log() -> void:
	log_box.scroll_to_line(maxi(0, log_box.get_line_count() - 1))  # 늘 가장 새 줄이 보이게


## 거점 안에서는 탐색만 켜 둔다(야영·채집·사냥·빨리는 성 밖, 정지는 이동 중에만)
const CITY_OFF := ["camp", "gather", "hunt", "ff"]
var cmd_btns := {}
var _on := true
var _in_city := true   ## 첫 set_context 호출이 반드시 한 번 적용되도록 일부러 어긋난 초깃값
var _moving := true


func set_enabled(on: bool) -> void:
	_on = on
	_apply_enabled()
	if not on:
		menu_pop.hide()
		log_panel.hide()


func set_context(in_city: bool, moving: bool) -> void:
	if in_city == _in_city and moving == _moving:
		return
	_in_city = in_city
	_moving = moving
	_apply_enabled()


func _apply_enabled() -> void:
	for b in buttons:
		b.disabled = not _on
	for cmd in cmd_btns.keys():
		var b: Button = cmd_btns[cmd]
		if cmd in CITY_OFF and _in_city:
			b.disabled = true
			b.tooltip_text = "거점 안에서는 쓸 수 없습니다 — 성 밖에서 하세요" if cmd != "camp" else "거점 안에서는 주막에서 쉽니다"
		elif cmd == "stop" and not _moving:
			b.disabled = true
			b.tooltip_text = "이동 중에만 쓸 수 있습니다"
		else:
			b.tooltip_text = ""
	for a in ACTIONS:
		_lift(cmd_btns[a[0]])


func _bar(k: String, v: float, mx: float, text: String) -> void:
	var pb: ProgressBar = bars[k][0]
	pb.max_value = maxf(mx, 1.0)
	pb.value = v
	bars[k][1].text = "%s %s" % [bars[k][2], text]


var _refresh_queued := false


## stats_changed 가 한 프레임에 수십 번 와도(구매·섭취·행동 카운터 등) 프레임 끝에 한 번만 다시 그림
func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_do_refresh")


func _do_refresh() -> void:
	_refresh_queued = false
	refresh()
	_tell_menu()


## 숫자 대신 호칭으로 — 정확한 수치는 [도감·퀘스트 장부 → 도별 현황] 같은 상세 창에서 본다
func _fame_word(prog: Vector2i) -> String:
	if prog.y <= 0 or prog.x >= prog.y:
		return "이름 높음"
	var r := float(prog.x) / float(prog.y)
	if r < 0.15:
		return "아직 무명"
	if r < 0.4:
		return "이름이 나기 시작"
	if r < 0.7:
		return "꽤 알려짐"
	return "널리 알려짐"


func _province_word(pv: Dictionary) -> String:
	var rep := int(GameState.province_rep.get(String(pv.get("id", "")), 0))
	var lv := 0
	for i in range(1, 6):
		if rep >= Balance.standing_required(pv, i):
			lv = i
	return ["낯선 나그네", "안면 익힌 손님", "믿을 만한 손님", "이름난 손님", "고을의 은인", "도의 명사"][clampi(lv, 0, 5)]


func _pace_word(speed: float, ap_bonus: int) -> String:
	var w := "느긋함" if speed < 45.0 else ("보통" if speed < 75.0 else "빠름")
	return w + ("·기민함" if ap_bonus > 0 else "")


var _weight_stage := -1  ## 0 가벼움·보통 / 1 무거움(70%~) / 2 과적(100%~) — 단계가 오를 때 한 번만 알린다


## 짐 줄: 70% 를 넘으면 걸음이 느려지고 100% 를 넘으면 크게 느려진다 → 글자를 붉게 하고 느려지는 정도를 보여 준다
func _refresh_weight(gs) -> void:
	var w: float = gs.carry_weight()
	var cap: float = gs.carry_capacity()
	var ratio: float = w / maxf(1.0, cap)
	var stage := 2 if ratio > 1.0 else (1 if ratio > 0.7 else 0)
	var mult: float = Balance.weight_mult(ratio)
	var txt := "%.1f / %.0f" % [w, cap]
	var lbl: Label = bars["weight"][1]
	lbl.add_theme_color_override("font_color", [Color.WHITE, Color(1.0, 0.86, 0.45), Color(1.0, 0.62, 0.55)][stage])
	if stage > 0:
		txt += " 무거움" if stage == 1 else " 과적!"
	_bar("weight", w, cap, txt)
	if _weight_stage >= 0 and stage > _weight_stage:
		if stage == 2:
			gs.note("짐이 한도를 넘었습니다 — 걸음이 크게 느려집니다(×%.2f). 거점 보관함에 맡기거나 팔아서 줄이세요." % mult)
		else:
			gs.note("짐이 한도의 70%%를 넘어 걸음이 느려지기 시작합니다(×%.2f)." % mult)
	_weight_stage = stage


func refresh() -> void:
	var gs := GameState
	var hs := gs.hero_combat_stats()
	_bar("hp", gs.hp, gs.hp_max(), "%d / %d" % [int(gs.hp), int(gs.hp_max())])
	var fs := gs.fatigue_stage()
	_bar("fatigue", gs.fatigue, 100, "%d / 100 %s" % [int(gs.fatigue), ("(" + String(fs["name"]) + ")") if not fs.is_empty() else ""])
	_bar("satiety", gs.satiety, 100, "%d / 100" % int(gs.satiety))
	_refresh_weight(gs)
	var ap := Balance.start_ap(float(hs["move_speed"]), int(hs["ap_penalty"]))
	var base_ap := int(DataDB.overview.get("battle", {}).get("ap", {}).get("start", 3))
	var pv := Balance.province_of_region(gs.current_region)
	var cls := String(DataDB.class_row(gs.class_id).get("name", ""))
	var rank := Balance.rank_title(gs.rank, gs.class_id)
	var fame := _fame_word(gs.next_rank_progress())
	var ride := DataDB.display_name(String(gs.equipped.get("mount", ""))) if gs.mounted() else "도보"
	status_box.text = "[color=#ffe9b4][b]%s[/b][/color]\n%s · %s\n엽전 [color=#ffe9b4][b]%d냥[/b][/color]\n%s · %s" % [
		gs.hero_name if gs.hero_name != "" else cls, cls, rank, gs.money, fame, ride]
	portrait.tooltip_text = "누르면 장착·능력치 창이 열립니다\n%s · %s (%d단계 %s)\n명성 %s · %s에서는 %s\n이동 %s · 걸음 %s%s" % [cls, rank, gs.rank, rank_badge_name(gs.class_id, gs.rank), fame, pv.get("name", ""), _province_word(pv),
		ride, _pace_word(SurvivalSystem.speed_now("road"), ap - base_ap), "\n" + _plain(CallingSystem.progress_text()) if CallingSystem.got() >= 1.0 else ""]
	var warns := PackedStringArray()
	if gs.promotion_available():
		warns.append("[color=#ffe08a]▲ 승급 가능[/color]")
	if _weight_stage >= 1:
		warns.append("[color=%s]%s 걸음 ×%.2f[/color]" % [WARN, "과적!" if _weight_stage == 2 else "짐이 무거움", Balance.weight_mult(gs.weight_ratio())])
	for sid in gs.field_statuses.keys():
		warns.append("[color=%s]%s[/color]" % [WARN, String(DataDB.field_buffs.get(sid, DataDB.status_field.get(sid, {})).get("name", sid))])
	if not gs.food_buff.is_empty():
		warns.append("음식 힘 · 전투 %d회" % int(gs.food_buff.get("battles", 0)))
	warn_box.text = "" if warns.is_empty() else "[right]%s　[/right]" % "　".join(warns)
	warn_box.queue_redraw()
	portrait.queue_redraw()


static func _plain(bb: String) -> String:
	var re := RegEx.create_from_string("\\[[^\\]]*\\]")
	return re.sub(bb, "", true)


func _draw_portrait() -> void:
	var c := portrait.size / 2.0
	var ring := UiKit.tex("medal_l")
	if ring:
		portrait.draw_texture_rect(ring, Rect2(Vector2.ZERO, portrait.size), false)
	UiKit.draw_face(portrait, c, 68.0,Assets.hero_face())
	var seal := Assets.tex(rank_badge(GameState.class_id, GameState.rank))
	if seal:
		portrait.draw_texture_rect(seal, Rect2(107, 105, 62, 62), false)


## 신분 배지 그림: 어사 마패 · 도사 관자 · 상인 엽전. 재질은 단계마다 나무·동·은·금·옥
static func rank_badge(class_id: String, rank: int) -> String:
	return "res://assets/ui/seals/%s_%d.png" % [class_id.trim_prefix("cls_"), rank]


static func rank_badge_name(class_id: String, rank: int) -> String:
	return "%s %s" % [["나무", "동", "은", "금", "옥"][clampi(rank, 1, 5) - 1], {"cls_eosa": "마패", "cls_dosa": "관자", "cls_merchant": "엽전"}.get(class_id, "패")]
